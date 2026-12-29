class_name IsometricRenderer
extends Node2D
## Classic 2:1 dimetric 2D sprite-atlas renderer for RED ALERT REBORN Stage 1.
## Renders baked RGBA PNG atlases (terrain tiles, cliffs, animated water, golden ore,
## buildings, 8-direction tanks & harvester, 8-direction animated infantry, and
## 16-frame fiery explosion animations) with viewport frustum culling.

const ATLAS_DIR: String = "res://assets/sprites/"
const META_PATH: String = "res://assets/sprites/atlases_meta.json"

var world: WorldManager
var units: UnitManager
var buildings: BuildingManager
var projectiles: ProjectileManager
var effects: EffectManager
var selection: SelectionManager

var _time: float = 0.0
var _draw_items: Array[Dictionary] = []
var _meta: Dictionary = {}
var _tex_terrain: Texture2D
var _tex_ore: Texture2D
var _tex_buildings: Texture2D
var _tex_explosion: Texture2D
var _tex_vanguard: Texture2D
var _tex_ironclad: Texture2D
var _tex_harvester: Texture2D
var _tex_infantry: Texture2D
var _assets_ready: bool = false
var _last_visible_tiles: int = 0
var _last_drawn_entities: int = 0


func _ready() -> void:
	_load_sprite_atlases()


func setup(
	p_world: WorldManager,
	p_units: UnitManager,
	p_buildings: BuildingManager,
	p_projectiles: ProjectileManager,
	p_effects: EffectManager,
	p_selection: SelectionManager
) -> void:
	world = p_world
	units = p_units
	buildings = p_buildings
	projectiles = p_projectiles
	effects = p_effects
	selection = p_selection
	if not _assets_ready:
		_load_sprite_atlases()


func are_assets_ready() -> bool:
	return _assets_ready


func get_render_stats() -> Dictionary:
	return {
		"assets_ready": _assets_ready,
		"visible_tiles": _last_visible_tiles,
		"drawn_entities": _last_drawn_entities,
	}


