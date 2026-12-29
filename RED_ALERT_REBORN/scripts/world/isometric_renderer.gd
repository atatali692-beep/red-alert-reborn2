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
var resources: ResourceManager
var fog: FogManager

var show_grid_overlay: bool = false

var _time: float = 0.0
var _draw_items: Array[Dictionary] = []
var _meta: Dictionary = {}
var _tex_terrain: Texture2D
var _tex_ore: Texture2D
var _tex_buildings: Texture2D
var _tex_buildings_s6: Texture2D
var _tex_explosion: Texture2D
var _tex_vanguard: Texture2D
var _tex_ironclad: Texture2D
var _tex_harvester: Texture2D
var _tex_infantry: Texture2D
var _assets_ready: bool = false
var _last_visible_tiles: int = 0
var _last_visible_chunks: int = 0
var _last_total_chunks: int = 0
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


func set_resources(p_resources: ResourceManager) -> void:
	resources = p_resources


func set_fog(p_fog: FogManager) -> void:
	fog = p_fog
	queue_redraw()


func set_grid_overlay(enabled: bool) -> void:
	show_grid_overlay = enabled
	queue_redraw()


func toggle_grid_overlay() -> bool:
	show_grid_overlay = not show_grid_overlay
	queue_redraw()
	return show_grid_overlay


