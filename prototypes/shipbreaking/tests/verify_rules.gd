extends SceneTree
## Headless deterministic rule verification for Issue #3 acceptance cases.

const ShipSimScript = preload("res://scripts/ship_sim.gd")


func _init() -> void:
	var failures: Array[String] = []

	_test_copper_route(failures)
	_test_porcelain_route(failures)
	_test_all_six_permutations(failures)
	_test_net_movement_and_partial_miss(failures)

	if failures.is_empty():
		print("ALL_RULES_PASSED: Issue #3 acceptance matrix (6 permutations, step coords, 100/30/44/128 payouts) verified.")
		quit(0)
	else:
		for f in failures:
			push_error("FAIL: " + f)
		quit(1)


func _assert(cond: bool, msg: String, failures: Array[String]) -> void:
	if not cond:
		failures.append(msg)


func _test_copper_route(failures: Array[String]) -> void:
	var sim = ShipSimScript.new()
	sim.reset(ShipSimScript.ORDER_COPPER)

	var r1: Dictionary = sim.apply_cut("A")
	_assert(r1["ok"], "Cut A failed", failures)
	_assert(sim.items["copper"]["status"] == ShipSimScript.ItemStatus.HOISTED_INTACT, "Copper should be hoisted after A", failures)
	_assert(sim.items["copper"]["caught_cells"] == [Vector2i(2, 3), Vector2i(2, 4)], "Copper caught cells mismatch", failures)
	_assert(sim.items["porcelain"]["status"] == ShipSimScript.ItemStatus.SUSPENDED, "Porcelain should stay suspended after A", failures)
	_assert(sim.net_hoisted, "Net should be hoisted after catching copper", failures)

	var r2: Dictionary = sim.apply_cut("B")
	_assert(r2["step_frames"].is_empty(), "Cut B after A should not drop porcelain", failures)
	_assert(sim.items["porcelain"]["status"] == ShipSimScript.ItemStatus.SUSPENDED, "Porcelain should still hang on C after B", failures)
	_assert(not r2["summary"].contains("吊网仍空"), "Cut B after A must not log '吊网仍空'", failures)
	_assert(r2["summary"].contains("右吊带 C 仍承托"), "Cut B log should mention right strap C holding", failures)

	var r3: Dictionary = sim.apply_cut("C")
	_assert(r3["ok"], "Cut C failed", failures)
	_assert(sim.items["porcelain"]["status"] == ShipSimScript.ItemStatus.DROPPED_DAMAGED, "Porcelain should shatter on floor after C", failures)
	_assert(sim.items["porcelain"]["cells"] == [Vector2i(3, 7), Vector2i(4, 7)], "Porcelain floor cells mismatch", failures)

	var rep_copper: Dictionary = sim.compute_inspection(ShipSimScript.ORDER_COPPER)
	var rep_porc: Dictionary = sim.compute_inspection(ShipSimScript.ORDER_PORCELAIN)
	_assert(rep_copper["total_coin"] == 100, "ABC + Copper Order expected 100, got %d" % rep_copper["total_coin"], failures)
	_assert(rep_porc["total_coin"] == 30, "ABC + Porcelain Order expected 30, got %d" % rep_porc["total_coin"], failures)

	# Symmetric route A -> C -> B: cut C after A must also omit '吊网仍空'
	var sym = ShipSimScript.new()
	sym.reset(ShipSimScript.ORDER_COPPER)
	sym.apply_cut("A")
	var sym_r2: Dictionary = sym.apply_cut("C")
	_assert(sym_r2["step_frames"].is_empty(), "Cut C after A should not drop porcelain", failures)
	_assert(not sym_r2["summary"].contains("吊网仍空"), "Cut C after A must not log '吊网仍空'", failures)
	_assert(sym_r2["summary"].contains("左吊带 B 仍承托"), "Cut C log should mention left strap B holding", failures)
	sym.apply_cut("B")
	_assert(sym.compute_inspection(ShipSimScript.ORDER_COPPER)["total_coin"] == 100, "ACB + Copper Order expected 100", failures)


