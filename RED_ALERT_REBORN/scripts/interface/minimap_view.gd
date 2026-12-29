class_name MinimapView
extends Control
## Interactive tactical minimap displaying terrain, river, base buildings, units,
## and active camera bounds. Tap anywhere to jump the camera.

var world: WorldManager
var units: UnitManager
var buildings: BuildingManager
var camera: CameraManager
var fog: FogManager
var radar_override: bool = false

var _static_time: float = 0.0


func set_fog(p_fog: FogManager) -> void:
	fog = p_fog


func is_radar_online(player_f: String) -> bool:
	if radar_override:
		return true
	if buildings == null:
		return true
	return buildings.has_active_radar(player_f)


func setup(
	p_world: WorldManager,
	p_units: UnitManager,
	p_buildings: BuildingManager,
	p_camera: CameraManager
) -> void:
	world = p_world
	units = p_units
	buildings = p_buildings
	camera = p_camera


func _process(delta: float) -> void:
	_static_time += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if world == null or camera == null:
		return
	var jump_pos := Vector2.ZERO
	var should_jump: bool = false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		jump_pos = event.position
		should_jump = true
	elif event is InputEventScreenTouch and event.pressed:
		jump_pos = event.position
		should_jump = true
	elif event is InputEventScreenDrag:
		jump_pos = event.position
		should_jump = true
	if should_jump:
		var rx: float = jump_pos.x / maxf(1.0, size.x) * float(world.width)
		var ry: float = jump_pos.y / maxf(1.0, size.y) * float(world.height)
		var gx: float = clampf(rx, 0.0, float(world.width - 1))
		var gy: float = clampf(ry, 0.0, float(world.height - 1))
		camera.focus_world_iso(world.grid_to_iso(Vector2(gx, gy)))
		accept_event()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.1, 0.12, 0.92))
	if world == null:
		return
	var player_f: String = Services.player_faction(self)
	if not is_radar_online(player_f):
		_draw_radar_offline(player_f)
		return
	var cw: float = size.x / float(world.width)
	var ch: float = size.y / float(world.height)
	for y in range(world.height):
		for x in range(world.width):
			var t: int = world.get_terrain(x, y)
			var z: int = world.get_elevation(x, y)
			var col := Color(0.24, 0.34, 0.20)
			if t == WorldManager.TerrainType.WATER:
				col = Color(0.12, 0.38, 0.58)
			elif t == WorldManager.TerrainType.CLIFF:
				col = Color(0.42, 0.38, 0.34)
			elif t == WorldManager.TerrainType.ROAD:
				col = Color(0.44, 0.44, 0.44)
			elif t == WorldManager.TerrainType.BRIDGE:
				col = Color(0.64, 0.62, 0.56)
			elif t == WorldManager.TerrainType.DIRT:
				col = Color(0.44, 0.36, 0.24)
			elif t == WorldManager.TerrainType.RAMP:
				col = Color(0.60, 0.52, 0.38)
			elif t == WorldManager.TerrainType.ORE:
				col = Color(0.88, 0.68, 0.18)
			if z > 0 and t != WorldManager.TerrainType.CLIFF:
				col = col.lightened(float(z) * 0.10)
			if fog != null and fog.enabled:
				var f_st: int = fog.get_state(x, y)
				if f_st == FogManager.UNEXPLORED:
					col = Color(0.03, 0.04, 0.06)
				elif f_st == FogManager.EXPLORED:
					col = col.darkened(0.48)
			draw_rect(Rect2(float(x) * cw, float(y) * ch, cw + 0.5, ch + 0.5), col)

	var player_f: String = Services.player_faction(self)
	var use_fog: bool = fog != null and fog.enabled
	if buildings != null:
		for b in buildings.get_all_buildings():
			if not b["alive"]:
				continue
			var p: Vector2 = b["pos"]
			var is_enemy_b: bool = str(b["faction"]) != player_f
			if use_fog and is_enemy_b and not fog.is_explored_world(p):
				continue
			var col_b := Color(0.95, 0.26, 0.24) if is_enemy_b else Color(0.32, 0.6, 1.0)
			draw_rect(Rect2(p.x * cw - 3.0, p.y * ch - 3.0, 6.5, 6.5), col_b)

	if units != null:
		for u in units.get_all_units():
			if not u["alive"]:
				continue
			var pu: Vector2 = u["pos"]
			var is_enemy_u: bool = str(u["faction"]) != player_f
			if use_fog and is_enemy_u and not fog.is_visible_world(pu):
				continue
			var col_u := Color(1.0, 0.4, 0.36) if is_enemy_u else Color(0.55, 0.85, 1.0)
			draw_circle(Vector2(pu.x * cw, pu.y * ch), 2.4, col_u)

	if camera != null:
		var vis: Rect2 = camera.get_visible_iso_rect()
		var c0: Vector2 = world.iso_to_grid(vis.position)
		var c1: Vector2 = world.iso_to_grid(Vector2(vis.end.x, vis.position.y))
		var c2: Vector2 = world.iso_to_grid(vis.end)
		var c3: Vector2 = world.iso_to_grid(Vector2(vis.position.x, vis.end.y))
		var pts := PackedVector2Array([
			Vector2(clampf(c0.x, 0.0, float(world.width)) * cw,
				clampf(c0.y, 0.0, float(world.height)) * ch),
			Vector2(clampf(c1.x, 0.0, float(world.width)) * cw,
				clampf(c1.y, 0.0, float(world.height)) * ch),
			Vector2(clampf(c2.x, 0.0, float(world.width)) * cw,
				clampf(c2.y, 0.0, float(world.height)) * ch),
			Vector2(clampf(c3.x, 0.0, float(world.width)) * cw,
				clampf(c3.y, 0.0, float(world.height)) * ch),
			Vector2(clampf(c0.x, 0.0, float(world.width)) * cw,
				clampf(c0.y, 0.0, float(world.height)) * ch),
		])
		draw_polyline(pts, Color(0.95, 0.98, 1.0, 0.88), 1.4)

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.42, 0.48, 0.56), false, 1.5)