func get_render_stats() -> Dictionary:
	return {
		"assets_ready": _assets_ready,
		"visible_tiles": _last_visible_tiles,
		"visible_chunks": _last_visible_chunks,
		"total_chunks": _last_total_chunks,
		"drawn_entities": _last_drawn_entities,
		"grid_overlay": show_grid_overlay,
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
	_tex_buildings_s6 = load(ATLAS_DIR + "buildings_stage6_atlas.png") as Texture2D
	_tex_explosion = load(ATLAS_DIR + "explosion_atlas.png") as Texture2D
	_tex_vanguard = load(ATLAS_DIR + "vanguard_tank_atlas.png") as Texture2D
	_tex_ironclad = load(ATLAS_DIR + "ironclad_tank_atlas.png") as Texture2D
	_tex_harvester = load(ATLAS_DIR + "harvester_atlas.png") as Texture2D
	_tex_infantry = load(ATLAS_DIR + "infantry_atlas.png") as Texture2D

	_assets_ready = (
		_tex_terrain != null
		and _tex_ore != null
		and _tex_buildings != null
		and _tex_buildings_s6 != null
		and _tex_explosion != null
		and _tex_vanguard != null
		and _tex_ironclad != null
		and _tex_harvester != null
		and _tex_infantry != null
		and not _meta.is_empty()
	)
	if not _assets_ready:
		push_warning("IsometricRenderer: one or more sprite atlases failed to load.")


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
	_draw_tactical_orders()
	_draw_building_rally_lines()
	_draw_sorted_entities(cull_rect)
	_draw_projectiles()
	_draw_effects()
	_draw_fog_overlay(cull_rect)
	_draw_placement_ghost()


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
	var visible_tiles: int = 0
	var visible_chunks: int = 0
	var total_chunks: int = world.get_total_chunks()

	var r_grass_a: Rect2 = _rect_from_arr(tiles_meta.get("grass_a", [0, 0, 128, 64]))
	var r_grass_b: Rect2 = _rect_from_arr(tiles_meta.get("grass_b", [128, 0, 128, 64]))
	var r_grass_w: Rect2 = _rect_from_arr(tiles_meta.get("grass_wild", [256, 0, 128, 64]))
	var r_dirt_e: Rect2 = _rect_from_arr(tiles_meta.get("dirt_edge", [384, 0, 128, 64]))
	var r_dirt_a: Rect2 = _rect_from_arr(tiles_meta.get("dirt_patch_a", [256, 384, 128, 64]))
	var r_dirt_b: Rect2 = _rect_from_arr(tiles_meta.get("dirt_patch_b", [384, 384, 128, 64]))
	var r_road_ne: Rect2 = _rect_from_arr(tiles_meta.get("road_ne_sw", [0, 64, 128, 64]))
	var r_road_nw: Rect2 = _rect_from_arr(tiles_meta.get("road_nw_se", [128, 64, 128, 64]))
	var r_road_x: Rect2 = _rect_from_arr(tiles_meta.get("road_cross", [256, 64, 128, 64]))
	var r_rc_ne_se: Rect2 = _rect_from_arr(tiles_meta.get("road_curve_ne_se", [0, 320, 128, 64]))
	var r_rc_se_sw: Rect2 = _rect_from_arr(
		tiles_meta.get("road_curve_se_sw", [128, 320, 128, 64])
	)
	var r_rc_sw_nw: Rect2 = _rect_from_arr(
		tiles_meta.get("road_curve_sw_nw", [256, 320, 128, 64])
	)
	var r_rc_nw_ne: Rect2 = _rect_from_arr(
		tiles_meta.get("road_curve_nw_ne", [384, 320, 128, 64])
	)
	var r_ore_g: Rect2 = _rect_from_arr(tiles_meta.get("ore_ground", [384, 64, 128, 64]))
	var r_water_a: Rect2 = _rect_from_arr(tiles_meta.get("water_a", [0, 128, 128, 64]))
	var r_water_b: Rect2 = _rect_from_arr(tiles_meta.get("water_b", [128, 128, 128, 64]))
	var r_bridge_x: Rect2 = _rect_from_arr(tiles_meta.get("bridge_nw_se", [0, 384, 128, 64]))
	var r_bridge_y: Rect2 = _rect_from_arr(tiles_meta.get("bridge_ne_sw", [128, 384, 128, 64]))
	var r_cliff: Rect2 = _rect_from_arr(tiles_meta.get("cliff_rock", [384, 128, 128, 64]))
	var r_cliff_l: Rect2 = _rect_from_arr(tiles_meta.get("cliff_wall_l", [0, 192, 128, 64]))
	var r_cliff_r: Rect2 = _rect_from_arr(tiles_meta.get("cliff_wall_r", [128, 192, 128, 64]))
	var r_shore_ne: Rect2 = _rect_from_arr(tiles_meta.get("shore_ne", [0, 256, 128, 64]))
	var r_shore_se: Rect2 = _rect_from_arr(tiles_meta.get("shore_se", [128, 256, 128, 64]))
	var r_shore_sw: Rect2 = _rect_from_arr(tiles_meta.get("shore_sw", [256, 256, 128, 64]))
	var r_shore_nw: Rect2 = _rect_from_arr(tiles_meta.get("shore_nw", [384, 256, 128, 64]))
	var r_ramp_x: Rect2 = _rect_from_arr(tiles_meta.get("ramp_nw_se", [0, 448, 128, 64]))
	var r_ramp_y: Rect2 = _rect_from_arr(tiles_meta.get("ramp_ne_sw", [128, 448, 128, 64]))
	var r_grid_ok: Rect2 = _rect_from_arr(tiles_meta.get("build_grid_ok", [256, 448, 128, 64]))
	var r_grid_bad: Rect2 = _rect_from_arr(tiles_meta.get("build_grid_bad", [384, 448, 128, 64]))

	world.consume_dirty_chunks()
	var cs: int = WorldManager.CHUNK_SIZE

	for ch_y in range(world.chunks_y):
		for ch_x in range(world.chunks_x):
			var c_rect: Rect2 = world.get_chunk_bounds(ch_x, ch_y)
			if not cull_rect.intersects(c_rect):
				continue
			visible_chunks += 1
			var x0: int = ch_x * cs
			var y0: int = ch_y * cs
			var x1: int = mini(world.width, x0 + cs)
			var y1: int = mini(world.height, y0 + cs)

			for y in range(y0, y1):
				for x in range(x0, x1):
					var z: int = world.get_elevation(x, y)
					var center: Vector2 = world.grid_to_iso(
						Vector2(float(x), float(y)), float(z)
					)
					if not cull_rect.has_point(center):
						continue
					visible_tiles += 1
					var t: int = world.get_terrain(x, y)
					var vseed: int = world.get_variant_seed(x, y)

					# Exposed-only vertical cliff rock skirts (saves overdraw & keeps flat tops crisp)
					if z > 0:
						var cmask: int = world.get_cliff_edge_mask(x, y)
						var drop: float = float(z) * WorldManager.ELEVATION_STEP_PX
						if (cmask & WorldManager.DIR_SW) != 0:
							var left_dst := Rect2(center.x - hw, center.y, hw, hh + drop)
							draw_texture_rect_region(_tex_terrain, left_dst, r_cliff_l)
						if (cmask & WorldManager.DIR_SE) != 0:
							var right_dst := Rect2(center.x, center.y, hw, hh + drop)
							draw_texture_rect_region(_tex_terrain, right_dst, r_cliff_r)

					var src_r: Rect2 = r_grass_a
					if t == WorldManager.TerrainType.GRASS:
						var gv: int = vseed % 5
						if gv == 0:
							src_r = r_grass_w
						elif gv <= 2:
							src_r = r_grass_b
						else:
							src_r = r_grass_a
					elif t == WorldManager.TerrainType.DIRT:
						var dv: int = vseed % 3
						if dv == 0:
							src_r = r_dirt_e
						elif dv == 1:
							src_r = r_dirt_a
						else:
							src_r = r_dirt_b
					elif t == WorldManager.TerrainType.ROAD:
						src_r = _pick_road_rect(
							world.get_road_mask(x, y),
							r_road_ne,
							r_road_nw,
							r_road_x,
							r_rc_ne_se,
							r_rc_se_sw,
							r_rc_sw_nw,
							r_rc_nw_ne
						)
					elif t == WorldManager.TerrainType.WATER:
						var phase: bool = ((x + y) % 2 == 0) != water_flip
						src_r = r_water_a if phase else r_water_b
					elif t == WorldManager.TerrainType.BRIDGE:
						var bm: int = world.get_road_mask(x, y)
						var ns_axis: bool = (bm & (WorldManager.DIR_NE | WorldManager.DIR_SW)) != 0
						var ew_axis: bool = (bm & (WorldManager.DIR_NW | WorldManager.DIR_SE)) != 0
						src_r = r_bridge_y if (ns_axis and not ew_axis) else r_bridge_x
					elif t == WorldManager.TerrainType.CLIFF:
						src_r = r_cliff
					elif t == WorldManager.TerrainType.RAMP:
						var near_ns: bool = (
							world.get_elevation(x, y - 1) != z
							or world.get_elevation(x, y + 1) != z
						)
						src_r = r_ramp_y if near_ns else r_ramp_x
					else:
						src_r = r_ore_g

					var dst := Rect2(center.x - hw, center.y - hh, hw * 2.0, hh * 2.0)
					draw_texture_rect_region(_tex_terrain, dst, src_r)

					# Directional sandy bank & foam shorelines on water cells touching land
					if t == WorldManager.TerrainType.WATER:
						var smask: int = world.get_shore_mask(x, y)
						if (smask & WorldManager.DIR_NE) != 0:
							draw_texture_rect_region(_tex_terrain, dst, r_shore_ne)
						if (smask & WorldManager.DIR_SE) != 0:
							draw_texture_rect_region(_tex_terrain, dst, r_shore_se)
						if (smask & WorldManager.DIR_SW) != 0:
							draw_texture_rect_region(_tex_terrain, dst, r_shore_sw)
						if (smask & WorldManager.DIR_NW) != 0:
							draw_texture_rect_region(_tex_terrain, dst, r_shore_nw)
					elif t == WorldManager.TerrainType.ORE:
						var amt: int = world.get_ore_amount(x, y)
						var stage_idx: int = clampi(int(floor(float(amt) / 260.0)), 0, 3)
						var ore_src := Rect2(float(stage_idx * 128), 0.0, 128.0, 128.0)
						var ore_dst := Rect2(center.x - 48.0, center.y - 72.0, 96.0, 96.0)
						draw_texture_rect_region(_tex_ore, ore_dst, ore_src)

					if show_grid_overlay:
						var g_rect: Rect2 = r_grid_ok if world.is_cell_buildable(x, y) else r_grid_bad
						draw_texture_rect_region(_tex_terrain, dst, g_rect)

	_last_visible_tiles = visible_tiles
	_last_visible_chunks = visible_chunks
	_last_total_chunks = total_chunks


func _pick_road_rect(
	rmask: int,
	r_x: Rect2,
	r_y: Rect2,
	r_cross: Rect2,
	rc_ne_se: Rect2,
	rc_se_sw: Rect2,
	rc_sw_nw: Rect2,
	rc_nw_ne: Rect2
) -> Rect2:
	var has_ne: bool = (rmask & WorldManager.DIR_NE) != 0
	var has_se: bool = (rmask & WorldManager.DIR_SE) != 0
	var has_sw: bool = (rmask & WorldManager.DIR_SW) != 0
	var has_nw: bool = (rmask & WorldManager.DIR_NW) != 0
	var count: int = int(has_ne) + int(has_se) + int(has_sw) + int(has_nw)
	if count >= 3:
		return r_cross
	if has_ne and has_se:
		return rc_ne_se
	if has_se and has_sw:
		return rc_se_sw
	if has_sw and has_nw:
		return rc_sw_nw
	if has_nw and has_ne:
		return rc_nw_ne
	if has_ne or has_sw:
		return r_y
	if has_nw or has_se:
		return r_x
	return r_cross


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


func _draw_tactical_orders() -> void:
	if units == null:
		return
	var col_move := Color(0.28, 0.85, 0.96, 0.72)
	var col_amove := Color(0.98, 0.72, 0.22, 0.78)
	var col_attack := Color(0.96, 0.28, 0.26, 0.85)
	var col_queue := Color(0.55, 0.92, 1.0, 0.50)

	for u in units.get_all_units():
		if not u["alive"] or not u["selected"]:
			continue
		var origin_iso: Vector2 = world.grid_to_iso(u["pos"])
		var state: String = str(u["state"])
		var tail_iso: Vector2 = origin_iso

		if state == "attack":
			var tk: String = str(u["target_kind"])
			var tid: int = int(u["target_id"])
			var t_valid: bool = false
			var t_pos := Vector2.ZERO
			if tk == "unit":
				var tu: Dictionary = units.get_unit(tid)
				if not tu.is_empty() and tu["alive"]:
					t_pos = tu["pos"]
					t_valid = true
			elif tk == "building" and buildings != null:
				var tb: Dictionary = buildings.get_building(tid)
				if not tb.is_empty() and tb["alive"]:
					t_pos = tb["pos"]
					t_valid = true
			if t_valid:
				var tgt_iso: Vector2 = world.grid_to_iso(t_pos)
				draw_line(origin_iso, tgt_iso, col_attack, 1.8)
				draw_circle(tgt_iso, 3.5, col_attack)
				tail_iso = tgt_iso
		elif state == "move" or state == "attack_move":
			var goal_iso: Vector2 = world.grid_to_iso(u["move_goal"])
			var line_col: Color = col_amove if state == "attack_move" else col_move
			draw_line(origin_iso, goal_iso, line_col, 1.6)
			draw_circle(goal_iso, 3.0, line_col)
			tail_iso = goal_iso

		var queued: Array = u.get("queued_orders", [])
		for entry in queued:
			var q_iso: Vector2 = world.grid_to_iso(entry["dest"])
			var q_col: Color = col_amove if str(entry["kind"]) == "attack_move" else col_queue
			draw_line(tail_iso, q_iso, q_col, 1.3)
			draw_circle(q_iso, 2.5, q_col)
			tail_iso = q_iso


func _draw_sorted_entities(cull_rect: Rect2) -> void:
	_draw_items.clear()
	var player_f: String = Services.player_faction(self)
	var use_fog: bool = fog != null and fog.enabled
	if buildings != null:
		for b in buildings.get_all_buildings():
			if b["alive"]:
				var bp: Vector2 = b["pos"]
				var is_enemy: bool = str(b["faction"]) != player_f
				if use_fog and is_enemy and not fog.is_explored_world(bp):
					continue
				if cull_rect.has_point(world.grid_to_iso(bp)):
					_draw_items.append({"depth": bp.x + bp.y, "kind": "building", "data": b})
	if units != null:
		for u in units.get_all_units():
			if u["alive"]:
				var up: Vector2 = u["pos"]
				var is_enemy_u: bool = str(u["faction"]) != player_f
				if use_fog and is_enemy_u and not fog.is_visible_world(up):
					continue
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
	var s6_map: Dictionary = _meta.get("buildings_stage6", {}).get("buildings", {})
	var use_s6: bool = not b_map.has(style) and s6_map.has(style)
	var b_tex: Texture2D = _tex_buildings_s6 if use_s6 else _tex_buildings
	var b_entry: Dictionary = s6_map.get(style, {}) if use_s6 else b_map.get(
		style, b_map.get("hq_aegis", {})
	)
	var src_r: Rect2 = _rect_from_arr(b_entry.get("rect", [0, 0, 448, 416]))
	var anchor_arr: Array = b_entry.get("anchor", [0.5, 0.74])
	var ax: float = float(anchor_arr[0])
	var ay: float = float(anchor_arr[1])

	var scale: float = 0.86
	if fp.x >= 3:
		scale = 0.88
	elif use_s6:
		scale = 0.70 if fp.x >= 2 else 0.48
	var dw: float = src_r.size.x * scale
	var dh: float = src_r.size.y * scale
	var dst := Rect2(p.x - dw * ax, p.y - dh * ay, dw, dh)
	var tint: Color = Color(1.6, 1.6, 1.6, 1.0) if flash else Color.WHITE
	var role_tint: String = str(b.get("role_tint", ""))
	if not flash and not role_tint.is_empty():
		tint = Color(role_tint)
	draw_texture_rect_region(b_tex, dst, src_r, tint)

	var wid: String = str(b.get("weapon_id", ""))
	if bool(b["selected"]) and not wid.is_empty():
		var w_range: float = 7.4
		var reg: Node = Services.data_registry(self)
		if reg != null:
			var wdef: Dictionary = reg.call("get_weapon", wid)
			if not wdef.is_empty():
				w_range = float(wdef.get("range", 7.4))
		var rad_px: float = w_range * 64.0
		var is_enemy_b: bool = str(b["faction"]) != Services.player_faction(self)
		var ring_col := Color(0.98, 0.44, 0.24, 0.35) if is_enemy_b else Color(0.28, 0.85, 1.0, 0.35)
		draw_set_transform(p, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, rad_px, 0.0, TAU, 40, ring_col, 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if (
		not str(b.get("weapon_id", "")).is_empty()
		and int(b.get("power_delta", 0)) < 0
		and buildings != null
		and bool(buildings.get_power_balance(str(b["faction"]))["low_power"])
		and ThemeDB.fallback_font != null
	):
		draw_string(
			ThemeDB.fallback_font,
			p + Vector2(-28.0, -dh * 0.82),
			"LOW PWR",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			11,
			Color(1.0, 0.72, 0.18, 0.95)
		)

	_draw_health_bar(
		p + Vector2(0.0, -dh * 0.68),
		float(fp.x) * 42.0,
		float(b["hp"]) / float(b["max_hp"]),
		bool(b["selected"])
	)
	if bool(b.get("repairing", false)):
		var pulse: float = 0.55 + 0.45 * sin(_time * 8.0)
		var rp: Vector2 = p + Vector2(0.0, -dh * 0.78)
		var w_col := Color(0.98, 0.84, 0.22, pulse)
		draw_line(rp + Vector2(-6.0, 0.0), rp + Vector2(6.0, 0.0), w_col, 2.8)
		draw_line(rp + Vector2(0.0, -6.0), rp + Vector2(0.0, 6.0), w_col, 2.8)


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
		var v_rank: int = int(u.get("veterancy", 0))
		_draw_health_bar(p + Vector2(0.0, -52.0), 42.0, float(u["hp"]) / float(u["max_hp"]), selected)
		if str(u["type_id"]) == "aegis_harvester" and resources != null:
			var cargo_r: float = resources.get_harvester_ratio(int(u["id"]))
			if cargo_r > 0.01 or selected:
				_draw_cargo_bar(p + Vector2(0.0, -46.0), 42.0, cargo_r)
		if v_rank > 0:
			_draw_veterancy_badge(p + Vector2(26.0, -50.0), v_rank)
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
		var inf_rank: int = int(u.get("veterancy", 0))
		_draw_health_bar(p + Vector2(0.0, -54.0), 22.0, float(u["hp"]) / float(u["max_hp"]), selected)
		if inf_rank > 0:
			_draw_veterancy_badge(p + Vector2(16.0, -52.0), inf_rank)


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


func _draw_cargo_bar(pos: Vector2, width_px: float, ratio: float) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	var r_bg := Rect2(pos.x - width_px * 0.5, pos.y, width_px, 4.0)
	draw_rect(r_bg, Color(0.08, 0.07, 0.04, 0.85))
	var fill := Rect2(
		r_bg.position.x + 1.0, r_bg.position.y + 1.0, (width_px - 2.0) * clamped, 2.0
	)
	draw_rect(fill, Color(0.96, 0.78, 0.22))


func _draw_building_rally_lines() -> void:
	if buildings == null:
		return
	var sel_b: Dictionary = buildings.get_selected_building()
	if sel_b.is_empty() or str(sel_b["produces"]).is_empty():
		return
	var b_iso: Vector2 = world.grid_to_iso(sel_b["pos"])
	var r_iso: Vector2 = world.grid_to_iso(sel_b["rally_point"])
	var col := Color(0.32, 0.90, 0.98, 0.78)
	draw_line(b_iso, r_iso, col, 2.0)
	draw_circle(r_iso, 4.5, col)


func _draw_placement_ghost() -> void:
	if selection == null or not selection.placement_active or world == null:
		return
	var hw: float = WorldManager.TILE_WIDTH * 0.5
	var hh: float = WorldManager.TILE_HEIGHT * 0.5
	var tiles_meta: Dictionary = _meta.get("terrain", {}).get("tiles", {})
	var r_ok: Rect2 = _rect_from_arr(tiles_meta.get("build_grid_ok", [256, 448, 128, 64]))
	var r_bad: Rect2 = _rect_from_arr(tiles_meta.get("build_grid_bad", [384, 448, 128, 64]))
	var orig: Vector2i = selection.placement_cell
	var fp: Vector2i = selection.placement_footprint
	var all_ok: bool = selection.placement_valid

	# Highlight base build radius around friendly buildings
	var player_f: String = Services.player_faction(self)
	if buildings != null:
		for b in buildings.get_all_buildings():
			if not b["alive"] or str(b["faction"]) != player_f:
				continue
			var bp: Vector2 = world.grid_to_iso(b["pos"])
			var rad_px: float = float(b["build_radius"]) * 64.0
			draw_set_transform(bp, 0.0, Vector2(1.0, 0.5))
			draw_arc(Vector2.ZERO, rad_px, 0.0, TAU, 36, Color(0.35, 0.85, 1.0, 0.28), 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for dy in range(fp.y):
		for dx in range(fp.x):
			var tx: int = orig.x + dx
			var ty: int = orig.y + dy
			var z: float = float(world.get_elevation(tx, ty))
			var center: Vector2 = world.grid_to_iso(Vector2(float(tx), float(ty)), z)
			var dst := Rect2(center.x - hw, center.y - hh, hw * 2.0, hh * 2.0)
			var tile_ok: bool = all_ok and world.is_cell_buildable(tx, ty)
			draw_texture_rect_region(_tex_terrain, dst, r_ok if tile_ok else r_bad)


func _draw_veterancy_badge(pos: Vector2, rank: int) -> void:
	if rank >= 2:
		var gold := Color(1.0, 0.84, 0.18)
		var dark := Color(0.18, 0.11, 0.02, 0.9)
		draw_circle(pos, 5.2, dark)
		var pts := PackedVector2Array([
			pos + Vector2(0.0, -4.4),
			pos + Vector2(3.6, 0.0),
			pos + Vector2(0.0, 4.4),
			pos + Vector2(-3.6, 0.0),
		])
		draw_colored_polygon(pts, gold)
	else:
		var amber := Color(0.98, 0.72, 0.22)
		var dark_a := Color(0.14, 0.09, 0.02, 0.9)
		draw_line(pos + Vector2(-4.0, 2.0), pos + Vector2(0.0, -2.5), dark_a, 3.6)
		draw_line(pos + Vector2(0.0, -2.5), pos + Vector2(4.0, 2.0), dark_a, 3.6)
		draw_line(pos + Vector2(-3.6, 1.8), pos + Vector2(0.0, -2.2), amber, 2.0)
		draw_line(pos + Vector2(0.0, -2.2), pos + Vector2(3.6, 1.8), amber, 2.0)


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
		if ptype == "arc_lance":
			var glow_col := Color(col.r, col.g, col.b, 0.52)
			draw_line(iso_start, iso_p, glow_col, 6.0)
			draw_line(iso_start, iso_p, Color(0.88, 0.98, 1.0, 0.96), 2.4)
			var mid: Vector2 = (iso_start + iso_p) * 0.5
			var perp := Vector2(-dir.y, dir.x) * (sin(_time * 48.0) * 6.0)
			draw_line(iso_start, mid + perp, col, 1.8)
			draw_line(mid + perp, iso_p, col, 1.8)
			draw_circle(iso_p, 4.5, Color.WHITE)
		elif ptype == "rail_bolt":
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


func _draw_fog_overlay(cull_rect: Rect2) -> void:
	if fog == null or not fog.enabled or world == null:
		return
	var hw: float = WorldManager.TILE_WIDTH * 0.5 + 1.0
	var hh: float = WorldManager.TILE_HEIGHT * 0.5 + 1.0
	var col_unexp := Color(0.02, 0.03, 0.05, 0.90)
	var col_exp := Color(0.03, 0.05, 0.08, 0.42)
	for y in range(world.height):
		for x in range(world.width):
			var st: int = fog.get_state(x, y)
			if st == FogManager.VISIBLE:
				continue
			var z: float = float(world.get_elevation(x, y))
			var c: Vector2 = world.grid_to_iso(Vector2(float(x), float(y)), z)
			if not cull_rect.has_point(c):
				continue
			var pts := PackedVector2Array([
				Vector2(c.x, c.y - hh),
				Vector2(c.x + hw, c.y),
				Vector2(c.x, c.y + hh),
				Vector2(c.x - hw, c.y),
			])
			draw_colored_polygon(pts, col_unexp if st == FogManager.UNEXPLORED else col_exp)
