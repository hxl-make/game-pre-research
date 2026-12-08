extends Control
## Side-view integer-grid greybox renderer and clickable cut-point canvas.

const ShipSim = preload("res://scripts/ship_sim.gd")

signal cut_clicked(cut_id: String)

const CELL_SIZE: float = 68.0
const ORIGIN_X: float = 76.0
const ORIGIN_Y: float = 64.0

var display_state: Dictionary = {}
var hovered_cut: String = ""
var cut_hit_rects: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(
		ORIGIN_X + ShipSim.GRID_COLS * CELL_SIZE + 36.0,
		ORIGIN_Y + ShipSim.GRID_ROWS * CELL_SIZE + 76.0
	)


func set_display_state(state: Dictionary) -> void:
	display_state = state
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var next_hover := _hit_test_cut(event.position)
		if next_hover != hovered_cut:
			hovered_cut = next_hover
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered_cut != "" else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit_cut := _hit_test_cut(event.position)
		if hit_cut != "":
			cut_clicked.emit(hit_cut)


func _hit_test_cut(pos: Vector2) -> String:
	if display_state.get("animating", false):
		return ""
	var cut_points: Dictionary = display_state.get("cut_points", {})
	for cut_id in cut_hit_rects:
		if cut_points.get(cut_id, false):
			continue
		var rect: Rect2 = cut_hit_rects[cut_id]
		if rect.has_point(pos):
			return cut_id
	return ""


func _cell_rect(col: int, row: int, inset: float = 2.0) -> Rect2:
	return Rect2(
		ORIGIN_X + col * CELL_SIZE + inset,
		ORIGIN_Y + row * CELL_SIZE + inset,
		CELL_SIZE - inset * 2.0,
		CELL_SIZE - inset * 2.0
	)


func _cells_bounds(cells: Array, inset: float = 4.0) -> Rect2:
	if cells.is_empty():
		return Rect2()
	var min_x: int = 999
	var min_y: int = 999
	var max_x: int = -999
	var max_y: int = -999
	for c in cells:
		min_x = mini(min_x, c.x)
		min_y = mini(min_y, c.y)
		max_x = maxi(max_x, c.x)
		max_y = maxi(max_y, c.y)
	return Rect2(
		ORIGIN_X + min_x * CELL_SIZE + inset,
		ORIGIN_Y + min_y * CELL_SIZE + inset,
		(max_x - min_x + 1) * CELL_SIZE - inset * 2.0,
		(max_y - min_y + 1) * CELL_SIZE - inset * 2.0
	)


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var board_w: float = ShipSim.GRID_COLS * CELL_SIZE
	var board_h: float = ShipSim.GRID_ROWS * CELL_SIZE

	# Background
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.11, 0.13, 0.16))
	draw_rect(Rect2(ORIGIN_X, ORIGIN_Y, board_w, board_h), Color(0.15, 0.18, 0.22))

	# Highlight net row (y=5) and floor danger row
	var net_band := Rect2(ORIGIN_X, ORIGIN_Y + ShipSim.NET_ROW * CELL_SIZE, board_w, CELL_SIZE)
	draw_rect(net_band, Color(0.18, 0.27, 0.34, 0.38))
	draw_string(
		font,
		Vector2(ORIGIN_X + board_w - 134.0, ORIGIN_Y + ShipSim.NET_ROW * CELL_SIZE + 22.0),
		"网面层 (y=5)",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		13,
		Color(0.58, 0.80, 0.94, 0.85)
	)

	# Draw grid cells & coordinate headers
	for col in range(ShipSim.GRID_COLS):
		draw_string(
			font,
			Vector2(ORIGIN_X + col * CELL_SIZE + 20.0, ORIGIN_Y - 12.0),
			"x=%d" % col,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			Color(0.75, 0.80, 0.86)
		)
	for row in range(ShipSim.GRID_ROWS):
		draw_string(
			font,
			Vector2(18.0, ORIGIN_Y + row * CELL_SIZE + 40.0),
			"y=%d" % row,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			Color(0.75, 0.80, 0.86)
		)

	for col in range(ShipSim.GRID_COLS + 1):
		var x_pos := ORIGIN_X + col * CELL_SIZE
		draw_line(Vector2(x_pos, ORIGIN_Y), Vector2(x_pos, ORIGIN_Y + board_h), Color(0.25, 0.29, 0.35), 1.0)
	for row in range(ShipSim.GRID_ROWS + 1):
		var y_pos := ORIGIN_Y + row * CELL_SIZE
		draw_line(Vector2(ORIGIN_X, y_pos), Vector2(ORIGIN_X + board_w, y_pos), Color(0.25, 0.29, 0.35), 1.0)

	# Overhead ship beam (y = 0)
	var beam_rect := Rect2(ORIGIN_X + 2.0, ORIGIN_Y + 4.0, board_w - 4.0, CELL_SIZE - 12.0)
	draw_rect(beam_rect, Color(0.28, 0.31, 0.36))
	draw_rect(beam_rect, Color(0.45, 0.50, 0.57), false, 2.0)
	draw_string(
		font,
		Vector2(ORIGIN_X + 16.0, ORIGIN_Y + 38.0),
		"灰盒船体顶梁 (y=0) · 侧视船坞",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		16,
		Color(0.90, 0.93, 0.96)
	)

	# Dock floor below y = 7
	var floor_y := ORIGIN_Y + board_h
	var floor_rect := Rect2(ORIGIN_X, floor_y, board_w, 40.0)
	draw_rect(floor_rect, Color(0.32, 0.17, 0.16))
	draw_line(Vector2(ORIGIN_X, floor_y), Vector2(ORIGIN_X + board_w, floor_y), Color(0.90, 0.38, 0.32), 3.0)
	draw_string(
		font,
		Vector2(ORIGIN_X + 14.0, floor_y + 26.0),
		"坞底（第 7 行下方）— 未入网货物直落触底即受损",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		15,
		Color(0.98, 0.78, 0.75)
	)

	if display_state.is_empty():
		return

	# Draw cargo items first, then straps/cut badges on top so [A][B][C] are never occluded
	_draw_copper(font)
	_draw_porcelain(font)
	_draw_straps(font)

	# Draw salvage net (or hoisted indicator)
	_draw_net(font)


