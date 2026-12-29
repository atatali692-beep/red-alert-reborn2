extends SceneTree
## Automated headless Stage 2 world, map loader, auto-tile & chunk verification suite.
## Run via: godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage2_tests.gd

var _failures: int = 0
var _passes: int = 0


func _init() -> void:
	print("=== Red Alert Reborn — Stage 2 Automated Tests ===")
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

	_assert_true(bool(registry.call("load_all")), "DataRegistry loads core catalogs")

	var catalog: Array = registry.call("get_map_catalog")
	_assert_true(catalog.size() >= 3, "At least 3 playable Stage 2 maps registered")

	var world := WorldManager.new()
	root.add_child(world)
	var prev_area: float = 0.0

	for entry in catalog:
		var map_id: String = str(entry["id"])
		var map_path: String = str(entry["path"])
		var map_data: Dictionary = registry.call("load_map", map_path)
		_assert_true(not map_data.is_empty(), "Map JSON loads: %s" % map_id)
		_assert_true(world.load_map_data(map_data), "WorldManager builds map: %s" % map_id)

		var water_cnt: int = 0
		var bridge_cnt: int = 0
		var cliff_cnt: int = 0
		var ramp_cnt: int = 0
		var ore_cnt: int = 0
		var shore_cnt: int = 0
		var dirt_cnt: int = 0
		var road_cnt: int = 0
		for y in range(world.height):
			for x in range(world.width):
				var t: int = world.get_terrain(x, y)
				if t == WorldManager.TerrainType.WATER:
					water_cnt += 1
					if world.get_shore_mask(x, y) > 0:
						shore_cnt += 1
				elif t == WorldManager.TerrainType.BRIDGE:
					bridge_cnt += 1
				elif t == WorldManager.TerrainType.CLIFF:
					cliff_cnt += 1
				elif t == WorldManager.TerrainType.RAMP:
					ramp_cnt += 1
				elif t == WorldManager.TerrainType.ORE:
					ore_cnt += 1
				elif t == WorldManager.TerrainType.DIRT:
					dirt_cnt += 1
				elif t == WorldManager.TerrainType.ROAD:
					road_cnt += 1

		_assert_true(
			water_cnt > 0 and shore_cnt > 0,
			"%s has water (%d) with directional shoreline masks (%d)" % [map_id, water_cnt, shore_cnt]
		)
		_assert_true(
			bridge_cnt > 0 and road_cnt > 0,
			"%s has bridges (%d) and roads (%d)" % [map_id, bridge_cnt, road_cnt]
		)
		_assert_true(
			cliff_cnt > 0 and ramp_cnt > 0,
			"%s has cliffs (%d) and walkable ramps (%d)" % [map_id, cliff_cnt, ramp_cnt]
		)
		_assert_true(
			ore_cnt > 0 and dirt_cnt > 0,
			"%s has ore fields (%d) and dirt variation (%d)" % [map_id, ore_cnt, dirt_cnt]
		)
		_assert_true(
			world.get_total_chunks() >= 16,
			"%s partitions into %d spatial chunks" % [map_id, world.get_total_chunks()]
		)

		var bounds: Rect2 = world.get_world_iso_bounds()
		var area: float = bounds.size.x * bounds.size.y
		_assert_true(area > prev_area, "%s iso bounds scale up cleanly" % map_id)
		prev_area = area

		var pu_list: Array = map_data.get("player_units", [])
		var eu_list: Array = map_data.get("enemy_units", [])
		if not pu_list.is_empty() and not eu_list.is_empty():
			var pc: Array = pu_list[0]["cell"]
			var ec: Array = eu_list[0]["cell"]
			var start_v := Vector2(float(pc[0]), float(pc[1]))
			var goal_v := Vector2(float(ec[0]), float(ec[1]))
			var path: PackedVector2Array = world.find_path(start_v, goal_v)
			var hit_water: bool = false
			for wp in path:
				var wt: int = world.get_terrain(int(round(wp.x)), int(round(wp.y)))
				if wt == WorldManager.TerrainType.WATER:
					hit_water = true
			_assert_true(
				path.size() > 5 and not hit_water,
				"%s finds dry unit-to-unit path (%d steps)" % [map_id, path.size()]
			)

	# Buildability & elevation-aware picking checks on Frontier Crossing
	var fc_data: Dictionary = registry.call("load_map", "frontier_crossing")
	world.load_map_data(fc_data)
	_assert_true(
		world.can_place_building(Vector2i(5, 22), Vector2i(2, 2)),
		"Flat grass build footprint accepted"
	)
	_assert_true(
		not world.can_place_building(Vector2i(15, 15), Vector2i(2, 2)),
		"Water build footprint rejected"
	)
	_assert_true(
		not world.can_place_building(Vector2i(4, 3), Vector2i(2, 2)),
		"Cliff build footprint rejected"
	)
	world.set_building_footprint(Vector2i(5, 22), Vector2i(2, 2), true)
	_assert_true(
		not world.can_place_building(Vector2i(5, 22), Vector2i(2, 2)),
		"Occupied building footprint rejected"
	)
	var dirty_after: Array[Vector2i] = world.consume_dirty_chunks()
	_assert_true(dirty_after.size() > 0, "Modifying footprint marks terrain chunk dirty")

	var elev_cell := Vector2(6.0, 4.0)
	var iso_elev: Vector2 = world.grid_to_iso(elev_cell, float(world.get_elevation(6, 4)))
	var picked: Vector2 = world.iso_to_grid_accurate(iso_elev)
	_assert_true(
		picked.distance_to(elev_cell) < 0.05,
		"Elevation-aware iso_to_grid_accurate hits elevated plateau"
	)

	# Stage 2 upgraded atlas & metadata check
	var meta_text: String = FileAccess.get_file_as_string("res://assets/sprites/atlases_meta.json")
	var meta: Variant = JSON.parse_string(meta_text)
	var meta_dict: Dictionary = meta if typeof(meta) == TYPE_DICTIONARY else {}
	var schema_ver: String = str(meta_dict.get("schema_version", ""))
	_assert_true(
		schema_ver == "1.2.0",
		"atlases_meta.json upgraded to schema 1.2.0"
	)
	if typeof(meta) == TYPE_DICTIONARY:
		var t_size: Array = (meta as Dictionary).get("terrain", {}).get("size", [0, 0])
		_assert_true(
			int(t_size[0]) == 512 and int(t_size[1]) == 512,
			"terrain_atlas.png upgraded to 512x512 auto-tile atlas"
		)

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
