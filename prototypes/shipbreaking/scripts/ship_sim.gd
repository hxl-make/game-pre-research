extends RefCounted
## Deterministic integer-grid simulation for《退潮拆船场》greybox prototype.
## Coordinates increase left-to-right (x) and top-to-bottom (y).

const GRID_COLS: int = 7       # x = 0..6
const GRID_ROWS: int = 8       # y = 0 (beam), y = 1..7 (dock space; floor below y=7)
const NET_ROW: int = 5         # Net surface at y=5; caught cargo bottom rests at y=4
const FLOOR_ROW: int = 7       # Bottom-most valid cell before hitting dock floor
const NET_WIDTH: int = 3       # Net covers x .. x + 2
const DEFAULT_NET_X: int = 2   # Initial net span x = 2..4

enum ItemStatus {
	SUSPENDED,
	FALLING,
	HOISTED_INTACT,
	DROPPED_DAMAGED,
}

const ORDER_COPPER: String = "copper_plate"
const ORDER_PORCELAIN: String = "porcelain_set"

const ORDERS: Dictionary = {
	ORDER_COPPER: {
		"id": ORDER_COPPER,
		"name": "整板订单",
		"target_item": "copper",
		"target_label": "完整竖挂铜板",
		"bonus": 70,
		"summary": "要整块铜板（完整 30 + 交货奖 70 = 100）",
	},
	ORDER_PORCELAIN: {
		"id": ORDER_PORCELAIN,
		"name": "整套瓷器订单",
		"target_item": "porcelain",
		"target_label": "整套瓷器（3只碗）",
		"bonus": 84,
		"summary": "要整套瓷器（完整 36 + 交货奖 84 = 120，加折弯铜 8 = 128）",
	},
}

var active_order_id: String = ORDER_COPPER
var net_x: int = DEFAULT_NET_X
var net_locked: bool = false
var net_hoisted: bool = false
var hoisted_item_id: String = ""

var cut_points: Dictionary = {
	"A": false,
	"B": false,
	"C": false,
}
var cut_sequence: Array[String] = []
var items: Dictionary = {}
var event_log: Array[String] = []


func _init() -> void:
	reset(ORDER_COPPER)


## Reset the tide back to the identical starting ship, net, and cut points.
func reset(order_id: String = "") -> void:
	if order_id != "" and ORDERS.has(order_id):
		active_order_id = order_id

	net_x = DEFAULT_NET_X
	net_locked = false
	net_hoisted = false
	hoisted_item_id = ""
	cut_points = {"A": false, "B": false, "C": false}
	cut_sequence.clear()
	event_log.clear()

	items = {
		"copper": {
			"id": "copper",
			"name": "竖挂铜板",
			"cells": [Vector2i(2, 1), Vector2i(2, 2)],
			"caught_cells": [],
			"required_cuts": ["A"],
			"status": ItemStatus.SUSPENDED,
			"intact_value": 30,
			"damaged_value": 8,
			"intact_label": "完整铜板 (1块)",
			"damaged_label": "折弯铜料",
		},
		"porcelain": {
			"id": "porcelain",
			"name": "瓷器托盘",
			"cells": [Vector2i(3, 2), Vector2i(4, 2)],
			"caught_cells": [],
			"required_cuts": ["B", "C"],
			"status": ItemStatus.SUSPENDED,
			"intact_value": 36,
			"damaged_value": 0,
			"intact_label": "整套瓷器 (3/3碗完好)",
			"damaged_label": "碎瓷 (0/3碗完好)",
		},
	}

	event_log.append("新潮就绪：吊网位于 x=%d..%d, y=%d；本潮可起吊 1 次。" % [
		net_x, net_x + NET_WIDTH - 1, NET_ROW
	])


## Switch active order without altering ship state or drop trajectories.
func set_order(order_id: String) -> void:
	if ORDERS.has(order_id):
		active_order_id = order_id


## Move the salvage net horizontally before the first cut.
func move_net(delta_x: int) -> bool:
	if net_locked:
		return false
	var target_x: int = clampi(net_x + delta_x, 0, GRID_COLS - NET_WIDTH)
	if target_x == net_x:
		return false
	net_x = target_x
	return true