func _draw_radar_offline(player_f: String) -> void:
	var cw: float = size.x / float(world.width)
	var ch: float = size.y / float(world.height)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.06, 0.08, 0.96))
	var step_y: float = 6.0
	var lines: int = int(floor(size.y / step_y))
	for i in range(lines):
		var sy: float = float(i) * step_y
		var n: float = absf(sin(_static_time * 9.0 + float(i) * 1.73))
		var alpha: float = 0.06 + n * 0.14
		draw_line(
			Vector2(0.0, sy),
			Vector2(size.x, sy),
			Color(0.28, 0.46, 0.52, alpha),
			2.0
		)
	var band_y: float = fposmod(_static_time * 52.0, maxf(1.0, size.y))
	draw_rect(Rect2(0.0, band_y, size.x, 8.0), Color(0.32, 0.62, 0.72, 0.14))
	if buildings != null:
		for b in buildings.get_all_buildings():
			if b["alive"] and str(b["faction"]) == player_f:
				var bp: Vector2 = b["pos"]
				draw_rect(
					Rect2(bp.x * cw - 2.0, bp.y * ch - 2.0, 4.0, 4.0),
					Color(0.24, 0.52, 0.85, 0.42)
				)
	var has_dome: bool = buildings != null and buildings.has_radar_building(player_f)
	var label: String = "LOW PWR" if has_dome else "NO RADAR"
	var l_col := Color(1.0, 0.72, 0.22, 0.92) if has_dome else Color(0.56, 0.78, 0.88, 0.88)
	if ThemeDB.fallback_font != null:
		draw_string(
			ThemeDB.fallback_font,
			Vector2(size.x * 0.5 - 38.0, size.y * 0.5 + 5.0),
			label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			l_col
		)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.32, 0.44, 0.54), false, 1.5)