func _draw_straps(font: Font) -> void:
	cut_hit_rects.clear()
	var cut_points: Dictionary = display_state.get("cut_points", {})
	var items: Dictionary = display_state.get("items", {})

	var copper_cells: Array = items.get("copper", {}).get("cells", [Vector2i(2, 1), Vector2i(2, 2)])
	var copper_top_y: float = ORIGIN_Y + float(copper_cells[0].y) * CELL_SIZE + 4.0
	if items.get("copper", {}).get("status", ShipSim.ItemStatus.SUSPENDED) != ShipSim.ItemStatus.SUSPENDED:
		copper_top_y = ORIGIN_Y + 1.0 * CELL_SIZE + 14.0

	var porcelain_cells: Array = items.get("porcelain", {}).get("cells", [Vector2i(3, 2), Vector2i(4, 2)])
	var porc_top_y: float = ORIGIN_Y + float(porcelain_cells[0].y) * CELL_SIZE + 4.0
	if items.get("porcelain", {}).get("status", ShipSim.ItemStatus.SUSPENDED) != ShipSim.ItemStatus.SUSPENDED:
		porc_top_y = ORIGIN_Y + 2.0 * CELL_SIZE + 14.0

	var strap_defs: Array[Dictionary] = [
		{
			"id": "A",
			"col": 2,
			"top_y": ORIGIN_Y + CELL_SIZE - 8.0,
			"bot_y": copper_top_y,
			"node_y": ORIGIN_Y + CELL_SIZE - 8.0,
		},
		{
			"id": "B",
			"col": 3,
			"top_y": ORIGIN_Y + CELL_SIZE - 8.0,
			"bot_y": porc_top_y,
			"node_y": ORIGIN_Y + CELL_SIZE + 34.0,
		},
		{
			"id": "C",
			"col": 4,
			"top_y": ORIGIN_Y + CELL_SIZE - 8.0,
			"bot_y": porc_top_y,
			"node_y": ORIGIN_Y + CELL_SIZE + 34.0,
		},
	]

	for s in strap_defs:
		var cut_id: String = s["id"]
		var cx: float = ORIGIN_X + (s["col"] + 0.5) * CELL_SIZE
		var is_cut: bool = cut_points.get(cut_id, false)
		var node_pos := Vector2(cx, s["node_y"])
		cut_hit_rects[cut_id] = Rect2(node_pos - Vector2(20, 16), Vector2(40, 32))

		if is_cut:
			# Severed strap
			draw_line(Vector2(cx, s["top_y"]), Vector2(cx, s["node_y"] - 8.0), Color(0.55, 0.35, 0.35), 2.0)
			draw_rect(Rect2(node_pos - Vector2(18, 12), Vector2(36, 24)), Color(0.28, 0.16, 0.16))
			draw_rect(Rect2(node_pos - Vector2(18, 12), Vector2(36, 24)), Color(0.75, 0.35, 0.35), false, 1.5)
			draw_string(font, node_pos + Vector2(-13, 5), "%s×" % cut_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.55, 0.55))
		else:
			# Intact taut strap
			var line_col := Color(0.96, 0.78, 0.25) if hovered_cut == cut_id else Color(0.88, 0.74, 0.34)
			draw_line(Vector2(cx, s["top_y"]), Vector2(cx, s["bot_y"]), line_col, 4.0)
			var bg_col := Color(0.95, 0.65, 0.15) if hovered_cut == cut_id else Color(0.22, 0.26, 0.32)
			var text_col := Color(0.08, 0.08, 0.10) if hovered_cut == cut_id else Color(0.98, 0.88, 0.48)
			draw_rect(Rect2(node_pos - Vector2(18, 13), Vector2(36, 26)), bg_col)
			draw_rect(Rect2(node_pos - Vector2(18, 13), Vector2(36, 26)), line_col, false, 2.0)
			draw_string(font, node_pos + Vector2(-12, 5), "[%s]" % cut_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, text_col)