func _load_sprite_atlases() -> void:
	if FileAccess.file_exists(META_PATH):
		var file: FileAccess = FileAccess.open(META_PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				_meta = parsed

	_tex_terrain = load(ATLAS_DIR + "terrain_atlas.png") as Texture2D
	_tex_ore = load(ATLAS_DIR + "ore_atlas.png") as Texture2D
	_tex_buildings = load(ATLAS_DIR + "buildings_atlas.png") as Texture2D
	_tex_explosion = load(ATLAS_DIR + "explosion_atlas.png") as Texture2D
	_tex_vanguard = load(ATLAS_DIR + "vanguard_tank_atlas.png") as Texture2D
	_tex_ironclad = load(ATLAS_DIR + "ironclad_tank_atlas.png") as Texture2D
	_tex_harvester = load(ATLAS_DIR + "harvester_atlas.png") as Texture2D
	_tex_infantry = load(ATLAS_DIR + "infantry_atlas.png") as Texture2D

	_assets_ready = (
		_tex_terrain != null
		and _tex_ore != null
		and _tex_buildings != null
		and _tex_explosion != null
		and _tex_vanguard != null
		and _tex_ironclad != null
		and _tex_harvester != null
		and _tex_infantry != null
		and not _meta.is_empty()
	)
	if not _assets_ready:
		push_warning("IsometricRenderer: one or more Stage 1 sprite atlases failed to load.")


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if world == null or not _assets_ready:
		return

	var cull_rect: Rect2 = _get_world_cull_rect()
	_draw_terrain(cull_rect)
	_draw_craters(cull_rect)
	_draw_order_rings()
	_draw_sorted_entities(cull_rect)
	_draw_projectiles()
	_draw_effects()


func _get_world_cull_rect() -> Rect2:
	var vp: Viewport = get_viewport()
	if vp == null:
		return Rect2(-4096.0, -4096.0, 8192.0, 8192.0)
	var xform: Transform2D = vp.get_canvas_transform().affine_inverse()
	var vp_size: Vector2 = vp.get_visible_rect().size
	var tl: Vector2 = xform * Vector2.ZERO
	var br: Vector2 = xform * vp_size
	var pad: float = 220.0
	return Rect2(tl - Vector2(pad, pad), (br - tl) + Vector2(pad * 2.0, pad * 2.0))


func _draw_terrain(cull_rect: Rect2) -> void:
	var hw: float = WorldManager.TILE_WIDTH * 0.5
	var hh: float = WorldManager.TILE_HEIGHT * 0.5
	var tiles_meta: Dictionary = _meta.get("terrain", {}).get("tiles", {})
	var water_flip: bool = int(floor(_time * 1.4)) % 2 == 1
	var visible_count: int = 0

	var r_grass_a: Rect2 = _rect_from_arr(tiles_meta.get("grass_a", [0, 0, 128, 64]))
	var r_grass_b: Rect2 = _rect_from_arr(tiles_meta.get("grass_b", [128, 0, 128, 64]))
	var r_grass_w: Rect2 = _rect_from_arr(tiles_meta.get("grass_wild", [256, 0, 128, 64]))
	var r_road_ne: Rect2 = _rect_from_arr(tiles_meta.get("road_ne_sw", [0, 64, 128, 64]))
	var r_road_nw: Rect2 = _rect_from_arr(tiles_meta.get("road_nw_se", [128, 64, 128, 64]))
	var r_road_x: Rect2 = _rect_from_arr(tiles_meta.get("road_cross", [256, 64, 128, 64]))
	var r_ore_g: Rect2 = _rect_from_arr(tiles_meta.get("ore_ground", [384, 64, 128, 64]))
	var r_water_a: Rect2 = _rect_from_arr(tiles_meta.get("water_a", [0, 128, 128, 64]))
	var r_water_b: Rect2 = _rect_from_arr(tiles_meta.get("water_b", [128, 128, 128, 64]))
	var r_bridge: Rect2 = _rect_from_arr(tiles_meta.get("bridge_deck", [256, 128, 128, 64]))
	var r_cliff: Rect2 = _rect_from_arr(tiles_meta.get("cliff_rock", [384, 128, 128, 64]))
	var r_cliff_l: Rect2 = _rect_from_arr(tiles_meta.get("cliff_wall_l", [0, 192, 128, 64]))
	var r_cliff_r: Rect2 = _rect_from_arr(tiles_meta.get("cliff_wall_r", [128, 192, 128, 64]))

	for y in range(world.height):
		for x in range(world.width):
			var z: int = world.get_elevation(x, y)
			var center: Vector2 = world.grid_to_iso(Vector2(float(x), float(y)), float(z))
			if not cull_rect.has_point(center):
				continue
			visible_count += 1
			var t: int = world.get_terrain(x, y)

			if z > 0:
				var drop: float = float(z) * WorldManager.ELEVATION_STEP_PX
				var left_dst := Rect2(center.x - hw, center.y, hw, hh + drop)
				var right_dst := Rect2(center.x, center.y, hw, hh + drop)
				draw_texture_rect_region(_tex_terrain, left_dst, r_cliff_l)
				draw_texture_rect_region(_tex_terrain, right_dst, r_cliff_r)

			var src_r: Rect2 = r_grass_a
			if t == WorldManager.TerrainType.GRASS:
				var h: int = (x * 3 + y * 5) % 4
				if h == 0:
					src_r = r_grass_a
				elif h == 1:
					src_r = r_grass_w
				else:
					src_r = r_grass_b
			elif t == WorldManager.TerrainType.ROAD:
				var n_road: bool = world.get_terrain(x, y - 1) == WorldManager.TerrainType.ROAD
				var s_road: bool = world.get_terrain(x, y + 1) == WorldManager.TerrainType.ROAD
				var w_road: bool = world.get_terrain(x - 1, y) == WorldManager.TerrainType.ROAD
				var e_road: bool = world.get_terrain(x + 1, y) == WorldManager.TerrainType.ROAD
				if (n_road or s_road) and (w_road or e_road):
					src_r = r_road_x
				elif n_road or s_road:
					src_r = r_road_nw
				elif w_road or e_road:
					src_r = r_road_ne
				else:
					src_r = r_road_x
			elif t == WorldManager.TerrainType.WATER:
				var phase: bool = ((x + y) % 2 == 0) != water_flip
				src_r = r_water_a if phase else r_water_b
			elif t == WorldManager.TerrainType.BRIDGE:
				src_r = r_bridge
			elif t == WorldManager.TerrainType.CLIFF:
				src_r = r_cliff
			else:
				src_r = r_ore_g

			var dst := Rect2(center.x - hw, center.y - hh, hw * 2.0, hh * 2.0)
			draw_texture_rect_region(_tex_terrain, dst, src_r)

			if t == WorldManager.TerrainType.ORE:
				var stage_idx: int = (x * 3 + y * 5) % 4
				var ore_src := Rect2(float(stage_idx * 128), 0.0, 128.0, 128.0)
				var ore_dst := Rect2(center.x - 48.0, center.y - 72.0, 96.0, 96.0)
				draw_texture_rect_region(_tex_ore, ore_dst, ore_src)

	_last_visible_tiles = visible_count


func _draw_craters(cull_rect: Rect2) -> void:
	if effects == null:
		return
	var r_crater := Rect2(256.0, 192.0, 128.0, 64.0)
	for c in effects.get_craters():
		var p: Vector2 = world.grid_to_iso(c["pos"])
		if not cull_rect.has_point(p):
			continue
		var s: float = float(c["scale"])
		var cw: float = 92.0 * s
		var ch: float = 46.0 * s
		draw_texture_rect_region(
			_tex_terrain, Rect2(p.x - cw * 0.5, p.y - ch * 0.5, cw, ch), r_crater
		)


func _draw_order_rings() -> void:
	if effects == null:
		return
	for e in effects.get_effects():
		if not bool(e["active"]) or str(e["kind"]) != "order_ring":
			continue
		var t: float = clampf(float(e["age"]) / float(e["lifetime"]), 0.0, 1.0)
		var p: Vector2 = world.grid_to_iso(e["pos"])
		var col: Color = e["color"]
		col.a = 1.0 - t
		var r: float = lerpf(10.0, 42.0, t)
		draw_set_transform(p, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, col, 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sorted_entities(cull_rect: Rect2) -> void:
	_draw_items.clear()
	if buildings != null:
		for b in buildings.get_all_buildings():
			if b["alive"]:
				var bp: Vector2 = b["pos"]
				if cull_rect.has_point(world.grid_to_iso(bp)):
					_draw_items.append({"depth": bp.x + bp.y, "kind": "building", "data": b})
	if units != null:
		for u in units.get_all_units():
			if u["alive"]:
				var up: Vector2 = u["pos"]
				if cull_rect.has_point(world.grid_to_iso(up)):
					_draw_items.append({"depth": up.x + up.y, "kind": "unit", "data": u})
	_draw_items.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["depth"]) < float(b["depth"])
	)
	_last_drawn_entities = _draw_items.size()

	for item in _draw_items:
		if str(item["kind"]) == "building":
			_draw_building(item["data"])
		else:
			_draw_unit(item["data"])


