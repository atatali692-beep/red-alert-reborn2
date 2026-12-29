extends SceneTree
## Automated headless Stage 1 acceptance & benchmark test suite.
## Run via: godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage1_tests.gd

var _failures: int = 0
var _passes: int = 0


func _init() -> void:
	print("=== Red Alert Reborn — Stage 1 Automated Tests ===")
	call_deferred("_run_all")


func _run_all() -> void:
	# 1. Initialize DataRegistry and GameManager before constructing dependent managers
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

	var loaded_ok: bool = bool(registry.call("load_all"))
	_assert_true(loaded_ok, "DataRegistry loads all JSON catalogs")
	if not loaded_ok:
		_finish()
		return

	var factions: Dictionary = registry.get("factions")
	_assert_true(factions.has("aegis_alliance"), "Aegis Alliance faction present")
	_assert_true(factions.has("iron_pact"), "Iron Pact faction present")

	# 2. Isometric coordinate round-trip and AStarGrid2D bridge pathfinding
	var world := WorldManager.new()
	root.add_child(world)
	world.build_stage1_map(32, 32)
	var sample_cell := Vector2(12.0, 18.0)
	var iso_pt: Vector2 = world.grid_to_iso(sample_cell, 0.0)
	var round_trip: Vector2 = world.iso_to_grid(iso_pt)
	_assert_true(
		round_trip.distance_to(sample_cell) < 0.01,
		"Isometric grid <-> screen round-trip exact"
	)

	var path: PackedVector2Array = world.find_path(Vector2(10.0, 21.0), Vector2(20.0, 11.0))
	_assert_true(
		path.size() > 4,
		"AStarGrid2D computes bridge crossing path (%d waypoints)" % path.size()
	)
	var hit_water: bool = false
	for wp in path:
		var cell_t: int = world.get_terrain(int(round(wp.x)), int(round(wp.y)))
		if cell_t == WorldManager.TerrainType.WATER:
			hit_water = true
	_assert_true(not hit_water, "Pathfinding never crosses water tiles")

	# 3. SpatialHash2D query correctness
	var sh := SpatialHash2D.new(3.5)
	sh.insert(1, Vector2(5.0, 5.0))
	sh.insert(2, Vector2(6.0, 5.5))
	sh.insert(99, Vector2(25.0, 25.0))
	var found: Array[int] = []
	sh.query_radius(Vector2(5.5, 5.2), 2.5, found)
	_assert_true(
		found.has(1) and found.has(2) and not found.has(99),
		"SpatialHash2D filters local neighbors accurately"
	)

	# 4. Base building footprint & power balance
	var buildings := BuildingManager.new()
	root.add_child(buildings)
	buildings.set_dependencies(registry)
	var hq_id: int = buildings.spawn_building(
		"aegis_command_hub", Vector2i(4, 22), world, "aegis_alliance"
	)
	var brk_id: int = buildings.spawn_building(
		"aegis_barracks", Vector2i(8, 24), world, "aegis_alliance"
	)
	_assert_true(hq_id > 0 and brk_id > 0, "Base buildings spawn cleanly")
	_assert_true(not world.is_walkable_cell(5, 23), "Building footprint blocks walkability")
	var pwr: Dictionary = buildings.get_power_balance("aegis_alliance")
	_assert_true(int(pwr.get("net", 0)) > 0, "Aegis starting base has positive power")

	# 5. Unit spawning, group move, selection, combat & destruction
	var units := UnitManager.new()
	root.add_child(units)
	units.set_dependencies(registry, game_mgr)
	var tank_a: int = units.spawn_unit("aegis_vanguard", Vector2i(10, 20), "aegis_alliance")
	var tank_b: int = units.spawn_unit("aegis_vanguard", Vector2i(11, 21), "aegis_alliance")
	var enemy_id: int = units.spawn_unit("iron_conscript", Vector2i(12, 20), "iron_pact")
	_assert_true(tank_a > 0 and tank_b > 0 and enemy_id > 0, "Units spawn from JSON definitions")

	units.set_unit_selected(tank_a, true)
	units.set_unit_selected(tank_b, true)
	var sel_ids: Array[int] = units.get_selected_ids()
	_assert_true(sel_ids.size() == 2, "Multiple units selected")

	units.issue_group_move(sel_ids, Vector2(14.0, 18.0), world, false)
	var t_dict: Dictionary = units.get_unit(tank_a)
	_assert_true(
		(t_dict["path"] as PackedVector2Array).size() > 0,
		"Group move assigns AStarGrid2D path"
	)

	var dmg_heavy: float = float(
		registry.call("compute_damage", "aegis_rail_cannon", "heavy_armor", 0.0)
	)
	var dmg_inf: float = float(
		registry.call("compute_damage", "aegis_rail_cannon", "infantry", 0.0)
	)
	_assert_true(
		dmg_heavy > dmg_inf,
		"AP precision weapon deals higher damage vs heavy armor than infantry"
	)

	# 6. Full combat + projectile + effect pipeline tick test
	var projectiles := ProjectileManager.new()
	root.add_child(projectiles)
	var effects := EffectManager.new()
	root.add_child(effects)
	var combat := CombatManager.new()
	root.add_child(combat)

	var ai := AIManager.new()
	root.add_child(ai)
	ai.setup(world, units, buildings)

	var sim := SimulationManager.new()
	root.add_child(sim)
	sim.setup(world, units, buildings, projectiles, effects, combat, ai)

	var weapon: Dictionary = registry.call("get_weapon", "aegis_rail_cannon")
	projectiles.spawn(
		Vector2(10.0, 20.0),
		Vector2(12.0, 20.0),
		"unit",
		enemy_id,
		"aegis_alliance",
		weapon
	)
	for _t in range(15):
		projectiles.step(0.05, units, buildings, effects)
	var enemy_after: Dictionary = units.get_unit(enemy_id)
	_assert_true(
		float(enemy_after["hp"]) < float(enemy_after["max_hp"]),
		"Projectile impact applies Verses damage"
	)

	var destroyed: bool = units.apply_damage(enemy_id, 500.0)
	_assert_true(
		destroyed and not bool(units.get_unit(enemy_id)["alive"]),
		"Lethal damage destroys target unit"
	)

	# 7. Multi-tick benchmark check at 20, 30, and 60 Hz
	for hz in [20, 30, 60]:
		var dt: float = 1.0 / float(hz)
		var start_usec: int = Time.get_ticks_usec()
		for _i in range(30):
			sim.run_single_tick(dt)
		var elapsed_ms: float = float(Time.get_ticks_usec() - start_usec) / 1000.0
		print("  [BENCH] 30 ticks @ %d Hz completed in %.3f ms" % [hz, elapsed_ms])

	# 8. Stage 1 baked 2D sprite atlas & manifest presence checks
	var expected_atlases: Array[String] = [
		"res://assets/assets_manifest.json",
		"res://assets/sprites/atlases_meta.json",
		"res://assets/sprites/terrain_atlas.png",
		"res://assets/sprites/ore_atlas.png",
		"res://assets/sprites/buildings_atlas.png",
		"res://assets/sprites/explosion_atlas.png",
		"res://assets/sprites/vanguard_tank_atlas.png",
		"res://assets/sprites/ironclad_tank_atlas.png",
		"res://assets/sprites/harvester_atlas.png",
		"res://assets/sprites/infantry_atlas.png",
	]
	var missing_atlases: int = 0
	for res_path in expected_atlases:
		if not FileAccess.file_exists(res_path):
			missing_atlases += 1
			push_error("  [MISSING] %s" % res_path)
	_assert_true(missing_atlases == 0, "All Stage 1 baked sprite atlases and manifests present")

	_finish()


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("  [PASS] %s" % label)
	else:
		_failures += 1
		push_error("  [FAIL] %s" % label)


func _finish() -> void:
	print("Passed: %d | Failed: %d" % [_passes, _failures])
	if _passes == 0 or _failures > 0:
		quit(1)
	else:
		quit(0)
