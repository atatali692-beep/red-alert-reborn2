class_name SelectionManager
extends Node
## Handles single-tap selection, box marquee multi-selection, double-tap same-type
## selection, and contextual Move / Attack-Move / Attack / Guard / Stop orders.

signal selection_changed(selected_count: int)

var units: UnitManager
var buildings: BuildingManager
var world: WorldManager
var effects: EffectManager

var marquee_active: bool = false
var marquee_start_screen: Vector2 = Vector2.ZERO
var marquee_end_screen: Vector2 = Vector2.ZERO
var attack_move_armed: bool = false


func setup(
	p_units: UnitManager,
	p_buildings: BuildingManager,
	p_world: WorldManager,
	p_effects: EffectManager
) -> void:
	units = p_units
	buildings = p_buildings
	world = p_world
	effects = p_effects


func handle_tap(world_iso_pos: Vector2, is_double_tap: bool, camera: Camera2D) -> void:
	var selected_ids: Array[int] = units.get_selected_ids()
	var hit_unit: Dictionary = _pick_unit(world_iso_pos)
	var hit_building: Dictionary = _pick_building(world_iso_pos)

	# Contextual Attack-Move command if armed
	if attack_move_armed and not selected_ids.is_empty():
		attack_move_armed = false
		var grid_dest: Vector2 = world.iso_to_grid_accurate(world_iso_pos)
		units.issue_group_move(selected_ids, grid_dest, world, true)
		effects.spawn_command_ring(grid_dest, true)
		return

	var player_f: String = Services.player_faction(self)
	# Tap friendly unit -> select (or double-tap to select all visible same type)
	if not hit_unit.is_empty() and str(hit_unit["faction"]) == player_f:
		units.clear_selection()
		buildings.clear_selection()
		if is_double_tap:
			_select_visible_same_type(str(hit_unit["type_id"]), camera)
		else:
			units.set_unit_selected(int(hit_unit["id"]), true)
		selection_changed.emit(units.get_selected_ids().size())
		return

	# Tap enemy unit -> attack order if units selected
	if not hit_unit.is_empty() and str(hit_unit["faction"]) != player_f:
		if not selected_ids.is_empty():
			for uid in selected_ids:
				units.issue_attack_order(uid, "unit", int(hit_unit["id"]))
			effects.spawn_command_ring(hit_unit["pos"], true)
		return

	# Tap enemy building -> attack order if units selected
	if not hit_building.is_empty() and str(hit_building["faction"]) != player_f:
		if not selected_ids.is_empty():
			for uid in selected_ids:
				units.issue_attack_order(uid, "building", int(hit_building["id"]))
			effects.spawn_command_ring(hit_building["pos"], true)
		return

	# Tap friendly building -> select building
	if not hit_building.is_empty() and str(hit_building["faction"]) == player_f:
		units.clear_selection()
		buildings.clear_selection()
		hit_building["selected"] = true
		selection_changed.emit(0)
		return

	# Tap empty ground with units selected -> move order
	if not selected_ids.is_empty():
		var dest: Vector2 = world.iso_to_grid_accurate(world_iso_pos)
		dest = Vector2(
			clampf(dest.x, 0.5, float(world.width) - 1.5),
			clampf(dest.y, 0.5, float(world.height) - 1.5)
		)
		units.issue_group_move(selected_ids, dest, world, false)
		effects.spawn_command_ring(dest, false)
	else:
		units.clear_selection()
		buildings.clear_selection()
		selection_changed.emit(0)


func finish_marquee(viewport: Viewport, _camera: Camera2D) -> void:
	marquee_active = false
	var rect := Rect2(marquee_start_screen, marquee_end_screen - marquee_start_screen).abs()
	if rect.size.x < 10.0 and rect.size.y < 10.0:
		return
	units.clear_selection()
	buildings.clear_selection()
	var xform: Transform2D = viewport.get_canvas_transform()
	var player_f: String = Services.player_faction(self)
	for u in units.get_all_units():
		if not u["alive"] or str(u["faction"]) != player_f:
			continue
		var iso_pos: Vector2 = world.grid_to_iso(u["pos"])
		var screen_pos: Vector2 = xform * iso_pos
		if rect.has_point(screen_pos):
			u["selected"] = true
	selection_changed.emit(units.get_selected_ids().size())


func command_stop() -> void:
	attack_move_armed = false
	for uid in units.get_selected_ids():
		units.issue_stop_order(uid)


func command_guard() -> void:
	attack_move_armed = false
	for uid in units.get_selected_ids():
		units.issue_guard_order(uid)


func arm_attack_move() -> void:
	if units.get_selected_ids().is_empty():
		return
	attack_move_armed = not attack_move_armed


func _select_visible_same_type(type_id: String, camera: Camera2D) -> void:
	var vp: Viewport = camera.get_viewport()
	var vp_rect := Rect2(Vector2.ZERO, vp.get_visible_rect().size)
	var xform: Transform2D = vp.get_canvas_transform()
	var player_f: String = Services.player_faction(self)
	for u in units.get_all_units():
		if not u["alive"] or str(u["faction"]) != player_f:
			continue
		if str(u["type_id"]) != type_id:
			continue
		var screen_pos: Vector2 = xform * world.grid_to_iso(u["pos"])
		if vp_rect.has_point(screen_pos):
			u["selected"] = true


func _pick_unit(world_iso_pos: Vector2) -> Dictionary:
	var best_u: Dictionary = {}
	var best_d: float = 42.0
	for u in units.get_all_units():
		if not u["alive"]:
			continue
		var u_iso: Vector2 = world.grid_to_iso(u["pos"]) + Vector2(0.0, -14.0)
		var d: float = world_iso_pos.distance_to(u_iso)
		if d < best_d:
			best_d = d
			best_u = u
	return best_u


func _pick_building(world_iso_pos: Vector2) -> Dictionary:
	for b in buildings.get_all_buildings():
		if not b["alive"]:
			continue
		var b_iso: Vector2 = world.grid_to_iso(b["pos"]) + Vector2(0.0, -28.0)
		var fp: Vector2i = b["footprint"]
		var hit_r: float = float(maxi(fp.x, fp.y)) * 34.0
		if world_iso_pos.distance_to(b_iso) <= hit_r:
			return b
	return {}