func _draw_building(b: Dictionary) -> void:
	var p: Vector2 = world.grid_to_iso(b["pos"])
	var fp: Vector2i = b["footprint"]
	var style: String = str(b["visual_style"])
	var flash: bool = float(b["hit_flash"]) > 0.0

	if bool(b["selected"]):
		var ring_w: float = float(fp.x) * 116.0
		var ring_h: float = float(fp.y) * 58.0
		draw_texture_rect_region(
			_tex_terrain,
			Rect2(p.x - ring_w * 0.5, p.y - ring_h * 0.5, ring_w, ring_h),
			Rect2(384.0, 192.0, 128.0, 64.0)
		)

	var b_map: Dictionary = _meta.get("buildings", {}).get("buildings", {})
	var b_entry: Dictionary = b_map.get(style, b_map.get("hq_aegis", {}))
	var src_r: Rect2 = _rect_from_arr(b_entry.get("rect", [0, 0, 448, 416]))
	var anchor_arr: Array = b_entry.get("anchor", [0.5, 0.74])
	var ax: float = float(anchor_arr[0])
	var ay: float = float(anchor_arr[1])

	var scale: float = 0.88 if fp.x >= 3 else 0.86
	var dw: float = src_r.size.x * scale
	var dh: float = src_r.size.y * scale
	var dst := Rect2(p.x - dw * ax, p.y - dh * ay, dw, dh)
	var tint: Color = Color(1.6, 1.6, 1.6, 1.0) if flash else Color.WHITE
	draw_texture_rect_region(_tex_buildings, dst, src_r, tint)

	_draw_health_bar(
		p + Vector2(0.0, -dh * 0.68),
		float(fp.x) * 42.0,
		float(b["hp"]) / float(b["max_hp"]),
		bool(b["selected"])
	)


