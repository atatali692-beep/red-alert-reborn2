extends SceneTree
## Automated headless Stage 6 verification suite:
## - buildings_stage6_atlas.png & atlases_meta.json v1.4.0 keys
## - Simultaneous 4-tab production queues (building + defense) & prerequisite gating
## - Radar Dome minimap gating (no radar -> online -> low-power offline -> destroyed)
## - Arc Lance Spire & Iron Bunker Cannon combat firing checks
## - Integrated 30 Hz Stage 6 simulation benchmark
## Run via: godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage6_tests.gd

var _failures: int = 0
var _passes: int = 0


func _init() -> void:
	print("=== Red Alert Reborn — Stage 6 Automated Tests ===")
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

	_assert_true(bool(registry.call("load_all")), "DataRegistry loads Stage 6 catalogs")

	# 1. Stage 6 atlas & metadata verification
	var meta_path: String = "res://assets/sprites/atlases_meta.json"
	var meta_file: FileAccess = FileAccess.open(meta_path, FileAccess.READ)
	var meta_parsed: Variant = JSON.parse_string(meta_file.get_as_text())
	meta_file.close()
	var s6_meta: Dictionary = {}
	var schema_ver: String = ""
	if typeof(meta_parsed) == TYPE_DICTIONARY:
		var md: Dictionary = meta_parsed
		schema_ver = str(md.get("schema_version", ""))
		s6_meta = md.get("buildings_stage6", {}).get("buildings", {})
	_assert_true(schema_ver == "1.4.0", "atlases_meta.json schema bumped to 1.4.0")
	for req_key in ["radar_aegis", "spire_aegis", "turret_pact"]:
		_assert_true(s6_meta.has(req_key), "Stage 6 atlas entry present: %s" % req_key)

	var radar_def: Dictionary = registry.call("get_building", "aegis_radar_dome")
	var spire_def: Dictionary = registry.call("get_building", "aegis_arc_spire")
	var bunker_def: Dictionary = registry.call("get_building", "iron_bunker_turret")
	_assert_true(
		bool(radar_def.get("is_radar", false))
		and str(radar_def.get("visual_style", "")) == "radar_aegis",
		"Radar Dome definition valid with is_radar=true"
	)
	_assert_true(
		str(spire_def.get("category_tab", "")) == "defense"
		and str(spire_def.get("weapon_id", "")) == "aegis_arc_lance",
		"Arc Lance Spire routed to defense tab with aegis_arc_lance"
	)
	_assert_true(
		str(bunker_def.get("faction", "")) == "iron_pact"
		and str(bunker_def.get("weapon_id", "")) == "pact_bunker_cannon",
		"Iron Bunker Cannon configured for iron_pact with pact_bunker_cannon"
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
	var selection := SelectionManager.new()

	for node_ref in [
		world, units, buildings, projectiles, effects, combat, ai, sim,
		resources, production, fog, selection
	]:
		root.add_child(node_ref)

	var pf: String = "aegis_alliance"
	var ef: String = "iron_pact"
	units.set_dependencies(registry, game_mgr)
	buildings.set_dependencies(registry)
	resources.set_dependencies(game_mgr)
	production.set_dependencies(registry)
	world.load_map_data(fc_data)
	resources.reset(world, 5000, pf, ef)
	production.reset()
	fog.setup(world.width, world.height)
	sim.setup(world, units, buildings, projectiles, effects, combat, ai, resources, production, fog)
	selection.setup(units, buildings, world, effects)
	selection.set_economy(resources, production)
	ai.setup(world, units, buildings, resources, production)

	# 2. Spawn starter base (no Radar yet) + enemy Iron Bunker Cannon
	var hq_id: int = buildings.spawn_building("aegis_command_hub", Vector2i(5, 22), world, pf)
	var pwr_id: int = buildings.spawn_building("aegis_power_core", Vector2i(2, 26), world, pf)
	var bar_id: int = buildings.spawn_building("aegis_barracks", Vector2i(9, 24), world, pf)
	var ref_id: int = buildings.spawn_building("aegis_refinery", Vector2i(12, 22), world, pf)
	_assert_true(
		hq_id > 0 and pwr_id > 0 and bar_id > 0 and ref_id > 0,
		"Aegis base with Refinery spawned cleanly"
	)

	# 3. Simultaneous Building + Defense queues & tab filtering
	var bld_items: Array[Dictionary] = production.get_available_items("building", pf)
	var def_items: Array[Dictionary] = production.get_available_items("defense", pf)
	var bld_has_turret: bool = false
	for bi in bld_items:
		if str(bi.get("category_tab", "building")) == "defense":
			bld_has_turret = true
	_assert_true(
		not bld_has_turret and def_items.size() == 2,
		"Defense items separated cleanly from Building tab (def count: %d)" % def_items.size()
	)
	_assert_true(
		not production.can_queue_item("defense", "aegis_arc_spire", pf, buildings),
		"Arc Lance Spire locked until Radar Dome exists"
	)
	_assert_true(
		production.queue_item("building", "aegis_radar_dome", pf, buildings),
		"Queues Radar Dome on building tab"
	)
	_assert_true(
		production.queue_item("defense", "aegis_defense_turret", pf, buildings),
		"Queues Rail Turret simultaneously on defense tab"
	)
	for _p in range(180):
		production.step(0.05, world, units, buildings, resources)
	_assert_true(
		production.get_ready_for_tab(pf, "building") == "aegis_radar_dome"
		and production.get_ready_for_tab(pf, "defense") == "aegis_defense_turret",
		"Both Radar Dome and Rail Turret wait ready simultaneously"
	)

	# 4. Radar Dome gating lifecycle (off -> on -> low-power off -> destroyed off)
	_assert_true(not buildings.has_active_radar(pf), "Radar offline before dome placed")
	var radar_id: int = production.place_ready_building(
		pf, Vector2i(6, 18), world, buildings, units, "building"
	)
	_assert_true(
		radar_id > 0 and buildings.has_active_radar(pf),
		"Placing powered Radar Dome activates tactical radar"
	)
	_assert_true(
		production.can_queue_item("defense", "aegis_arc_spire", pf, buildings),
		"Radar Dome unlocks Arc Lance Spire on defense tab"
	)
	var tur_id: int = production.place_ready_building(
		pf, Vector2i(10, 20), world, buildings, units, "defense"
	)
	_assert_true(tur_id > 0, "Defense tab places Rail Turret cleanly")

	# 5. Arc Lance Spire combat firing check
	var spire_id: int = buildings.spawn_building("aegis_arc_spire", Vector2i(12, 18), world, pf)
	var e_target_id: int = units.spawn_unit("iron_brawler", Vector2i(18, 18), ef)
	var e_target: Dictionary = units.get_unit(e_target_id)
	var e_hp0: float = float(e_target["hp"])
	for _t in range(45):
		sim.run_single_tick(1.0 / 30.0)
	_assert_true(
		spire_id > 0 and float(e_target["hp"]) < e_hp0,
		"Arc Lance Spire hits enemy tank (HP %.1f -> %.1f)" % [e_hp0, float(e_target["hp"])]
	)

	# 6. Iron Bunker Cannon defends Iron Pact base
	var e_hq: int = buildings.spawn_building("iron_outpost_hq", Vector2i(23, 6), world, ef)
	var e_bnk: int = buildings.spawn_building("iron_bunker_turret", Vector2i(19, 10), world, ef)
	var p_probe_id: int = units.spawn_unit("aegis_vanguard", Vector2i(15, 11), pf)
	var p_probe: Dictionary = units.get_unit(p_probe_id)
	var p_hp0: float = float(p_probe["hp"])
	for _tb in range(55):
		sim.run_single_tick(1.0 / 30.0)
	_assert_true(
		e_hq > 0 and e_bnk > 0 and float(p_probe["hp"]) < p_hp0,
		"Iron Bunker Cannon hits player tank (HP %.1f -> %.1f)" % [p_hp0, float(p_probe["hp"])]
	)

	# 7. Low-power disables Radar Dome & Spire
	buildings.apply_damage(pwr_id, 9999.0)
	buildings.apply_damage(hq_id, 9999.0)
	_assert_true(
		buildings.has_radar_building(pf) and not buildings.has_active_radar(pf),
		"Low power disables active Radar while dome remains standing"
	)
	buildings.apply_damage(radar_id, 9999.0)
	_assert_true(not buildings.has_radar_building(pf), "Destroyed Radar clears dome state")

	# 8. Integrated 30 Hz Stage 6 simulation benchmark
	var t0: int = Time.get_ticks_usec()
	for _tk in range(30):
		sim.run_single_tick(1.0 / 30.0)
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 30000.0
	print("Stage 6 Bench 30 Hz | avg tick: %.3f ms" % avg_ms)
	_assert_true(avg_ms < 25.0, "Stage 6 integrated 30 Hz tick under budget (%.3f ms)" % avg_ms)

	print("Stage 6 Summary: %d passed, %d failed" % [_passes, _failures])
	quit(0 if _failures == 0 else 1)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("[PASS] %s" % label)
	else:
		_failures += 1
		push_error("[FAIL] %s" % label)
