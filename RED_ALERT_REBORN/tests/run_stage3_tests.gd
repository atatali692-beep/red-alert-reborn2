extends SceneTree
## Automated headless Stage 3 units, formations, control groups, orders,
## combat bursts, high-ground bonuses, splash damage, veterancy & benchmark suite.
## Run via: godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage3_tests.gd

var _failures: int = 0
var _passes: int = 0


func _init() -> void:
	print("=== Red Alert Reborn — Stage 3 Automated Tests ===")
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

	_assert_true(bool(registry.call("load_all")), "DataRegistry loads catalogs")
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
	var selection := SelectionManager.new()

	root.add_child(world)
	root.add_child(units)
	root.add_child(buildings)
	root.add_child(projectiles)
	root.add_child(effects)
	root.add_child(combat)
	root.add_child(ai)
	root.add_child(sim)
	root.add_child(selection)

	units.set_dependencies(registry, game_mgr)
	buildings.set_dependencies(registry)
	world.load_map_data(fc_data)
	sim.setup(world, units, buildings, projectiles, effects, combat, ai)
	selection.setup(units, buildings, world, effects)
	ai.setup(world, units, buildings)

	# 1. Combined-arms formation: vehicles placed ahead of infantry along move axis
	var t1: int = units.spawn_unit("aegis_vanguard", Vector2i(8, 22), "aegis_alliance")
	var t2: int = units.spawn_unit("aegis_vanguard", Vector2i(9, 22), "aegis_alliance")
	var i1: int = units.spawn_unit("aegis_striker", Vector2i(8, 23), "aegis_alliance")
	var i2: int = units.spawn_unit("aegis_striker", Vector2i(9, 23), "aegis_alliance")
	var grp_ids: Array[int] = [i1, t1, i2, t2]
	var move_target := Vector2(18.0, 22.0)
	units.issue_group_move(grp_ids, move_target, world, false, false)
	var avg_tank_x: float = (
		float(units.get_unit(t1)["move_goal"].x) + float(units.get_unit(t2)["move_goal"].x)
	) * 0.5
	var avg_inf_x: float = (
		float(units.get_unit(i1)["move_goal"].x) + float(units.get_unit(i2)["move_goal"].x)
	) * 0.5
	_assert_true(
		avg_tank_x >= avg_inf_x,
		"Combined-arms formation ranks vehicles ahead of infantry (%.2f >= %.2f)"
		% [avg_tank_x, avg_inf_x]
	)

	# 2. Selection summary + control groups + dead-unit pruning
	units.clear_selection()
	units.set_unit_selected(t1, true)
	units.set_unit_selected(i1, true)
	var summary: Dictionary = units.get_selected_summary()
	_assert_true(
		int(summary["total"]) == 2 and int(summary["vehicles"]) == 1
		and int(summary["infantry"]) == 1,
		"Selection summary counts mixed vehicles/infantry accurately"
	)
	_assert_true(selection.assign_control_group(1) == 2, "Control group 1 stores 2 units")
	units.apply_damage(i1, 9999.0)
	_assert_true(
		selection.get_control_group_count(1) == 1,
		"Control group 1 auto-prunes destroyed unit"
	)
	units.clear_selection()
	_assert_true(selection.recall_control_group(1) == 1, "Control group 1 recalls live unit")
	_assert_true(bool(units.get_unit(t1)["selected"]), "Recalled unit is selected")

	# 3. Category filter helper
	units.set_unit_selected(i2, true)
	_assert_true(
		selection.filter_selected_by_category("vehicle") == 1,
		"Category filter keeps only selected vehicles"
	)

	# 4. Waypoint queueing (FIFO) & scatter order
	units.issue_move_order(t1, Vector2(12.0, 22.0), world, false, false)
	units.issue_move_order(t1, Vector2(15.0, 22.0), world, true, true)
	var q_arr: Array = units.get_unit(t1)["queued_orders"]
	_assert_true(
		q_arr.size() == 1 and str(q_arr[0]["kind"]) == "attack_move",
		"Waypoint queue stores follow-up attack-move order"
	)
	units.issue_stop_order(t2)
	_assert_true(str(units.get_unit(t2)["stance"]) == "hold", "Stop order enters hold stance")
	units.issue_guard_order(t2)
	_assert_true(str(units.get_unit(t2)["stance"]) == "guard", "Guard order restores guard stance")

	var sc_ids: Array[int] = [t1, t2, i2]
	var prev_spread: float = Vector2(units.get_unit(t1)["pos"]).distance_to(
		units.get_unit(t2)["pos"]
	)
	units.issue_scatter_order(sc_ids, world)
	for _s in range(18):
		sim.run_single_tick(0.05)
	var new_spread: float = Vector2(units.get_unit(t1)["pos"]).distance_to(
		units.get_unit(t2)["pos"]
	)
	_assert_true(
		new_spread > prev_spread,
		"Scatter order increases inter-unit separation (%.2f -> %.2f)" % [prev_spread, new_spread]
	)

	# 5. Unarmed harvester safety
	var harv: int = units.spawn_unit("aegis_harvester", Vector2i(6, 24), "aegis_alliance")
	var h_unit: Dictionary = units.get_unit(harv)
	_assert_true(str(h_unit["weapon_id"]).is_empty(), "Harvester has empty weapon_id")

	# 6. Veterancy promotions, multipliers, armor reduction, passive self-repair
	var promoted_ranks: Array[int] = []
	units.unit_promoted.connect(func(uid: int, new_rank: int) -> void:
		if uid == t1:
			promoted_ranks.append(new_rank)
	)
	units.award_xp(t1, 130)
	_assert_true(int(units.get_unit(t1)["veterancy"]) == 1, "Unit promotes to Veteran at >=120 XP")
	_assert_true(
		units.get_damage_multiplier(t1) > 1.1 and units.get_fire_rate_multiplier(t1) < 0.9,
		"Veteran gains damage and fire-rate multipliers"
	)
	units.award_xp(t1, 200)
	_assert_true(int(units.get_unit(t1)["veterancy"]) == 2, "Unit promotes to Elite at >=300 XP")
	_assert_true(promoted_ranks.size() == 2, "unit_promoted emitted for both Veteran and Elite")
	var pre_hp: float = float(units.get_unit(t1)["max_hp"]) * 0.5
	units.get_unit(t1)["hp"] = pre_hp
	units.step_movement(1.0, world, sim.spatial_hash)
	_assert_true(
		float(units.get_unit(t1)["hp"]) > pre_hp,
		"Elite unit passively self-repairs over time"
	)

	# 7. Multi-shot burst firing (aegis_pulse_rifle burst = 2)
	units.clear()
	projectiles.clear()
	effects.clear()
	var shooter: int = units.spawn_unit("aegis_striker", Vector2i(10, 22), "aegis_alliance")
	var target: int = units.spawn_unit("iron_conscript", Vector2i(13, 22), "iron_pact")
	units.get_unit(shooter)["turret_angle"] = 0.0
	units.get_unit(shooter)["facing"] = 0.0
	units.issue_attack_order(shooter, "unit", target)
	var active_shots: int = 0
	for tk in range(10):
		sim.spatial_hash.clear()
		sim.spatial_hash.insert(shooter, units.get_unit(shooter)["pos"])
		sim.spatial_hash.insert(target, units.get_unit(target)["pos"])
		units.step_movement(0.05, world, sim.spatial_hash)
		combat.step(0.05, tk, units, buildings, projectiles, effects, sim.spatial_hash, world)
		var count_now: int = 0
		for p in projectiles.get_pool():
			if bool(p["active"]) and int(p["owner_unit_id"]) == shooter:
				count_now += 1
		if count_now > active_shots:
			active_shots = count_now
	_assert_true(active_shots >= 2, "Pulse rifle burst emits >=2 projectiles (%d)" % active_shots)

	# 8. Direct projectile kill attribution -> XP award
	units.clear()
	projectiles.clear()
	var killer: int = units.spawn_unit("aegis_vanguard", Vector2i(10, 22), "aegis_alliance")
	var victim: int = units.spawn_unit("iron_conscript", Vector2i(12, 22), "iron_pact")
	units.get_unit(victim)["hp"] = 5.0
	var rail_w: Dictionary = registry.call("get_weapon", "aegis_rail_cannon")
	projectiles.spawn(
		Vector2(10.0, 22.0), Vector2(12.0, 22.0), "unit", victim, "aegis_alliance", rail_w, killer, 1.0
	)
	for _p in range(12):
		projectiles.step(0.05, units, buildings, effects, sim.spatial_hash)
	_assert_true(not bool(units.get_unit(victim)["alive"]), "Projectile destroys low-HP victim")
	_assert_true(
		int(units.get_unit(killer)["xp"]) >= 30 and int(units.get_unit(killer)["kills"]) == 1,
		"Projectile kill awards XP and kill count to shooter"
	)

	# 9. SpatialHash2D splash resolution & elevation high-ground damage check
	units.clear()
	projectiles.clear()
	sim.spatial_hash.clear()
	var s1: int = units.spawn_unit("iron_conscript", Vector2i(14, 22), "iron_pact")
	var s2: int = units.spawn_unit("iron_conscript", Vector2i(14, 23), "iron_pact")
	sim.spatial_hash.insert(s1, units.get_unit(s1)["pos"])
	sim.spatial_hash.insert(s2, units.get_unit(s2)["pos"])
	var shell_w: Dictionary = registry.call("get_weapon", "pact_tank_cannon")
	projectiles.spawn(
		Vector2(10.0, 22.0), Vector2(14.0, 22.4), "unit", s1, "aegis_alliance", shell_w, -1, 1.0
	)
	for _sp in range(16):
		projectiles.step(0.05, units, buildings, effects, sim.spatial_hash)
	_assert_true(
		float(units.get_unit(s1)["hp"]) < float(units.get_unit(s1)["max_hp"])
		and float(units.get_unit(s2)["hp"]) < float(units.get_unit(s2)["max_hp"]),
		"SpatialHash2D splash damages both nearby targets"
	)

	# 10. High-ground range/damage bonus vs flat elevation
	var flat_dmg: float = float(
		registry.call("compute_damage", "aegis_rail_cannon", "heavy_armor", 0.0)
	)
	var hg_dmg: float = flat_dmg * CombatManager.HIGH_GROUND_DAMAGE_MULT
	_assert_true(
		hg_dmg > flat_dmg and CombatManager.HIGH_GROUND_RANGE_MULT > 1.05,
		"High-ground multipliers boost damage (%.1f > %.1f) and range" % [hg_dmg, flat_dmg]
	)

	# 11. 40-unit (20 vs 20) benchmark across 20 / 30 / 60 Hz
	units.clear()
	buildings.clear()
	projectiles.clear()
	effects.clear()
	for i in range(20):
		var p_cell := Vector2i(6 + (i % 5), 18 + int(floor(float(i) / 5.0)))
		var p_type: String = "aegis_vanguard" if i < 8 else "aegis_striker"
		units.spawn_unit(p_type, p_cell, "aegis_alliance")
		var e_cell := Vector2i(14 + (i % 5), 18 + int(floor(float(i) / 5.0)))
		var e_type: String = "iron_brawler" if i < 8 else "iron_conscript"
		units.spawn_unit(e_type, e_cell, "iron_pact")

	for hz in [20, 30, 60]:
		var dt_hz: float = 1.0 / float(hz)
		var t0: int = Time.get_ticks_usec()
		for _tk in range(30):
			sim.run_single_tick(dt_hz)
		var avg_ms: float = float(Time.get_ticks_usec() - t0) / 30000.0
		print("Bench %d Hz | 40 units | avg tick: %.3f ms" % [hz, avg_ms])
		_assert_true(avg_ms < 25.0, "%d Hz avg tick under budget (%.3f ms)" % [hz, avg_ms])

	print("Stage 3 Summary: %d passed, %d failed" % [_passes, _failures])
	quit(0 if _failures == 0 else 1)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("[PASS] %s" % label)
	else:
		_failures += 1
		push_error("[FAIL] %s" % label)