func _draw_unit(u: Dictionary) -> void:
	var p: Vector2 = world.grid_to_iso(u["pos"])
	var selected: bool = bool(u["selected"])
	var flash: bool = float(u["hit_flash"]) > 0.0
	var tint: Color = Color(1.55, 1.55, 1.55, 1.0) if flash else Color.WHITE
	var style: String = str(u["visual_style"])

	if selected:
		var rw: float = 96.0 if str(u["category"]) == "vehicle" else 42.0
		var rh: float = rw * 0.5
		draw_texture_rect_region(
			_tex_terrain,
			Rect2(p.x - rw * 0.5, p.y - rh * 0.5, rw, rh),
			Rect2(384.0, 192.0, 128.0, 64.0)
		)

	if str(u["category"]) == "vehicle":
		var tex: Texture2D = _tex_vanguard
		var draw_sz: float = 136.0
		if style == "tank_pact":
			tex = _tex_ironclad
			draw_sz = 148.0
		elif style == "harvester_aegis":
			tex = _tex_harvester
			draw_sz = 152.0

		var dir_idx: int = _angle_to_dir8(float(u["turret_angle"]))
		var recoil_shift: float = float(u["recoil"]) * 4.5
		var t_ang: float = float(u["turret_angle"])
		var r_off := Vector2(cos(t_ang) - sin(t_ang), (cos(t_ang) + sin(t_ang)) * 0.5)
		var shift_vec: Vector2 = -r_off.normalized() * recoil_shift

		var col: int = dir_idx % 4
		var row: int = int(floor(float(dir_idx) / 4.0))
		var src_r := Rect2(float(col * 256), float(row * 256), 256.0, 256.0)
		var dst := Rect2(
			p.x - draw_sz * 0.5 + shift_vec.x,
			p.y - draw_sz * 0.56 + shift_vec.y,
			draw_sz,
			draw_sz
		)
		draw_texture_rect_region(tex, dst, src_r, tint)
		_draw_health_bar(p + Vector2(0.0, -52.0), 42.0, float(u["hp"]) / float(u["max_hp"]), selected)
	else:
		var dir_i: int = _angle_to_dir8(float(u["turret_angle"]))
		var is_aegis: bool = style == "infantry_aegis"
		var is_firing: bool = float(u["recoil"]) > 0.35
		var row_i: int = (0 if is_aegis else 2) + (1 if is_firing else 0)
		var walk_bob: float = absf(sin(float(u["walk_phase"]))) * 3.0
		var src_i := Rect2(float(dir_i * 128), float(row_i * 128), 128.0, 128.0)
		var sz_i: float = 56.0
		var dst_i := Rect2(p.x - sz_i * 0.5, p.y - sz_i * 0.90 - walk_bob, sz_i, sz_i)
		draw_texture_rect_region(_tex_infantry, dst_i, src_i, tint)
		_draw_health_bar(p + Vector2(0.0, -54.0), 22.0, float(u["hp"]) / float(u["max_hp"]), selected)


func _angle_to_dir8(world_angle: float) -> int:
	# Exact match to DIR8_ORDER = (SE, S, SW, W, NW, N, NE, E) stepping 45 deg from +X
	var wrapped: float = fposmod(world_angle, TAU)
	return int(round(wrapped / (TAU / 8.0))) % 8


func _rect_from_arr(arr: Array) -> Rect2:
	return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))


