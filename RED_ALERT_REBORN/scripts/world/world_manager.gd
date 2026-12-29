class_name WorldManager
extends Node
## Manages the 2D isometric battlefield grid, JSON map loading, terrain types,
## elevation tiers, ramps, weighted ore fields, precomputed auto-tile bitmasks
## (shorelines, roads, exposed cliff faces), buildability mask, chunk dirty state,
## coordinate transforms, and AStarGrid2D pathfinding.

signal map_loaded(map_id: String, map_width: int, map_height: int)
signal terrain_chunk_dirty(chunk_x: int, chunk_y: int)

enum TerrainType {
	GRASS,
	ROAD,
	WATER,
	CLIFF,
	BRIDGE,
	ORE,
	DIRT,
	RAMP,
}

const TILE_WIDTH: float = 128.0
const TILE_HEIGHT: float = 64.0
const ELEVATION_STEP_PX: float = 20.0
const CHUNK_SIZE: int = 8

# 4-bit cardinal neighbor masks aligned with WorldManager.grid_to_iso():
#   NE (y - 1) = bit 1 | SE (x + 1) = bit 2 | SW (y + 1) = bit 4 | NW (x - 1) = bit 8
const DIR_NE: int = 1
const DIR_SE: int = 2
const DIR_SW: int = 4
const DIR_NW: int = 8

const TERRAIN_NAME_MAP: Dictionary = {
	"grass": TerrainType.GRASS,
	"road": TerrainType.ROAD,
	"water": TerrainType.WATER,
	"cliff": TerrainType.CLIFF,
	"bridge": TerrainType.BRIDGE,
	"ore": TerrainType.ORE,
	"dirt": TerrainType.DIRT,
	"ramp": TerrainType.RAMP,
}

var width: int = 32
var height: int = 32
var chunks_x: int = 4
var chunks_y: int = 4
var current_map_id: String = "frontier_crossing"
var current_map_title: String = "Frontier Crossing"
var map_biome: String = "temperate"
var camera_focus_cell: Vector2 = Vector2(11.0, 20.0)
var max_elevation: int = 0

var terrain: PackedInt32Array = PackedInt32Array()
var elevation: PackedInt32Array = PackedInt32Array()
var ore_amount: PackedInt32Array = PackedInt32Array()
var blocked_buildings: PackedByteArray = PackedByteArray()
var shore_mask: PackedByteArray = PackedByteArray()
var road_mask: PackedByteArray = PackedByteArray()
var cliff_edge_mask: PackedByteArray = PackedByteArray()
var variant_seed: PackedByteArray = PackedByteArray()
var buildable_mask: PackedByteArray = PackedByteArray()
var chunk_bounds: Array[Rect2] = []
var dirty_chunks: Dictionary = {}

var astar: AStarGrid2D = AStarGrid2D.new()


func build_stage1_map(p_width: int = 32, p_height: int = 32) -> void:
	var fallback := {
		"map_id": "frontier_crossing",
		"title": "Frontier Crossing",
		"biome": "temperate",
		"width": p_width,
		"height": p_height,
		"camera_focus": [11.0, 20.0],
		"features": [
			{"op": "dirt_scatter", "seed": 11, "count": 20, "radius": 1},
			{"op": "diag_band", "axis": "x+y", "min": 29, "max": 31, "terrain": "water", "elevation": 0},
			{
				"op": "rect", "x": 12, "y": 15, "w": 3, "h": 5,
				"terrain": "bridge", "elevation": 0, "only_on": ["water"]
			},
			{
				"op": "rect", "x": 17, "y": 10, "w": 3, "h": 5,
				"terrain": "bridge", "elevation": 0, "only_on": ["water"]
			},
			{
				"op": "line",
				"points": [[6, 23], [13, 23], [13, 12], [23, 12], [23, 7]],
				"width": 1, "terrain": "road", "keep_bridge": true
			},
			{"op": "rect", "x": 4, "y": 2, "w": 5, "h": 5, "terrain": "cliff", "elevation": 2},
			{"op": "rect", "x": 22, "y": 24, "w": 6, "h": 5, "terrain": "cliff", "elevation": 2},
			{"op": "ore_field", "cx": 5, "cy": 15, "radius": 3, "richness": 850},
			{"op": "ore_field", "cx": 25, "cy": 17, "radius": 3, "richness": 900},
			{"op": "ore_field", "cx": 14, "cy": 25, "radius": 3, "richness": 950},
		],
	}
	load_map_data(fallback)


