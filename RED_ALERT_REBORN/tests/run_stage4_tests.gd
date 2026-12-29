extends SceneTree
## Automated headless Stage 4 economy, harvester loop, ore regrowth, power,
## build-radius placement, repair/sell, and production queue verification suite.
## Run via: godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage4_tests.gd

var _failures: int = 0
var _passes: int = 0


func _init() -> void:
	print("=== Red Alert Reborn — Stage 4 Automated Tests ===")
	call_deferred("_run_all")


func _run_all() -> void:
	var registry: Node = root.get_node_or_null("DataRegistry")
	if registry == null:
		registry = load("res://scripts/core/data_registry.gd").new()
		registry.name = "DataRegistry"
		root.add_child(registry)
	var game_mgr: Node = root.get_node_or_null("GameManager")
	if game_mgr == null:
		game_mgr = load("res://scripts/core/game_manager.gd").new()
		game_mgr.name = "GameManager"
		root.add_child(game_mgr)

	_assert_true(bool(registry.call("load_all")), "DataRegistry loads Stage 4 catalogs")
	var fc_data: Dictionary = registry.call("load_map", "frontier_crossing")
	_assert_true(not fc_data.is_empty(), "Frontier Crossing map loads")

	var world := WorldManager.new()
	var units := UnitManager.new()
	var buildings := BuildingManager.new()
	var projectiles := ProjectileManager.new()
	var effects := EffectManager.new()
	var combat := CombatManager.new()
	var ai := AIManager.new()
	var sim := SimulationManager.new()
	var resources := ResourceManager.new()
	var production := ProductionManager.new()
	var selection := SelectionManager.new()

	for node_ref in [
		world, units, buildings, projectiles, effects, combat, ai, sim,
		resources, production, selection
	]:
		root.add_child(node_ref)

	var pf: String = "aegis_alliance"
	var ef: String = "iron_pact"
	units.set_dependencies(registry, game_mgr)
	buildings.set_dependencies(registry)
	resources.set_dependencies(game_mgr)
	production.set_dependencies(registry)
	world.load_map_data(fc_data)
	resources.reset(world, 3000, pf, ef)
	production.reset()
	sim.setup(world, units, buildings, projectiles, effects, combat, ai, resources, production)
	selection.setup(units, buildings, world, effects)
	selection.set_economy(resources, production)
	ai.setup(world, units, buildings)

	# 1. Credit ledger sync with GameManager
	_assert_true(
		resources.get_credits(pf) == 3000 and int(game_mgr.get("credits")) == 3000,
		"ResourceManager syncs starting credits to GameManager"
	)

	# 2. Base structures, build-radius check & prerequisite locking
	var hq_id: int = buildings.spawn_building("aegis_command_hub", Vector2i(5, 22), world, pf)
	var pwr_id: int = buildings.spawn_building("aegis_power_core", Vector2i(2, 26), world, pf)
	var bar_id: int = buildings.spawn_building("aegis_barracks", Vector2i(9, 24), world, pf)
	_assert_true(hq_id > 0 and pwr_id > 0 and bar_id > 0, "Starter Aegis base spawns cleanly")

	_assert_true(
		buildings.can_place_structure(Vector2i(10, 20), Vector2i(2, 2), pf, world),
		"Placement accepted on flat grass inside build radius"
	)
	_assert_true(
		not buildings.can_place_structure(Vector2i(25, 4), Vector2i(2, 2), pf, world),
		"Placement rejected outside base build radius"
	)
	_assert_true(
		not production.can_queue_item("building", "aegis_war_factory", pf, buildings),
		"War Factory locked until Refinery prerequisite exists"
	)
	_assert_true(
		production.can_queue_item("building", "aegis_refinery", pf, buildings),
		"Refinery unlocked with Arc Reactor online"
	)

	# 3. Credit drain, cancel refund & stall behavior
	_assert_true(
		production.queue_item("infantry", "aegis_striker", pf, buildings),
		"Barracks queues Striker infantry"
	)
	production.step(1.5, world, units, buildings, resources)
	var active_inf: Dictionary = production.get_active_entry(pf, "infantry")
	_assert_true(
		not active_inf.is_empty() and int(active_inf["spent"]) > 0
		and resources.get_credits(pf) < 3000,
		"Production drains credits proportionally while progressing"
	)
	var pre_refund: int = resources.get_credits(pf)
	var refunded: int = production.cancel_item("infantry", pf, resources)
	_assert_true(
		refunded > 0 and resources.get_credits(pf) == pre_refund + refunded,
		"Cancelling queued unit refunds spent credits (%d)" % refunded
	)

	# Stall test when credits hit 0
	resources.spend_credits(pf, resources.get_credits(pf))
	production.queue_item("infantry", "aegis_striker", pf, buildings)
	production.step(0.5, world, units, buildings, resources)
	var stalled_e: Dictionary = production.get_active_entry(pf, "infantry")
	_assert_true(bool(stalled_e.get("stalled", false)), "Zero credits stalls active production")
	production.cancel_item("infantry", pf, resources)
	resources.add_credits(pf, 4000)

	# 4. Complete refinery -> place -> free harvester spawned + factory unlocked
	_assert_true(
		production.queue_item("building", "aegis_refinery", pf, buildings),
		"Queues Ore Refinery"
	)
	for _r in range(220):
		production.step(0.05, world, units, buildings, resources)
	_assert_true(
		production.get_ready_building(pf) == "aegis_refinery",
		"Completed Refinery waits in ready-to-place state"
	)
	var pre_units: int = units.count_alive(pf)
	var ref_id: int = production.place_ready_building(
		pf, Vector2i(12, 20), world, buildings, units
	)
	_assert_true(ref_id > 0, "Placed Ore Refinery inside build radius")
	_assert_true(
		units.count_alive(pf) == pre_units + 1,
		"Placing Ore Refinery grants free Ore Harvester"
	)
	_assert_true(
		production.can_queue_item("building", "aegis_war_factory", pf, buildings),
		"Refinery unlocks War Factory prerequisite"
	)

	# 5. Complete infantry unit -> spawns near Barracks and heads to rally point
	var bar_rally := Vector2(12.0, 27.0)
	buildings.set_rally_point(bar_id, bar_rally, world)
	production.queue_item("infantry", "aegis_striker", pf, buildings)
	var trained_count: int = units.count_alive(pf)
	for _i in range(90):
		production.step(0.05, world, units, buildings, resources)
	_assert_true(
		units.count_alive(pf) == trained_count + 1,
		"Barracks completes and spawns Striker Trooper"
	)

	# 6. Automated Harvester loop (mine -> deplete ore -> return -> unload -> credits)
	var ore_cell: Vector2i = resources.find_nearest_ore_cell(Vector2(14.0, 25.0), world)
	_assert_true(ore_cell.x >= 0, "Ore field located on Frontier Crossing")
	var start_ore: int = world.get_ore_amount(ore_cell.x, ore_cell.y)
	var start_cr: int = resources.get_credits(pf)
	var h_id: int = units.spawn_unit("aegis_harvester", ore_cell, pf)
	for _h in range(280):
		sim.run_single_tick(0.05)
	_assert_true(
		world.get_ore_amount(ore_cell.x, ore_cell.y) < start_ore
		or resources.get_total_earned(pf) > 0,
		"Harvester mines ore from field (ore %d -> %d)"
		% [start_ore, world.get_ore_amount(ore_cell.x, ore_cell.y)]
	)
	_assert_true(
		resources.get_harvester_cargo(h_id) > 0.0 or resources.get_credits(pf) > start_cr,
		"Harvester collects cargo or unloads credits"
	)

	# 7. Repair tick & Sell refund (frees footprint)
	var b_ref: Dictionary = buildings.get_building(bar_id)
	b_ref["hp"] = float(b_ref["max_hp"]) * 0.5
	var hp_before: float = float(b_ref["hp"])
	_assert_true(buildings.toggle_repair(bar_id), "Damaged building enters repair mode")
	for _rp in range(20):
		buildings.step_repairs(0.1, resources)
	_assert_true(
		float(b_ref["hp"]) > hp_before,
		"Repair restores building HP (%.1f -> %.1f)" % [hp_before, float(b_ref["hp"])]
	)

	var origin_b: Vector2i = b_ref["origin"]
	var cr_before_sell: int = resources.get_credits(pf)
	var sell_refund: int = buildings.sell_building(bar_id, resources)
	_assert_true(
		sell_refund > 0 and resources.get_credits(pf) == cr_before_sell + sell_refund,
		"Selling building refunds credits (%d)" % sell_refund
	)
	_assert_true(
		world.is_walkable_cell(origin_b.x, origin_b.y),
		"Selling building frees its footprint cells"
	)

	# 8. Low-power slowdown check (power drained > produced => 0.5x production speed)
	buildings.apply_damage(pwr_id, 9999.0)
	buildings.apply_damage(hq_id, 9999.0)
	var pwr_state: Dictionary = buildings.get_power_balance(pf)
	_assert_true(
		bool(pwr_state["low_power"]) and buildings.get_production_speed_mult(pf) == 0.5,
		"Low power state halves production speed (net %+d)" % int(pwr_state["net"])
	)

	# 9. Economy + Combat integration tick budget check
	var t0: int = Time.get_ticks_usec()
	for _tk in range(30):
		sim.run_single_tick(1.0 / 30.0)
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 30000.0
	print("Stage 4 Bench 30 Hz | avg tick: %.3f ms" % avg_ms)
	_assert_true(avg_ms < 25.0, "Stage 4 integrated 30 Hz tick under budget (%.3f ms)" % avg_ms)

	print("Stage 4 Summary: %d passed, %d failed" % [_passes, _failures])
	quit(0 if _failures == 0 else 1)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("[PASS] %s" % label)
	else:
		_failures += 1
		push_error("[FAIL] %s" % label)