func set_net_x(target_x: int) -> bool:
	if net_locked:
		return false
	var clamped: int = clampi(target_x, 0, GRID_COLS - NET_WIDTH)
	if clamped == net_x:
		return false
	net_x = clamped
	return true


func can_cut(cut_id: String) -> bool:
	return cut_points.has(cut_id) and not cut_points[cut_id]


func is_tide_finished() -> bool:
	return cut_sequence.size() >= 3


func get_remaining_cuts() -> int:
	return 3 - cut_sequence.size()


func get_net_columns() -> Array[int]:
	var cols: Array[int] = []
	for offset in range(NET_WIDTH):
		cols.append(net_x + offset)
	return cols


## Execute one cut and resolve integer-grid falling to rest.
## Returns a dictionary describing step-by-step cell frames for visual playback.
func apply_cut(cut_id: String) -> Dictionary:
	if not can_cut(cut_id):
		return {"ok": false, "reason": "invalid_or_already_cut"}

	cut_points[cut_id] = true
	cut_sequence.append(cut_id)
	net_locked = true

	var released_ids: Array[String] = _find_newly_released_items()
	var step_frames: Array[Dictionary] = []
	var outcomes: Array[Dictionary] = []

	if released_ids.is_empty():
		var msg := _describe_no_drop(cut_id)
		event_log.append("第%d刀 [%s]：%s" % [cut_sequence.size(), cut_id, msg])
		return {
			"ok": true,
			"cut_id": cut_id,
			"cut_index": cut_sequence.size(),
			"released_ids": released_ids,
			"step_frames": step_frames,
			"outcomes": outcomes,
			"summary": msg,
		}

	for item_id in released_ids:
		items[item_id]["status"] = ItemStatus.FALLING

	# Advance released items 1 grid row per step until all reach rest.
	var safety: int = 0
	while _has_falling_items() and safety < 32:
		safety += 1
		var frame_positions: Dictionary = {}
		var caught_this_step: Array[String] = []
		var floored_this_step: Array[String] = []

		for item_id in released_ids:
			var item: Dictionary = items[item_id]
			if item["status"] != ItemStatus.FALLING:
				continue

			var current_cells: Array = item["cells"]
			var bottom_y: int = _max_y(current_cells)
			var next_bottom_y: int = bottom_y + 1

			# Check net catch before entering row NET_ROW (y=5), i.e., bottom currently at y=4.
			if next_bottom_y == NET_ROW and not net_hoisted and _net_covers_all_cells(current_cells):
				item["status"] = ItemStatus.HOISTED_INTACT
				item["caught_cells"] = current_cells.duplicate()
				net_hoisted = true
				hoisted_item_id = item_id
				caught_this_step.append(item_id)
				frame_positions[item_id] = current_cells.duplicate()
				outcomes.append({
					"item_id": item_id,
					"result": "caught",
					"cells": current_cells.duplicate(),
				})
			elif next_bottom_y > FLOOR_ROW or _is_blocked_by_resting_item(item_id, current_cells):
				item["status"] = ItemStatus.DROPPED_DAMAGED
				floored_this_step.append(item_id)
				frame_positions[item_id] = current_cells.duplicate()
				outcomes.append({
					"item_id": item_id,
					"result": "damaged",
					"cells": current_cells.duplicate(),
				})
			else:
				var moved: Array = []
				for cell in current_cells:
					moved.append(Vector2i(cell.x, cell.y + 1))
				item["cells"] = moved
				frame_positions[item_id] = moved.duplicate()

		step_frames.append({
			"positions": frame_positions,
			"caught": caught_this_step,
			"floored": floored_this_step,
		})

	var summary := _build_cut_summary(cut_id, outcomes)
	event_log.append("第%d刀 [%s]：%s" % [cut_sequence.size(), cut_id, summary])

	return {
		"ok": true,
		"cut_id": cut_id,
		"cut_index": cut_sequence.size(),
		"released_ids": released_ids,
		"step_frames": step_frames,
		"outcomes": outcomes,
		"summary": summary,
	}