func load_map_data(map_data: Dictionary) -> bool:
	if map_data.is_empty():
		return false
	width = maxi(8, int(map_data.get("width", map_data.get("map_width", 32))))
	height = maxi(8, int(map_data.get("height", map_data.get("map_height", 32))))
	current_map_id = str(map_data.get("map_id", "custom_map"))
	current_map_title = str(map_data.get("title", current_map_id))
	map_biome = str(map_data.get("biome", "temperate"))

	var focus_arr: Array = map_data.get("camera_focus", [width * 0.35, height * 0.62])
	if focus_arr.size() >= 2:
		camera_focus_cell = Vector2(float(focus_arr[0]), float(focus_arr[1]))
	else:
		camera_focus_cell = Vector2(width * 0.5, height * 0.5)

	_allocate_layers()
	var features: Array = map_data.get("features", [])
	for feat in features:
		if typeof(feat) == TYPE_DICTIONARY:
			_apply_feature(feat)

	_recompute_world_derived_layers()
	_rebuild_astar()
	map_loaded.emit(current_map_id, width, height)
	return true


func in_bounds(cx: int, cy: int) -> bool:
	return cx >= 0 and cy >= 0 and cx < width and cy < height


func in_bounds_v(cell: Vector2i) -> bool:
	return in_bounds(cell.x, cell.y)


func get_terrain(cx: int, cy: int) -> int:
	if not in_bounds(cx, cy):
		return TerrainType.CLIFF
	return terrain[cy * width + cx]


func set_terrain(cx: int, cy: int, t: int) -> void:
	if in_bounds(cx, cy):
		terrain[cy * width + cx] = t
		_mark_chunk_dirty_for_cell(cx, cy)


func get_elevation(cx: int, cy: int) -> int:
	if not in_bounds(cx, cy):
		return 0
	return elevation[cy * width + cx]


func set_elevation(cx: int, cy: int, z: int) -> void:
	if in_bounds(cx, cy):
		elevation[cy * width + cx] = z
		_mark_chunk_dirty_for_cell(cx, cy)


func get_ore_amount(cx: int, cy: int) -> int:
	if not in_bounds(cx, cy):
		return 0
	return ore_amount[cy * width + cx]


func set_ore_amount(cx: int, cy: int, amount: int) -> void:
	if not in_bounds(cx, cy):
		return
	var clamped: int = maxi(0, amount)
	var idx: int = cy * width + cx
	ore_amount[idx] = clamped
	if clamped == 0 and terrain[idx] == TerrainType.ORE:
		terrain[idx] = TerrainType.DIRT
	elif clamped > 0 and terrain[idx] != TerrainType.WATER and terrain[idx] != TerrainType.CLIFF:
		terrain[idx] = TerrainType.ORE
	_mark_chunk_dirty_for_cell(cx, cy)


func get_shore_mask(cx: int, cy: int) -> int:
	if not in_bounds(cx, cy):
		return 0
	return shore_mask[cy * width + cx]


func get_road_mask(cx: int, cy: int) -> int:
	if not in_bounds(cx, cy):
		return 0
	return road_mask[cy * width + cx]


func get_cliff_edge_mask(cx: int, cy: int) -> int:
	if not in_bounds(cx, cy):
		return 0
	return cliff_edge_mask[cy * width + cx]


func get_variant_seed(cx: int, cy: int) -> int:
	if not in_bounds(cx, cy):
		return 0
	return variant_seed[cy * width + cx]


func is_cell_buildable(cx: int, cy: int) -> bool:
	if not in_bounds(cx, cy):
		return false
	return buildable_mask[cy * width + cx] == 1


func can_place_building(origin: Vector2i, size: Vector2i) -> bool:
	if size.x <= 0 or size.y <= 0:
		return false
	var ref_elev: int = get_elevation(origin.x, origin.y)
	for dy in range(size.y):
		for dx in range(size.x):
			var tx: int = origin.x + dx
			var ty: int = origin.y + dy
			if not is_cell_buildable(tx, ty):
				return false
			if get_elevation(tx, ty) != ref_elev:
				return false
	return true


