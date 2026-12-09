extends Control
## Main UI controller for《退潮拆船场》greybox prototype.

const ShipSim = preload("res://scripts/ship_sim.gd")
const DockView = preload("res://scripts/dock_view.gd")

var sim: ShipSim = ShipSim.new()
var animating: bool = false
var visual_items_override: Dictionary = {}
var visual_net_hoisted: bool = false
var visual_hoisted_item_id: String = ""

@onready var dock_view: DockView = $MarginContainer/RootVBox/MainHBox/DockPanel/DockView
@onready var lift_badge: Label = $MarginContainer/RootVBox/TopBar/LiftBadge
@onready var cuts_badge: Label = $MarginContainer/RootVBox/TopBar/CutsBadge
@onready var order_copper_btn: Button = $MarginContainer/RootVBox/TopBar/OrderCopperBtn
@onready var order_porcelain_btn: Button = $MarginContainer/RootVBox/TopBar/OrderPorcelainBtn
@onready var reset_btn: Button = $MarginContainer/RootVBox/TopBar/ResetBtn
@onready var swap_reset_btn: Button = $MarginContainer/RootVBox/TopBar/SwapResetBtn

@onready var order_detail_label: Label = $MarginContainer/RootVBox/MainHBox/RightPanel/OrderBox/OrderDetailLabel
@onready var net_left_btn: Button = $MarginContainer/RootVBox/MainHBox/RightPanel/NetBox/NetButtons/NetLeftBtn
@onready var net_center_btn: Button = $MarginContainer/RootVBox/MainHBox/RightPanel/NetBox/NetButtons/NetCenterBtn
@onready var net_right_btn: Button = $MarginContainer/RootVBox/MainHBox/RightPanel/NetBox/NetButtons/NetRightBtn
@onready var net_status_label: Label = $MarginContainer/RootVBox/MainHBox/RightPanel/NetBox/NetStatusLabel

@onready var cut_a_btn: Button = $MarginContainer/RootVBox/MainHBox/RightPanel/CutBox/CutButtons/CutABtn
@onready var cut_b_btn: Button = $MarginContainer/RootVBox/MainHBox/RightPanel/CutBox/CutButtons/CutBBtn
@onready var cut_c_btn: Button = $MarginContainer/RootVBox/MainHBox/RightPanel/CutBox/CutButtons/CutCBtn

@onready var log_label: RichTextLabel = $MarginContainer/RootVBox/MainHBox/RightPanel/LogBox/LogText
@onready var inspection_label: RichTextLabel = $MarginContainer/RootVBox/MainHBox/RightPanel/InspectionBox/InspectionText


func _ready() -> void:
	dock_view.cut_clicked.connect(_on_cut_requested)
	order_copper_btn.pressed.connect(func() -> void: _on_select_order(ShipSim.ORDER_COPPER))
	order_porcelain_btn.pressed.connect(func() -> void: _on_select_order(ShipSim.ORDER_PORCELAIN))
	reset_btn.pressed.connect(_on_reset_pressed)
	swap_reset_btn.pressed.connect(_on_swap_reset_pressed)

	net_left_btn.pressed.connect(func() -> void: _on_move_net(-1))
	net_center_btn.pressed.connect(func() -> void: _on_reset_net())
	net_right_btn.pressed.connect(func() -> void: _on_move_net(1))

	cut_a_btn.pressed.connect(func() -> void: _on_cut_requested("A"))
	cut_b_btn.pressed.connect(func() -> void: _on_cut_requested("B"))
	cut_c_btn.pressed.connect(func() -> void: _on_cut_requested("C"))

	_refresh_ui()

	var user_args := OS.get_cmdline_user_args()
	var cap_idx := user_args.find("--auto-capture")
	if cap_idx != -1 and cap_idx + 1 < user_args.size():
		call_deferred("_run_auto_capture", user_args[cap_idx + 1])


func _unhandled_input(event: InputEvent) -> void:
	if animating:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:
				_on_move_net(-1)
			KEY_RIGHT, KEY_D:
				_on_move_net(1)
			KEY_1:
				_on_cut_requested("A")
			KEY_2:
				_on_cut_requested("B")
			KEY_3:
				_on_cut_requested("C")
			KEY_R:
				_on_reset_pressed()


func _on_select_order(order_id: String) -> void:
	sim.set_order(order_id)
	_refresh_ui()


func _on_reset_pressed() -> void:
	if animating:
		return
	visual_items_override.clear()
	visual_net_hoisted = false
	visual_hoisted_item_id = ""
	sim.reset(sim.active_order_id)
	_refresh_ui()