## Compute inspection payout under the currently selected order.
func compute_inspection(order_id: String = "") -> Dictionary:
	var target_order: String = active_order_id if order_id == "" else order_id
	var order: Dictionary = ORDERS[target_order]

	var copper: Dictionary = items["copper"]
	var porcelain: Dictionary = items["porcelain"]

	var copper_coin: int = 0
	var copper_state_text: String = "仍在悬吊"
	if copper["status"] == ItemStatus.HOISTED_INTACT:
		copper_coin = copper["intact_value"]
		copper_state_text = "%s（起吊保住）" % copper["intact_label"]
	elif copper["status"] == ItemStatus.DROPPED_DAMAGED:
		copper_coin = copper["damaged_value"]
		copper_state_text = "%s（触底受损）" % copper["damaged_label"]

	var porcelain_coin: int = 0
	var porcelain_state_text: String = "仍在悬吊"
	if porcelain["status"] == ItemStatus.HOISTED_INTACT:
		porcelain_coin = porcelain["intact_value"]
		porcelain_state_text = "%s（起吊保住）" % porcelain["intact_label"]
	elif porcelain["status"] == ItemStatus.DROPPED_DAMAGED:
		porcelain_coin = porcelain["damaged_value"]
		porcelain_state_text = "%s（触底碎裂）" % porcelain["damaged_label"]

	var bonus: int = 0
	var order_fulfilled: bool = false
	var target_id: String = order["target_item"]
	if items[target_id]["status"] == ItemStatus.HOISTED_INTACT:
		bonus = order["bonus"]
		order_fulfilled = true

	var total: int = copper_coin + porcelain_coin + bonus

	return {
		"order_id": target_order,
		"order_name": order["name"],
		"order_fulfilled": order_fulfilled,
		"copper_coin": copper_coin,
		"copper_status": copper["status"],
		"copper_state_text": copper_state_text,
		"porcelain_coin": porcelain_coin,
		"porcelain_status": porcelain["status"],
		"porcelain_state_text": porcelain_state_text,
		"order_bonus": bonus,
		"total_coin": total,
		"cut_sequence": " -> ".join(cut_sequence),
	}


func _find_newly_released_items() -> Array[String]:
	var released: Array[String] = []
	for item_id in ["copper", "porcelain"]:
		var item: Dictionary = items[item_id]
		if item["status"] != ItemStatus.SUSPENDED:
			continue
		var all_cut := true
		for req in item["required_cuts"]:
			if not cut_points.get(req, false):
				all_cut = false
				break
		if all_cut:
			released.append(item_id)
	return released


func _has_falling_items() -> bool:
	for item_id in items:
		if items[item_id]["status"] == ItemStatus.FALLING:
			return true
	return false


func _max_y(cells: Array) -> int:
	var best: int = -999
	for c in cells:
		if c.y > best:
			best = c.y
	return best


func _net_covers_all_cells(cells: Array) -> bool:
	for c in cells:
		if c.x < net_x or c.x >= net_x + NET_WIDTH:
			return false
	return true


func _is_blocked_by_resting_item(moving_id: String, current_cells: Array) -> bool:
	for other_id in items:
		if other_id == moving_id:
			continue
		var other: Dictionary = items[other_id]
		if other["status"] != ItemStatus.DROPPED_DAMAGED:
			continue
		for c in current_cells:
			var below := Vector2i(c.x, c.y + 1)
			if other["cells"].has(below):
				return true
	return false


func _describe_no_drop(cut_id: String) -> String:
	if cut_id == "B":
		return "右吊带 C 仍承托瓷器托盘，没有货落下，吊网仍空。"
	if cut_id == "C":
		return "左吊带 B 仍承托瓷器托盘，没有货落下，吊网仍空。"
	return "无货失去全部支撑，没有货落下。"


func _build_cut_summary(cut_id: String, outcomes: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	for o in outcomes:
		var item: Dictionary = items[o["item_id"]]
		var coord_str := format_cells(o["cells"])
		if o["result"] == "caught":
			parts.append("%s 落至 %s 被吊网完整接住并起吊（本潮网次已用完）" % [item["name"], coord_str])
		else:
			parts.append("%s 直落至 %s 触底，登记为【%s】" % [item["name"], coord_str, item["damaged_label"]])
	if parts.is_empty():
		return "剪断 %s 后状态已结算" % cut_id
	return "；".join(parts) + "。"


static func format_cells(cells: Array) -> String:
	var strs: Array[String] = []
	for c in cells:
		strs.append("(%d,%d)" % [c.x, c.y])
	return "、".join(strs)