func _draw_copper(font: Font) -> void:
	var copper: Dictionary = display_state.get("items", {}).get("copper", {})
	if copper.is_empty():
		return
	var status: int = copper["status"]
	var cells: Array = copper["cells"]

	if status == ShipSim.ItemStatus.HOISTED_INTACT:
		# Draw ghost at catch cells (2,3),(2,4) so the exact catch row is obvious
		var caught_cells: Array = copper.get("caught_cells", cells)
		var ghost_rect := _cells_bounds(caught_cells, 6.0)
		draw_rect(ghost_rect, Color(0.82, 0.48, 0.22, 0.20))
		draw_rect(ghost_rect, Color(0.35, 0.90, 0.55, 0.85), false, 2.0)
		draw_string(
			font,
			Vector2(ghost_rect.position.x + 4.0, ghost_rect.position.y + 24.0),
			"已网住",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			13,
			Color(0.45, 0.95, 0.62)
		)
		draw_string(
			font,
			Vector2(ghost_rect.position.x + 4.0, ghost_rect.position.y + 44.0),
			"(2,3)(2,4)",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			11,
			Color(0.45, 0.95, 0.62)
		)
		return

	var rect := _cells_bounds(cells, 6.0)
	var fill := Color(0.80, 0.46, 0.22) if status != ShipSim.ItemStatus.DROPPED_DAMAGED else Color(0.48, 0.31, 0.24)
	var border := Color(0.98, 0.72, 0.44) if status != ShipSim.ItemStatus.DROPPED_DAMAGED else Color(0.88, 0.36, 0.32)
	draw_rect(rect, fill)
	draw_rect(rect, border, false, 3.0)

	if status == ShipSim.ItemStatus.DROPPED_DAMAGED:
		# Bent plate zig-zag line
		draw_line(rect.position + Vector2(10, 14), rect.position + Vector2(rect.size.x - 10, rect.size.y * 0.5), border, 3.0)
		draw_line(rect.position + Vector2(rect.size.x - 10, rect.size.y * 0.5), rect.position + Vector2(10, rect.size.y - 14), border, 3.0)
		draw_string(font, rect.position + Vector2(6, 26), "折弯", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.85, 0.80))
		draw_string(font, rect.position + Vector2(6, 46), "铜料", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.85, 0.80))
		draw_string(font, rect.position + Vector2(8, rect.size.y - 12), "8币", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.75, 0.60))
	else:
		draw_string(font, rect.position + Vector2(8, 28), "竖挂", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.95, 0.88))
		draw_string(font, rect.position + Vector2(8, 48), "铜板", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.95, 0.88))
		draw_string(font, rect.position + Vector2(6, rect.size.y - 14), "1整板", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.90, 0.72))