func _on_swap_reset_pressed() -> void:
	if animating:
		return
	visual_items_override.clear()
	visual_net_hoisted = false
	visual_hoisted_item_id = ""
	var next_order := (
		ShipSim.ORDER_PORCELAIN
		if sim.active_order_id == ShipSim.ORDER_COPPER
		else ShipSim.ORDER_COPPER
	)
	sim.reset(next_order)
	_refresh_ui()


func _on_move_net(delta_x: int) -> void:
	if animating:
		return
	if sim.move_net(delta_x):
		_refresh_ui()


func _on_reset_net() -> void:
	if animating:
		return
	if sim.set_net_x(ShipSim.DEFAULT_NET_X):
		_refresh_ui()


func _on_cut_requested(cut_id: String) -> void:
	if animating or not sim.can_cut(cut_id):
		return

	# Snapshot items and net state before cut so we animate settlement with the cut-start net state.
	var prev_items: Dictionary = _clone_items(sim.items)
	var prev_net_hoisted: bool = sim.net_hoisted
	var prev_hoisted_item_id: String = sim.hoisted_item_id
	var result := sim.apply_cut(cut_id)
	if not result.get("ok", false):
		return

	var step_frames: Array = result.get("step_frames", [])
	if step_frames.is_empty():
		_refresh_ui()
		return

	animating = true
	visual_items_override = prev_items
	visual_net_hoisted = prev_net_hoisted
	visual_hoisted_item_id = prev_hoisted_item_id
	_refresh_ui()

	for frame in step_frames:
		var positions: Dictionary = frame.get("positions", {})
		for item_id in positions:
			visual_items_override[item_id]["cells"] = positions[item_id]
			visual_items_override[item_id]["status"] = ShipSim.ItemStatus.FALLING
		for item_id in frame.get("caught", []):
			visual_items_override[item_id]["status"] = ShipSim.ItemStatus.HOISTED_INTACT
			visual_items_override[item_id]["caught_cells"] = positions.get(item_id, visual_items_override[item_id]["cells"]).duplicate()
			visual_net_hoisted = true
			visual_hoisted_item_id = item_id
		for item_id in frame.get("floored", []):
			visual_items_override[item_id]["status"] = ShipSim.ItemStatus.DROPPED_DAMAGED
		_refresh_dock()
		_refresh_top_bar()
		_refresh_controls()
		await get_tree().create_timer(0.22).timeout

	visual_items_override.clear()
	visual_net_hoisted = sim.net_hoisted
	visual_hoisted_item_id = sim.hoisted_item_id
	animating = false
	_refresh_ui()


func _refresh_ui() -> void:
	_refresh_dock()
	_refresh_top_bar()
	_refresh_controls()
	_refresh_log()
	_refresh_inspection()


func _effective_net_hoisted() -> bool:
	if not visual_items_override.is_empty():
		return visual_net_hoisted
	return sim.net_hoisted


func _effective_hoisted_item_id() -> String:
	if not visual_items_override.is_empty():
		return visual_hoisted_item_id
	return sim.hoisted_item_id


func _refresh_dock() -> void:
	var shown_items := visual_items_override if not visual_items_override.is_empty() else sim.items
	dock_view.set_display_state({
		"net_x": sim.net_x,
		"net_locked": sim.net_locked,
		"net_hoisted": _effective_net_hoisted(),
		"hoisted_item_id": _effective_hoisted_item_id(),
		"cut_points": sim.cut_points,
		"items": shown_items,
		"animating": animating,
	})


func _refresh_top_bar() -> void:
	if _effective_net_hoisted():
		var item_name := "整块铜板" if _effective_hoisted_item_id() == "copper" else "整套瓷器"
		lift_badge.text = "本潮起吊 0/1 次（已起吊：%s）" % item_name
		lift_badge.add_theme_color_override("font_color", Color(0.98, 0.78, 0.36))
	else:
		lift_badge.text = "本潮可起吊 1 次"
		lift_badge.add_theme_color_override("font_color", Color(0.42, 0.94, 0.62))

	if animating:
		cuts_badge.text = "逐格结算中..."
	elif sim.is_tide_finished():
		cuts_badge.text = "三刀已完成（验货阶段）"
	else:
		cuts_badge.text = "剩余刀数：%d / 3" % sim.get_remaining_cuts()

	var is_copper := (sim.active_order_id == ShipSim.ORDER_COPPER)
	order_copper_btn.button_pressed = is_copper
	order_porcelain_btn.button_pressed = not is_copper
	order_copper_btn.text = ("✓ 整板订单 (+70)" if is_copper else "接单：整板订单 (+70)")
	order_porcelain_btn.text = ("✓ 整套瓷器 (+84)" if not is_copper else "接单：整套瓷器 (+84)")

	var order: Dictionary = ShipSim.ORDERS[sim.active_order_id]
	order_detail_label.text = "%s\n%s\n提示：切换订单仅改验货金额，不改掉落轨迹。" % [
		order["name"],
		order["summary"],
	]