func get_chunk_bounds(chunk_x: int, chunk_y: int) -> Rect2:
	var idx: int = chunk_y * chunks_x + chunk_x
	if idx < 0 or idx >= chunk_bounds.size():
		return Rect2()
	return chunk_bounds[idx]


func get_total_chunks() -> int:
	return chunks_x * chunks_y


func consume_dirty_chunks() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for key in dirty_chunks.keys():
		out.append(key as Vector2i)
	dirty_chunks.clear()
	return out


func get_elevation_at_world(world_pos: Vector2) -> float:
	var cx: int = clampi(int(round(world_pos.x)), 0, width - 1)
	var cy: int = clampi(int(round(world_pos.y)), 0, height - 1)
	return float(get_elevation(cx, cy))


func can_step_elevation(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	if not in_bounds_v(from_cell) or not in_bounds_v(to_cell):
		return false
	var z1: int = get_elevation(from_cell.x, from_cell.y)
	var z2: int = get_elevation(to_cell.x, to_cell.y)
	if absi(z1 - z2) <= 1:
		return true
	var t1: int = get_terrain(from_cell.x, from_cell.y)
	var t2: int = get_terrain(to_cell.x, to_cell.y)
	return t1 == TerrainType.RAMP or t2 == TerrainType.RAMP


func is_walkable_cell(cx: int, cy: int) -> bool:
	if not in_bounds(cx, cy):
		return false
	var idx: int = cy * width + cx
	if blocked_buildings[idx] > 0:
		return false
	var t: int = terrain[idx]
	return t != TerrainType.WATER and t != TerrainType.CLIFF


func set_building_footprint(origin: Vector2i, size: Vector2i, blocked: bool) -> void:
	for dy in range(size.y):
		for dx in range(size.x):
			var tx: int = origin.x + dx
			var ty: int = origin.y + dy
			if not in_bounds(tx, ty):
				continue
			var idx: int = ty * width + tx
			if blocked:
				blocked_buildings[idx] += 1
			elif blocked_buildings[idx] > 0:
				blocked_buildings[idx] -= 1
			_update_cell_buildability(tx, ty)
			astar.set_point_solid(Vector2i(tx, ty), not is_walkable_cell(tx, ty))
			_mark_chunk_dirty_for_cell(tx, ty)


func grid_to_iso(world_pos: Vector2, elev_override: float = -1.0) -> Vector2:
	var z: float = elev_override if elev_override >= 0.0 else get_elevation_at_world(world_pos)
	var sx: float = (world_pos.x - world_pos.y) * (TILE_WIDTH * 0.5)
	var sy: float = (world_pos.x + world_pos.y) * (TILE_HEIGHT * 0.5) - z * ELEVATION_STEP_PX
	return Vector2(sx, sy)


func iso_to_grid(iso_pos: Vector2) -> Vector2:
	var half_w: float = TILE_WIDTH * 0.5
	var half_h: float = TILE_HEIGHT * 0.5
	var wx: float = (iso_pos.x / half_w + iso_pos.y / half_h) * 0.5
	var wy: float = (iso_pos.y / half_h - iso_pos.x / half_w) * 0.5
	return Vector2(wx, wy)


func iso_to_grid_accurate(iso_pos: Vector2) -> Vector2:
	# Iteratively refine against local elevation tiers for accurate plateau picking
	for z in range(max_elevation, -1, -1):
		var adjusted := Vector2(iso_pos.x, iso_pos.y + float(z) * ELEVATION_STEP_PX)
		var g: Vector2 = iso_to_grid(adjusted)
		var cx: int = int(round(g.x))
		var cy: int = int(round(g.y))
		if in_bounds(cx, cy) and get_elevation(cx, cy) == z:
			return g
	return iso_to_grid(iso_pos)


func get_world_iso_bounds() -> Rect2:
	var top_p: Vector2 = grid_to_iso(Vector2(0.0, 0.0), float(max_elevation))
	var right_p: Vector2 = grid_to_iso(Vector2(float(width - 1), 0.0), 0.0)
	var bottom_p: Vector2 = grid_to_iso(Vector2(float(width - 1), float(height - 1)), 0.0)
	var left_p: Vector2 = grid_to_iso(Vector2(0.0, float(height - 1)), 0.0)
	var min_x: float = left_p.x - TILE_WIDTH * 0.5
	var max_x: float = right_p.x + TILE_WIDTH * 0.5
	var min_y: float = top_p.y - TILE_HEIGHT * 0.5
	var max_y: float = bottom_p.y + TILE_HEIGHT * 0.5
	return Rect2(min_x, min_y, max_x - min_x, max_y - min_y)


func find_path(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	var start_cell := Vector2i(
		clampi(int(round(from_world.x)), 0, width - 1),
		clampi(int(round(from_world.y)), 0, height - 1)
	)
	var raw_goal := Vector2i(
		clampi(int(round(to_world.x)), 0, width - 1),
		clampi(int(round(to_world.y)), 0, height - 1)
	)
	var goal_cell: Vector2i = find_nearest_walkable(raw_goal)
	if not is_walkable_cell(start_cell.x, start_cell.y):
		start_cell = find_nearest_walkable(start_cell)
	var id_path: Array[Vector2i] = astar.get_id_path(start_cell, goal_cell)
	var out := PackedVector2Array()
	for cell in id_path:
		out.append(Vector2(float(cell.x), float(cell.y)))
	return out


func find_nearest_walkable(origin: Vector2i, max_radius: int = 8) -> Vector2i:
	if is_walkable_cell(origin.x, origin.y):
		return origin
	for r in range(1, max_radius + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if abs(dx) != r and abs(dy) != r:
					continue
				var cx: int = origin.x + dx
				var cy: int = origin.y + dy
				if is_walkable_cell(cx, cy):
					return Vector2i(cx, cy)
	return origin


func _allocate_layers() -> void:
	var total: int = width * height
	terrain.resize(total)
	elevation.resize(total)
	ore_amount.resize(total)
	blocked_buildings.resize(total)
	shore_mask.resize(total)
	road_mask.resize(total)
	cliff_edge_mask.resize(total)
	variant_seed.resize(total)
	buildable_mask.resize(total)

	terrain.fill(TerrainType.GRASS)
	elevation.fill(0)
	ore_amount.fill(0)
	blocked_buildings.fill(0)
	shore_mask.fill(0)
	road_mask.fill(0)
	cliff_edge_mask.fill(0)
	buildable_mask.fill(1)
	dirty_chunks.clear()

	chunks_x = int(ceil(float(width) / float(CHUNK_SIZE)))
	chunks_y = int(ceil(float(height) / float(CHUNK_SIZE)))
	for y in range(height):
		for x in range(width):
			var h: int = abs((x * 73 + y * 137 + x * y * 13) % 251)
			variant_seed[y * width + x] = h


func _apply_feature(feat: Dictionary) -> void:
	var op: String = str(feat.get("op", ""))
	var t_name: String = str(feat.get("terrain", "grass"))
	var t_val: int = int(TERRAIN_NAME_MAP.get(t_name, TerrainType.GRASS))
	var elev_val: int = int(feat.get("elevation", -1))
	var only_on: Array = feat.get("only_on", [])

	if op == "rect":
		var rx: int = int(feat.get("x", 0))
		var ry: int = int(feat.get("y", 0))
		var rw: int = int(feat.get("w", 1))
		var rh: int = int(feat.get("h", 1))
		for y in range(ry, ry + rh):
			for x in range(rx, rx + rw):
				_paint_cell(x, y, t_val, elev_val, only_on)
	elif op == "diag_band":
		var dmin: int = int(feat.get("min", 0))
		var dmax: int = int(feat.get("max", 0))
		var axis: String = str(feat.get("axis", "x+y"))
		for y in range(height):
			for x in range(width):
				var v: int = (x - y) if axis == "x-y" else (x + y)
				if v >= dmin and v <= dmax:
					_paint_cell(x, y, t_val, elev_val, only_on)
	elif op == "ellipse":
		var cx: float = float(feat.get("cx", 0))
		var cy: float = float(feat.get("cy", 0))
		var rx_f: float = maxf(0.5, float(feat.get("rx", 2)))
		var ry_f: float = maxf(0.5, float(feat.get("ry", 2)))
		for y in range(height):
			for x in range(width):
				var nx: float = (float(x) - cx) / rx_f
				var ny: float = (float(y) - cy) / ry_f
				if nx * nx + ny * ny <= 1.0:
					_paint_cell(x, y, t_val, elev_val, only_on)
	elif op == "line":
		var pts: Array = feat.get("points", [])
		var keep_bridge: bool = bool(feat.get("keep_bridge", true))
		for i in range(pts.size() - 1):
			var a: Array = pts[i]
			var b: Array = pts[i + 1]
			_paint_manhattan_line(
				Vector2i(int(a[0]), int(a[1])),
				Vector2i(int(b[0]), int(b[1])),
				t_val,
				elev_val,
				keep_bridge
			)
	elif op == "ore_field":
		var ocx: int = int(feat.get("cx", 0))
		var ocy: int = int(feat.get("cy", 0))
		var rad: int = int(feat.get("radius", 3))
		var rich: int = int(feat.get("richness", 900))
		for oy in range(-rad, rad + 1):
			for ox in range(-rad, rad + 1):
				var dist: int = abs(ox) + abs(oy)
				if dist > rad + 1:
					continue
				var tx: int = ocx + ox
				var ty: int = ocy + oy
				if not in_bounds(tx, ty):
					continue
				var cur_t: int = get_terrain(tx, ty)
				if cur_t == TerrainType.GRASS or cur_t == TerrainType.DIRT:
					var falloff: float = clampf(1.0 - float(dist) / float(rad + 2), 0.25, 1.0)
					set_terrain(tx, ty, TerrainType.ORE)
					ore_amount[ty * width + tx] = int(round(float(rich) * falloff))
	elif op == "dirt_scatter":
		var rng := RandomNumberGenerator.new()
		rng.seed = int(feat.get("seed", 17))
		var count: int = int(feat.get("count", 24))
		var r: int = int(feat.get("radius", 1))
		for _i in range(count):
			var sx: int = rng.randi_range(1, width - 2)
			var sy: int = rng.randi_range(1, height - 2)
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if abs(dx) + abs(dy) <= r and get_terrain(sx + dx, sy + dy) == TerrainType.GRASS:
						terrain[(sy + dy) * width + (sx + dx)] = TerrainType.DIRT
	elif op == "cells":
		var items: Array = feat.get("items", [])
		for item in items:
			var arr: Array = item
			if arr.size() >= 3:
				var cx: int = int(arr[0])
				var cy: int = int(arr[1])
				var ct: int = int(TERRAIN_NAME_MAP.get(str(arr[2]), TerrainType.GRASS))
				var cz: int = int(arr[3]) if arr.size() >= 4 else -1
				_paint_cell(cx, cy, ct, cz, [])


func _paint_manhattan_line(
	a: Vector2i, b: Vector2i, t_val: int, elev_val: int, keep_bridge: bool
) -> void:
	var x: int = a.x
	var y: int = a.y
	while x != b.x:
		_paint_road_cell(x, y, t_val, elev_val, keep_bridge)
		x += 1 if b.x > x else -1
	while y != b.y:
		_paint_road_cell(x, y, t_val, elev_val, keep_bridge)
		y += 1 if b.y > y else -1
	_paint_road_cell(b.x, b.y, t_val, elev_val, keep_bridge)


func _paint_road_cell(x: int, y: int, t_val: int, elev_val: int, keep_bridge: bool) -> void:
	if not in_bounds(x, y):
		return
	var cur: int = get_terrain(x, y)
	if cur == TerrainType.WATER or cur == TerrainType.CLIFF:
		return
	if keep_bridge and cur == TerrainType.BRIDGE:
		return
	if cur == TerrainType.RAMP:
		return
	terrain[y * width + x] = t_val
	if elev_val >= 0:
		elevation[y * width + x] = elev_val


func _paint_cell(x: int, y: int, t_val: int, elev_val: int, only_on: Array) -> void:
	if not in_bounds(x, y):
		return
	if not only_on.is_empty():
		var cur_t: int = get_terrain(x, y)
		var matched: bool = false
		for name_filter in only_on:
			if int(TERRAIN_NAME_MAP.get(str(name_filter), -1)) == cur_t:
				matched = true
				break
		if not matched:
			return
	terrain[y * width + x] = t_val
	if elev_val >= 0:
		elevation[y * width + x] = elev_val


func _recompute_world_derived_layers() -> void:
	max_elevation = 0
	for y in range(height):
		for x in range(width):
			var idx: int = y * width + x
			var z: int = elevation[idx]
			if z > max_elevation:
				max_elevation = z
			var t: int = terrain[idx]

			var sm: int = 0
			if t == TerrainType.WATER:
				if _is_land_cell(x, y - 1):
					sm |= DIR_NE
				if _is_land_cell(x + 1, y):
					sm |= DIR_SE
				if _is_land_cell(x, y + 1):
					sm |= DIR_SW
				if _is_land_cell(x - 1, y):
					sm |= DIR_NW
			shore_mask[idx] = sm

			var rm: int = 0
			if t == TerrainType.ROAD or t == TerrainType.BRIDGE:
				if _is_road_like(x, y - 1):
					rm |= DIR_NE
				if _is_road_like(x + 1, y):
					rm |= DIR_SE
				if _is_road_like(x, y + 1):
					rm |= DIR_SW
				if _is_road_like(x - 1, y):
					rm |= DIR_NW
			road_mask[idx] = rm

			var cm: int = 0
			if z > 0:
				if get_elevation(x + 1, y) < z:
					cm |= DIR_SE
				if get_elevation(x, y + 1) < z:
					cm |= DIR_SW
			cliff_edge_mask[idx] = cm

			_update_cell_buildability(x, y)

	_rebuild_chunk_bounds()


func _update_cell_buildability(x: int, y: int) -> void:
	var idx: int = y * width + x
	var t: int = terrain[idx]
	var flat_ok: bool = (t == TerrainType.GRASS or t == TerrainType.DIRT)
	buildable_mask[idx] = 1 if (flat_ok and blocked_buildings[idx] == 0) else 0


func _is_land_cell(x: int, y: int) -> bool:
	if not in_bounds(x, y):
		return false
	var t: int = terrain[y * width + x]
	return t != TerrainType.WATER


func _is_road_like(x: int, y: int) -> bool:
	if not in_bounds(x, y):
		return false
	var t: int = terrain[y * width + x]
	return t == TerrainType.ROAD or t == TerrainType.BRIDGE or t == TerrainType.RAMP


func _rebuild_chunk_bounds() -> void:
	chunk_bounds.clear()
	var hw: float = TILE_WIDTH * 0.5
	var hh: float = TILE_HEIGHT * 0.5
	for cy in range(chunks_y):
		for cx in range(chunks_x):
			var x0: int = cx * CHUNK_SIZE
			var y0: int = cy * CHUNK_SIZE
			var x1: int = mini(width - 1, x0 + CHUNK_SIZE - 1)
			var y1: int = mini(height - 1, y0 + CHUNK_SIZE - 1)
			var min_x: float = 1e9
			var max_x: float = -1e9
			var min_y: float = 1e9
			var max_y: float = -1e9
			for ty in range(y0, y1 + 1):
				for tx in range(x0, x1 + 1):
					var p: Vector2 = grid_to_iso(Vector2(float(tx), float(ty)))
					min_x = minf(min_x, p.x - hw)
					max_x = maxf(max_x, p.x + hw)
					min_y = minf(min_y, p.y - hh - 96.0)
					max_y = maxf(max_y, p.y + hh + float(max_elevation) * ELEVATION_STEP_PX)
			chunk_bounds.append(Rect2(min_x, min_y, max_x - min_x, max_y - min_y))


func _mark_chunk_dirty_for_cell(cx: int, cy: int) -> void:
	var chx: int = int(floor(float(cx) / float(CHUNK_SIZE)))
	var chy: int = int(floor(float(cy) / float(CHUNK_SIZE)))
	var key := Vector2i(chx, chy)
	if not dirty_chunks.has(key):
		dirty_chunks[key] = true
		terrain_chunk_dirty.emit(chx, chy)


func _rebuild_astar() -> void:
	astar.region = Rect2i(0, 0, width, height)
	astar.cell_size = Vector2(TILE_WIDTH, TILE_HEIGHT)
	astar.offset = Vector2.ZERO
	astar.cell_shape = AStarGrid2D.CELL_SHAPE_ISOMETRIC_DOWN
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for y in range(height):
		for x in range(width):
			astar.set_point_solid(Vector2i(x, y), not is_walkable_cell(x, y))