func _draw_porcelain(font: Font) -> void:
	var porc: Dictionary = display_state.get("items", {}).get("porcelain", {})
	if porc.is_empty():
		return
	var status: int = porc["status"]
	var cells: Array = porc["cells"]

	if status == ShipSim.ItemStatus.HOISTED_INTACT:
		var caught_cells: Array = porc.get("caught_cells", cells)
		var ghost_rect := _cells_bounds(caught_cells, 6.0)
		draw_rect(ghost_rect, Color(0.55, 0.80, 0.92, 0.20))
		draw_rect(ghost_rect, Color(0.35, 0.90, 0.55, 0.85), false, 2.0)
		draw_string(
			font,
			Vector2(ghost_rect.position.x + 8.0, ghost_rect.position.y + 24.0),
			"已网住起吊 (3,4)(4,4)",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			12,
			Color(0.45, 0.95, 0.62)
		)
		draw_string(
			font,
			Vector2(ghost_rect.position.x + 14.0, ghost_rect.position.y + 44.0),
			"3只碗完好",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			13,
			Color(0.45, 0.95, 0.62)
		)
		return

	var rect := _cells_bounds(cells, 6.0)
	var intact := status != ShipSim.ItemStatus.DROPPED_DAMAGED
	var fill := Color(0.24, 0.52, 0.68) if intact else Color(0.30, 0.25, 0.28)
	var border := Color(0.64, 0.88, 0.98) if intact else Color(0.88, 0.36, 0.32)
	draw_rect(rect, fill)
	draw_rect(rect, border, false, 3.0)

	# Draw 3 porcelain bowls on the tray
	for i in range(3):
		var bx := rect.position.x + 24.0 + i * 38.0
		var by := rect.position.y + 20.0
		if intact:
			draw_circle(Vector2(bx, by), 10.0, Color(0.92, 0.96, 1.0))
			draw_circle(Vector2(bx, by), 10.0, Color(0.20, 0.44, 0.62), false, 2.0)
		else:
			draw_line(Vector2(bx - 7, by - 7), Vector2(bx + 7, by + 7), Color(0.92, 0.42, 0.38), 2.5)
			draw_line(Vector2(bx + 7, by - 7), Vector2(bx - 7, by + 7), Color(0.92, 0.42, 0.38), 2.5)

	var label_str := "瓷盘 · 3/3碗" if intact else "碎瓷 · 0/3碗"
	draw_string(font, rect.position + Vector2(12, 48), label_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.96, 0.98, 1.0))


func _draw_net(font: Font) -> void:
	var net_x: int = display_state.get("net_x", ShipSim.DEFAULT_NET_X)
	var net_locked: bool = display_state.get("net_locked", false)
	var net_hoisted: bool = display_state.get("net_hoisted", false)
	var hoisted_id: String = display_state.get("hoisted_item_id", "")

	if net_hoisted:
		# Net has left the drop lane! Draw holding bay badge at top-right of board
		var bay_rect := Rect2(ORIGIN_X + 5 * CELL_SIZE - 14.0, ORIGIN_Y + CELL_SIZE + 8.0, 2 * CELL_SIZE + 12.0, 96.0)
		draw_rect(bay_rect, Color(0.14, 0.28, 0.22))
		draw_rect(bay_rect, Color(0.35, 0.90, 0.55), false, 2.5)
		var item_name := "整块铜板 (30币)" if hoisted_id == "copper" else "整套瓷器 3碗 (36币)"
		draw_string(font, bay_rect.position + Vector2(8, 22), "吊网已起吊离道", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.55, 0.98, 0.68))
		draw_string(font, bay_rect.position + Vector2(8, 46), "保住: " + item_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.92, 0.98, 0.94))
		draw_string(font, bay_rect.position + Vector2(8, 72), "本潮网次: 0/1 剩余", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.82, 0.45))

		# Dashed empty zone where net used to be
		var old_rect := Rect2(
			ORIGIN_X + net_x * CELL_SIZE + 4.0,
			ORIGIN_Y + ShipSim.NET_ROW * CELL_SIZE + 12.0,
			ShipSim.NET_WIDTH * CELL_SIZE - 8.0,
			34.0
		)
		draw_rect(old_rect, Color(0.35, 0.45, 0.50, 0.35), false, 1.5)
		draw_string(font, old_rect.position + Vector2(18, 22), "吊网已起吊 · 此处已空", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.65, 0.72, 0.78))
		return

	var net_rect := Rect2(
		ORIGIN_X + net_x * CELL_SIZE + 3.0,
		ORIGIN_Y + ShipSim.NET_ROW * CELL_SIZE + 6.0,
		ShipSim.NET_WIDTH * CELL_SIZE - 6.0,
		42.0
	)
	draw_rect(net_rect, Color(0.16, 0.42, 0.52, 0.85))
	draw_rect(net_rect, Color(0.45, 0.88, 0.98), false, 3.0)

	# Mesh lines
	for i in range(1, 6):
		var mx := net_rect.position.x + net_rect.size.x * (float(i) / 6.0)
		draw_line(Vector2(mx, net_rect.position.y), Vector2(mx, net_rect.end.y), Color(0.45, 0.88, 0.98, 0.45), 1.5)

	var lock_text := "锁定" if net_locked else "可横移"
	draw_string(
		font,
		net_rect.position + Vector2(14, 27),
		"吊网 x=%d..%d (%s)" % [net_x, net_x + ShipSim.NET_WIDTH - 1, lock_text],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		15,
		Color(0.95, 0.99, 1.0)
	)