func _refresh_controls() -> void:
	var can_move_net: bool = (not animating) and (not sim.net_locked)
	net_left_btn.disabled = (not can_move_net) or sim.net_x <= 0
	net_center_btn.disabled = (not can_move_net) or sim.net_x == ShipSim.DEFAULT_NET_X
	net_right_btn.disabled = (not can_move_net) or sim.net_x >= ShipSim.GRID_COLS - ShipSim.NET_WIDTH

	if _effective_net_hoisted():
		net_status_label.text = "吊网已满并起吊离道，余货将直落坞底"
	elif sim.net_locked:
		net_status_label.text = "当前网位：x=%d..%d, y=%d（已开剪，三刀间锁定）" % [
			sim.net_x, sim.net_x + ShipSim.NET_WIDTH - 1, ShipSim.NET_ROW
		]
	else:
		net_status_label.text = "当前网位：x=%d..%d, y=%d（开剪前可横移）" % [
			sim.net_x, sim.net_x + ShipSim.NET_WIDTH - 1, ShipSim.NET_ROW
		]

	cut_a_btn.disabled = animating or not sim.can_cut("A")
	cut_b_btn.disabled = animating or not sim.can_cut("B")
	cut_c_btn.disabled = animating or not sim.can_cut("C")

	cut_a_btn.text = "A 已剪" if sim.cut_points["A"] else "剪 [A] 铜板顶挂点"
	cut_b_btn.text = "B 已剪" if sim.cut_points["B"] else "剪 [B] 瓷盘左吊带"
	cut_c_btn.text = "C 已剪" if sim.cut_points["C"] else "剪 [C] 瓷盘右吊带"

	reset_btn.disabled = animating
	swap_reset_btn.disabled = animating


func _refresh_log() -> void:
	var lines: Array[String] = []
	for entry in sim.event_log:
		lines.append("• " + entry)
	log_label.text = "\n".join(lines)


func _refresh_inspection() -> void:
	var report := sim.compute_inspection()
	var other_id := (
		ShipSim.ORDER_PORCELAIN
		if sim.active_order_id == ShipSim.ORDER_COPPER
		else ShipSim.ORDER_COPPER
	)
	var other_report := sim.compute_inspection(other_id)

	var status_header := "【最终验货结算单】" if sim.is_tide_finished() else "【实时预估验货单（未剪完）】"
	var order_tag := (
		"[color=#66ee99]达成完整交货[/color]"
		if report["order_fulfilled"]
		else "[color=#ff8877]未达成当前订单[/color]"
	)
	var seq_str: String = report["cut_sequence"] if report["cut_sequence"] != "" else "尚未开剪"

	inspection_label.text = (
		"%s\n"
		+ "当前订单：%s（%s）\n"
		+ "剪切顺序：%s\n"
		+ "竖挂铜板：%s -> [b]%d 币[/b]\n"
		+ "瓷器托盘：%s -> [b]%d 币[/b]\n"
		+ "订单完整奖：[b]+%d 币[/b]\n"
		+ "--------------------------------\n"
		+ "[b]实收总额：%d 游戏币[/b]\n"
		+ "[color=#aabbcc]若接【%s】：同拆法实收 %d 币[/color]"
	) % [
		status_header,
		report["order_name"],
		order_tag,
		seq_str,
		report["copper_state_text"],
		report["copper_coin"],
		report["porcelain_state_text"],
		report["porcelain_coin"],
		report["order_bonus"],
		report["total_coin"],
		other_report["order_name"],
		other_report["total_coin"],
	]


func _clone_items(src: Dictionary) -> Dictionary:
	var copy: Dictionary = {}
	for k in src:
		var item_copy: Dictionary = src[k].duplicate(true)
		copy[k] = item_copy
	return copy


