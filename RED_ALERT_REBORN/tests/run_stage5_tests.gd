extends SceneTree
## Automated headless Stage 5 dedicated building art, defense turret combat
## (powered & low-power offline), 3-state Fog of War, and upgraded enemy AI suite.
## Run via: godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage5_tests.gd

var _failures: int = 0
var _passes: int = 0


func _init() -> void:
	print("=== Red Alert Reborn — Stage 5 Automated Tests ===")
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

	_assert_true(bool(registry.call("load_all")), "DataRegistry loads Stage 5 catalogs")

	# 1. Dedicated building sprite keys in atlases_meta.json & clean definitions
	var meta_path: String = "res://assets/sprites/atlases_meta.json"
	_assert_true(FileAccess.file_exists(meta_path), "atlases_meta.json exists")
	var meta_file: FileAccess = FileAccess.open(meta_path, FileAccess.READ)
	var meta_parsed: Variant = JSON.parse_string(meta_file.get_as_text())
	meta_file.close()
	var b_meta: Dictionary = {}
	if typeof(meta_parsed) == TYPE_DICTIONARY:
		b_meta = (meta_parsed as Dictionary).get("buildings", {}).get("buildings", {})
	for req_key in ["refinery_aegis", "factory_aegis", "turret_aegis"]:
		_assert_true(b_meta.has(req_key), "Dedicated building sprite present: %s" % req_key)

	var ref_def: Dictionary = registry.call("get_building", "aegis_refinery")
	var fac_def: Dictionary = registry.call("get_building", "aegis_war_factory")
	var tur_def: Dictionary = registry.call("get_building", "aegis_defense_turret")
	_assert_true(
		str(ref_def.get("visual_style", "")) == "refinery_aegis"
		and not ref_def.has("role_tint"),
		"Ore Refinery uses dedicated refinery_aegis sprite with no role_tint"
	)
	_assert_true(
		str(fac_def.get("visual_style", "")) == "factory_aegis"
		and not fac_def.has("role_tint"),
		"War Factory uses dedicated factory_aegis sprite with no role_tint"
	)
	_assert_true(
		str(tur_def.get("visual_style", "")) == "turret_aegis"
		and str(tur_def.get("weapon_id", "")) == "aegis_rail_turret",
		"Rail Defense Turret configured with turret_aegis sprite and rail weapon"
	)

	var fc_data: Dictionary = registry.call("load_map", "frontier_crossing")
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
	var fog := FogManager.new()

	for node_ref in [
		world, units, buildings, projectiles, effects, combat, ai, sim,
		resources, production, fog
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
	fog.setup(world.width, world.height)
	sim.setup(world, units, buildings, projectiles, effects, combat, ai, resources, production, fog)
	ai.setup(world, units, buildings, resources, production)

	# 2. Spawn Aegis base + Rail Defense Turret
	var hq_id: int = buildings.spawn_building("aegis_command_hub", Vector2i(5, 22), world, pf)
	var pwr_id: int = buildings.spawn_building("aegis_power_core", Vector2i(2, 26), world, pf)
	var bar_id: int = buildings.spawn_building("aegis_barracks", Vector2i(9, 24), world, pf)
	var tur_id: int = buildings.spawn_building("aegis_defense_turret", Vector2i(11, 20), world, pf)
	_assert_true(
		hq_id > 0 and pwr_id > 0 and bar_id > 0 and tur_id > 0,
		"Aegis base with Rail Defense Turret spawns cleanly"
	)

	# 3. Fog of War 3-state transition check (UNEXPLORED -> VISIBLE -> EXPLORED)
	fog.update_vision(units, buildings, pf, true)
	_assert_true(
		fog.get_state(11, 20) == FogManager.VISIBLE,
		"Turret cell is VISIBLE under Fog of War"
	)
	_assert_true(
		fog.get_state(29, 3) == FogManager.UNEXPLORED,
		"Distant enemy corner starts UNEXPLORED"
	)
	var scout_id: int = units.spawn_unit("aegis_vanguard", Vector2i(27, 5), pf)
	fog.update_vision(units, buildings, pf, true)
	_assert_true(
		fog.get_state(27, 5) == FogManager.VISIBLE,
		"Scout reveals distant corner to VISIBLE"
	)
	units.apply_damage(scout_id, 9999.0)
	fog.update_vision(units, buildings, pf, true)
	_assert_true(
		fog.get_state(27, 5) == FogManager.EXPLORED,
		"Lost scout cell demotes cleanly from VISIBLE to EXPLORED"
	)
	fog.toggle_enabled()
	_assert_true(
		fog.get_state(29, 3) == FogManager.VISIBLE,
		"Toggling Fog off exposes entire map"
	)
	fog.toggle_enabled()

	# 4. Powered Defense Turret fires & damages enemy unit
	var enemy_id: int = units.spawn_unit("iron_brawler", Vector2i(15, 19), ef)
	var enemy_u: Dictionary = units.get_unit(enemy_id)
	var hp_start: float = float(enemy_u["hp"])
	for _t in range(45):
		sim.run_single_tick(1.0 / 30.0)
	_assert_true(
		float(enemy_u["hp"]) < hp_start,
		"Powered Rail Defense Turret hits enemy tank (HP %.1f -> %.1f)"
		% [hp_start, float(enemy_u["hp"])]
	)

	# 5. Low-power offline check for powered defense turrets
	buildings.apply_damage(pwr_id, 9999.0)
	buildings.apply_damage(hq_id, 9999.0)
	var pwr_info: Dictionary = buildings.get_power_balance(pf)
	var tur_b: Dictionary = buildings.get_building(tur_id)
	tur_b["cooldown"] = 0.0
	var hp_offline: float = float(enemy_u["hp"])
	for _off in range(30):
		sim.run_single_tick(1.0 / 30.0)
	_assert_true(
		bool(pwr_info["low_power"]) and float(enemy_u["hp"]) >= hp_offline - 0.1,
		"Low-power state takes Rail Defense Turret offline"
	)

	# 6. Upgraded Enemy AI economy drip, reinforcement cap & wave launch
	var e_hq: int = buildings.spawn_building("iron_outpost_hq", Vector2i(24, 5), world, ef)
	var e_dep: int = buildings.spawn_building("iron_depot", Vector2i(21, 9), world, ef)
	_assert_true(e_hq > 0 and e_dep > 0, "Enemy Iron Pact base spawns")
	resources.add_credits(ef, 800)
	var e_before: int = units.count_alive(ef)
	for _a in range(30):
		ai.step(0.35, _a)
	_assert_true(
		units.count_alive(ef) > e_before,
		"AI spawns reinforcements from credits (%d -> %d)" % [e_before, units.count_alive(ef)]
	)
	_assert_true(
		units.count_alive(ef) <= AIManager.MAX_AI_UNITS,
		"AI respects Android unit cap (%d <= %d)" % [units.count_alive(ef), AIManager.MAX_AI_UNITS]
	)
	_assert_true(
		ai.wave_count >= 1,
		"AI dispatches attack wave toward player base (waves: %d)" % ai.wave_count
	)

	# 7. Integrated Stage 5 30 Hz benchmark
	var t0: int = Time.get_ticks_usec()
	for _tk in range(30):
		sim.run_single_tick(1.0 / 30.0)
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 30000.0
	print("Stage 5 Bench 30 Hz | avg tick: %.3f ms" % avg_ms)
	_assert_true(avg_ms < 25.0, "Stage 5 integrated 30 Hz tick under budget (%.3f ms)" % avg_ms)

	print("Stage 5 Summary: %d passed, %d failed" % [_passes, _failures])
	quit(0 if _failures == 0 else 1)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("[PASS] %s" % label)
	else:
		_failures += 1
		push_error("[FAIL] %s" % label)
