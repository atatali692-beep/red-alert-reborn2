class_name WorldManager
extends Node
## Manages the 2D isometric battlefield grid, terrain types, elevation tiers,
## ore resource cells, building footprints, coordinate transforms, and AStarGrid2D.

enum TerrainType {
	GRASS,
	ROAD,
	WATER,
	CLIFF,
	BRIDGE,
	ORE,
}

const TILE_WIDTH: float = 128.0
const TILE_HEIGHT: float = 64.0
const ELEVATION_STEP_PX: float = 20.0

var width: int = 32
var height: int = 32
var terrain: PackedInt32Array = PackedInt32Array()
var elevation: PackedInt32Array = PackedInt32Array()
var blocked_buildings: PackedByteArray = PackedByteArray()
var astar: AStarGrid2D = AStarGrid2D.new()


func build_stage1_map(p_width: int = 32, p_height: int = 32) -> void:
	width = p_width
	height = p_height
	var total: int = width * height
	terrain.resize(total)
	elevation.resize(total)
	blocked_buildings.resize(total)

	terrain.fill(TerrainType.GRASS)
	elevation.fill(0)
	blocked_buildings.fill(0)

	# Scenic diagonal river dividing player and enemy bases with two wide bridges
	for y in range(height):
		for x in range(width):
			var d: int = x + y
			if d >= 29 and d <= 31:
				set_terrain(x, y, TerrainType.WATER)
			if d >= 32 and d <= 34 and (x < 9 or x > 22):
				set_elevation(x, y, 1)

	# Two tactical land bridges connecting south-west (player) to north-east (enemy)
	for by in range(11, 21):
		for bx in range(11, 21):
			var d2: int = bx + by
			if d2 >= 29 and d2 <= 31:
				if (bx >= 12 and bx <= 14) or (bx >= 17 and bx <= 19):
					set_terrain(bx, by, TerrainType.BRIDGE)

	# Strategic road spine connecting bases through the central bridges
	for i in range(4, 26):
		var rx: int = i
		var ry: int = 29 - i
		if in_bounds(rx, ry) and get_terrain(rx, ry) != TerrainType.WATER:
			set_terrain(rx, ry, TerrainType.ROAD)

	# Elevated rocky plateaus on flanks (impassable cliff edges)
	for cy in range(2, 7):
		for cx in range(4, 9):
			set_terrain(cx, cy, TerrainType.CLIFF)
			set_elevation(cx, cy, 2)
	for cy in range(24, 29):
		for cx in range(22, 28):
			set_terrain(cx, cy, TerrainType.CLIFF)
			set_elevation(cx, cy, 2)

	# Mineral ore patches (visual & Stage 4 economy anchors)
	var ore_centers: Array[Vector2i] = [Vector2i(5, 15), Vector2i(25, 17), Vector2i(14, 25)]
	for oc in ore_centers:
		for oy in range(-2, 3):
			for ox in range(-2, 3):
				var tx: int = oc.x + ox
				var ty: int = oc.y + oy
				if in_bounds(tx, ty) and abs(ox) + abs(oy) <= 3:
					if get_terrain(tx, ty) == TerrainType.GRASS:
						set_terrain(tx, ty, TerrainType.ORE)

	_rebuild_astar()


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


func get_elevation(cx: int, cy: int) -> int:
	if not in_bounds(cx, cy):
		return 0
	return elevation[cy * width + cx]


func set_elevation(cx: int, cy: int, z: int) -> void:
	if in_bounds(cx, cy):
		elevation[cy * width + cx] = z


func get_elevation_at_world(world_pos: Vector2) -> float:
	var cx: int = clampi(int(round(world_pos.x)), 0, width - 1)
	var cy: int = clampi(int(round(world_pos.y)), 0, height - 1)
	return float(get_elevation(cx, cy))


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
			astar.set_point_solid(Vector2i(tx, ty), not is_walkable_cell(tx, ty))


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


func find_nearest_walkable(origin: Vector2i, max_radius: int = 6) -> Vector2i:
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