func _save_screenshot(path: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(path)


func _click_cut_and_verify(
	cut_id: String,
	expect_net_hoisted_throughout: bool,
	mid_item_id: String = "",
	mid_row_y: int = -1,
	mid_capture_path: String = ""
) -> bool:
	var btn_map := {
		"A": cut_a_btn,
		"B": cut_b_btn,
		"C": cut_c_btn,
	}
	var btn: Button = btn_map[cut_id]
	if btn.disabled:
		push_error("Cut button %s is unexpectedly disabled" % cut_id)
		return false

	btn.pressed.emit()
	var mid_captured := false
	while animating:
		if expect_net_hoisted_throughout and not dock_view.display_state.get("net_hoisted", false):
			push_error("FAIL: Net reappeared during cut %s animation!" % cut_id)
			return false
		if not mid_captured and mid_capture_path != "" and mid_item_id != "":
			var item_cells: Array = dock_view.display_state.get("items", {}).get(mid_item_id, {}).get("cells", [])
			var max_y := -1
			for c in item_cells:
				max_y = maxi(max_y, c.y)
			if max_y == mid_row_y:
				mid_captured = true
				await get_tree().process_frame
				var img: Image = get_viewport().get_texture().get_image()
				img.save_png(mid_capture_path)
				continue
		await get_tree().process_frame

	if expect_net_hoisted_throughout and not dock_view.display_state.get("net_hoisted", false):
		push_error("FAIL: Net not hoisted at end of cut %s!" % cut_id)
		return false
	if mid_capture_path != "" and not mid_captured:
		push_error("FAIL: Did not observe %s at row y=%d during cut %s" % [mid_item_id, mid_row_y, cut_id])
		return false
	return true


func _run_auto_capture(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. Initial state (Order 1: Copper Plate)
	order_copper_btn.pressed.emit()
	reset_btn.pressed.emit()
	await _save_screenshot(out_dir.path_join("01_initial_state.png"))

	# 2. Copper route via real UI button clicks: A -> B -> C under Order 1 (expected total = 100)
	if not await _click_cut_and_verify("A", false):
		get_tree().quit(1)
		return
	if not await _click_cut_and_verify("B", true):
		get_tree().quit(1)
		return
	if not await _click_cut_and_verify(
		"C",
		true,
		"porcelain",
		ShipSim.NET_ROW,
		out_dir.path_join("07_copper_route_cutC_passing_y5_no_net.png")
	):
		get_tree().quit(1)
		return
	for line in sim.event_log:
		if line.contains("吊网仍空"):
			push_error("FAIL: Log contains stale '吊网仍空' on ABC route: " + line)
			get_tree().quit(1)
			return
	await _save_screenshot(out_dir.path_join("02_copper_route_ABC_order1.png"))

	# 3. Switch to Order 2 on the same finished cut (expected total = 30, trajectory unchanged)
	order_porcelain_btn.pressed.emit()
	await _save_screenshot(out_dir.path_join("03_copper_route_ABC_order2_switched.png"))

	# 4. Porcelain route frame 1 via real UI button click: Cut B only (expected no drop, net empty)
	reset_btn.pressed.emit()
	if not await _click_cut_and_verify("B", false):
		get_tree().quit(1)
		return
	await _save_screenshot(out_dir.path_join("04_porcelain_frame1_cutB_nodrop.png"))

	# 5. Porcelain route complete via real UI button clicks: C -> A under Order 2 (expected total = 128)
	if not await _click_cut_and_verify("C", false):
		get_tree().quit(1)
		return
	if not await _click_cut_and_verify(
		"A",
		true,
		"copper",
		ShipSim.NET_ROW,
		out_dir.path_join("08_porcelain_route_cutA_passing_y5_no_net.png")
	):
		get_tree().quit(1)
		return
	await _save_screenshot(out_dir.path_join("05_porcelain_route_BCA_order2.png"))

	# 6. Switch to Order 1 on same finished cut (expected total = 44)
	order_copper_btn.pressed.emit()
	await _save_screenshot(out_dir.path_join("06_porcelain_route_BCA_order1_switched.png"))

	# 7. Symmetric route A -> C -> B click verification (ensure C log omits stale net state)
	reset_btn.pressed.emit()
	if not await _click_cut_and_verify("A", false):
		get_tree().quit(1)
		return
	if not await _click_cut_and_verify("C", true):
		get_tree().quit(1)
		return
	if not await _click_cut_and_verify("B", true):
		get_tree().quit(1)
		return
	for line in sim.event_log:
		if line.contains("吊网仍空"):
			push_error("FAIL: Log contains stale '吊网仍空' on ACB route: " + line)
			get_tree().quit(1)
			return

	print("AUTO_CAPTURE_DONE:" + out_dir)
	get_tree().quit(0)