func _draw_health_bar(pos: Vector2, width_px: float, ratio: float, always_show: bool) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	if not always_show and clamped >= 0.999:
		return
	var r_bg := Rect2(pos.x - width_px * 0.5, pos.y, width_px, 4.5)
	draw_rect(r_bg, Color(0.08, 0.08, 0.09, 0.85))
	var bar_col := Color(0.92, 0.24, 0.22)
	if clamped > 0.55:
		bar_col = Color(0.22, 0.82, 0.45)
	elif clamped > 0.28:
		bar_col = Color(0.96, 0.72, 0.16)
	var fill_rect := Rect2(
		r_bg.position.x + 1.0,
		r_bg.position.y + 1.0,
		(width_px - 2.0) * clamped,
		2.5
	)
	draw_rect(fill_rect, bar_col)


func _draw_projectiles() -> void:
	if projectiles == null:
		return
	for p in projectiles.get_pool():
		if not bool(p["active"]):
			continue
		var iso_p: Vector2 = world.grid_to_iso(p["pos"]) + Vector2(0.0, -18.0)
		var iso_start: Vector2 = world.grid_to_iso(p["start_pos"]) + Vector2(0.0, -18.0)
		var dir: Vector2 = (iso_p - iso_start).normalized()
		var col: Color = p["color"]
		var ptype: String = str(p["projectile_type"])
		if ptype == "rail_bolt":
			draw_line(iso_p - dir * 20.0, iso_p + dir * 4.0, col, 3.2)
			draw_circle(iso_p, 3.0, Color.WHITE)
		elif ptype == "tracer":
			draw_line(iso_p - dir * 11.0, iso_p, col, 2.2)
		else:
			draw_circle(iso_p, 4.2, Color(0.18, 0.14, 0.12))
			draw_circle(iso_p - dir * 4.0, 3.2, col)


func _draw_effects() -> void:
	if effects == null:
		return
	for e in effects.get_effects():
		if not bool(e["active"]):
			continue
		var kind: String = str(e["kind"])
		if kind == "order_ring":
			continue
		var t: float = clampf(float(e["age"]) / float(e["lifetime"]), 0.0, 1.0)
		var s: float = float(e["scale"])
		var p: Vector2 = world.grid_to_iso(e["pos"]) + Vector2(0.0, -14.0)
		var col: Color = e["color"]
		if kind == "muzzle":
			col.a = 1.0 - t
			draw_circle(p, lerpf(11.0, 2.0, t) * s, col)
		elif kind == "spark":
			col.a = 1.0 - t
			draw_circle(p, lerpf(8.0, 1.0, t) * s, col)
		elif kind == "explosion":
			var frame_idx: int = clampi(int(floor(t * 15.0)), 0, 15)
			var fcol: int = frame_idx % 4
			var frow: int = int(floor(float(frame_idx) / 4.0))
			var sz: float = 138.0 * s
			var src_e := Rect2(float(fcol * 128), float(frow * 128), 128.0, 128.0)
			var dst_e := Rect2(p.x - sz * 0.5, p.y - sz * 0.60, sz, sz)
			draw_texture_rect_region(_tex_explosion, dst_e, src_e)
		elif kind == "shockwave":
			col.a = maxf(0.0, 1.0 - t)
			draw_set_transform(p + Vector2(0.0, 14.0), 0.0, Vector2(1.0, 0.5))
			draw_arc(Vector2.ZERO, lerpf(10.0, 56.0, t) * s, 0.0, TAU, 28, col, 2.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif kind == "smoke":
			var sframe: int = clampi(9 + int(floor(t * 6.0)), 9, 15)
			var scol: int = sframe % 4
			var srow: int = int(floor(float(sframe) / 4.0))
			var ssz: float = 112.0 * s
			var rise: float = t * 40.0 * s
			var src_s := Rect2(float(scol * 128), float(srow * 128), 128.0, 128.0)
			var dst_s := Rect2(p.x - ssz * 0.5, p.y - ssz * 0.65 - rise, ssz, ssz)
			var st := Color(1.0, 1.0, 1.0, (1.0 - t) * 0.78)
			draw_texture_rect_region(_tex_explosion, dst_s, src_s, st)