func _test_porcelain_route(failures: Array[String]) -> void:
	var sim = ShipSimScript.new()
	sim.reset(ShipSimScript.ORDER_PORCELAIN)

	# Cut 1: B -> C still holds porcelain, NO drop, net still empty
	var r1: Dictionary = sim.apply_cut("B")
	_assert(r1["step_frames"].is_empty(), "Cut B first should produce 0 drop steps", failures)
	_assert(not sim.net_hoisted, "Net must stay empty after B", failures)
	_assert(sim.items["porcelain"]["cells"] == [Vector2i(3, 2), Vector2i(4, 2)], "Porcelain must stay at (3,2)(4,2) after B", failures)

	# Cut 2: C -> porcelain drops to (3,4)(4,4) caught intact, copper stays at (2,1)(2,2)
	var r2: Dictionary = sim.apply_cut("C")
	_assert(r2["ok"], "Cut C failed", failures)
	_assert(sim.items["porcelain"]["status"] == ShipSimScript.ItemStatus.HOISTED_INTACT, "Porcelain should be hoisted after B->C", failures)
	_assert(sim.items["porcelain"]["caught_cells"] == [Vector2i(3, 4), Vector2i(4, 4)], "Porcelain caught cells mismatch", failures)
	_assert(sim.items["copper"]["status"] == ShipSimScript.ItemStatus.SUSPENDED, "Copper must stay suspended after B->C", failures)

	# Cut 3: A -> copper drops to (2,6)(2,7) bent
	var r3: Dictionary = sim.apply_cut("A")
	_assert(r3["ok"], "Cut A failed", failures)
	_assert(sim.items["copper"]["status"] == ShipSimScript.ItemStatus.DROPPED_DAMAGED, "Copper should bend on floor after B->C->A", failures)
	_assert(sim.items["copper"]["cells"] == [Vector2i(2, 6), Vector2i(2, 7)], "Copper floor cells mismatch", failures)

	var rep_porc: Dictionary = sim.compute_inspection(ShipSimScript.ORDER_PORCELAIN)
	var rep_copper: Dictionary = sim.compute_inspection(ShipSimScript.ORDER_COPPER)
	_assert(rep_porc["total_coin"] == 128, "BCA + Porcelain Order expected 128, got %d" % rep_porc["total_coin"], failures)
	_assert(rep_copper["total_coin"] == 44, "BCA + Copper Order expected 44, got %d" % rep_copper["total_coin"], failures)


func _test_all_six_permutations(failures: Array[String]) -> void:
	var expected_copper_catch := ["ABC", "ACB", "BAC", "CAB"]
	var expected_porc_catch := ["BCA", "CBA"]

	for seq in expected_copper_catch:
		var sim = ShipSimScript.new()
		sim.reset(ShipSimScript.ORDER_COPPER)
		for i in range(3):
			sim.apply_cut(seq.substr(i, 1))
		_assert(sim.hoisted_item_id == "copper", "%s should hoist copper" % seq, failures)
		_assert(sim.compute_inspection(ShipSimScript.ORDER_COPPER)["total_coin"] == 100, "%s copper order payout != 100" % seq, failures)
		_assert(sim.compute_inspection(ShipSimScript.ORDER_PORCELAIN)["total_coin"] == 30, "%s porcelain order payout != 30" % seq, failures)

	for seq in expected_porc_catch:
		var sim = ShipSimScript.new()
		sim.reset(ShipSimScript.ORDER_PORCELAIN)
		for i in range(3):
			sim.apply_cut(seq.substr(i, 1))
		_assert(sim.hoisted_item_id == "porcelain", "%s should hoist porcelain" % seq, failures)
		_assert(sim.compute_inspection(ShipSimScript.ORDER_PORCELAIN)["total_coin"] == 128, "%s porcelain order payout != 128" % seq, failures)
		_assert(sim.compute_inspection(ShipSimScript.ORDER_COPPER)["total_coin"] == 44, "%s copper order payout != 44" % seq, failures)


func _test_net_movement_and_partial_miss(failures: Array[String]) -> void:
	var sim = ShipSimScript.new()
	sim.reset(ShipSimScript.ORDER_PORCELAIN)
	# Move net left to x=1..3 (partially misses porcelain at x=3,4)
	_assert(sim.move_net(-1), "Should allow moving net before cut 1", failures)
	_assert(sim.net_x == 1, "net_x should be 1", failures)

	sim.apply_cut("B")
	_assert(not sim.move_net(1), "Should lock net after cut 1", failures)
	sim.apply_cut("C")
	_assert(sim.items["porcelain"]["status"] == ShipSimScript.ItemStatus.DROPPED_DAMAGED, "Net at x=1..3 cannot fully hold x=3..4 porcelain", failures)
	_assert(not sim.net_hoisted, "Net must stay empty if porcelain missed", failures)
	sim.apply_cut("A")
	_assert(sim.items["copper"]["status"] == ShipSimScript.ItemStatus.HOISTED_INTACT, "Net at x=1..3 should still catch x=2 copper", failures)
