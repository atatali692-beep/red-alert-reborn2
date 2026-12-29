class_name SelectionManager
extends Node
## Handles single-tap selection, box marquee multi-selection, double-tap same-type
## selection, and contextual Move / Attack-Move / Attack / Guard / Stop orders.

signal selection_changed(selected_count: int)

var units: UnitManager
var buildings: BuildingManager
var world: WorldManager
var effects: EffectManager
var resources: ResourceManager
var production: ProductionManager

var marquee_active: bool = false
var marquee_start_screen: Vector2 = Vector2.ZERO
var marquee_end_screen: Vector2 = Vector2.ZERO
var attack_move_armed: bool = false
var queue_mode: bool = false
var group_assign_mode: bool = false
var placement_active: bool = false
var placement_tab: String = "building"
var placement_type_id: String = ""
var placement_cell: Vector2i = Vector2i(10, 20)
var placement_footprint: Vector2i = Vector2i(2, 2)
var placement_valid: bool = false

var _control_groups: Dictionary = {
	1: [],
	2: [],
	3: [],
}


func set_economy(p_resources: ResourceManager, p_production: ProductionManager) -> void:
	resources = p_resources
	production = p_production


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
	var player_f: String = Services.player_faction(self)
	if placement_active and production != null:
		update_placement_hover(world_iso_pos)
		var bid: int = production.place_ready_building(
			player_f, placement_cell, world, buildings, units, placement_tab
		)
		if bid > 0:
			placement_active = false
			placement_tab = "building"
			placement_type_id = ""
			var placed_b: Dictionary = buildings.get_building(bid)
			if not placed_b.is_empty():
				effects.spawn_command_ring(placed_b["pos"], false)
		else:
			effects.spawn_command_ring(
				Vector2(float(placement_cell.x), float(placement_cell.y)), true
			)
		return

	var selected_ids: Array[int] = units.get_selected_ids()
	var hit_unit: Dictionary = _pick_unit(world_iso_pos)
	var hit_building: Dictionary = _pick_building(world_iso_pos)

	var q_order: bool = queue_mode or Input.is_key_pressed(KEY_SHIFT)

	# Contextual Attack-Move command if armed
	if attack_move_armed and not selected_ids.is_empty():
		attack_move_armed = false
		var grid_dest: Vector2 = world.iso_to_grid_accurate(world_iso_pos)
		units.issue_group_move(selected_ids, grid_dest, world, true, q_order)
		effects.spawn_command_ring(grid_dest, true)
		return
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
		units.issue_group_move(selected_ids, dest, world, false, q_order)
		effects.spawn_command_ring(dest, false)
	else:
		var sel_b: Dictionary = buildings.get_selected_building()
		if not sel_b.is_empty() and not str(sel_b["produces"]).is_empty():
			var r_dest: Vector2 = world.iso_to_grid_accurate(world_iso_pos)
			buildings.set_rally_point(int(sel_b["id"]), r_dest, world)
			effects.spawn_command_ring(r_dest, false)
			return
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


func command_scatter() -> void:
	attack_move_armed = false
	var ids: Array[int] = units.get_selected_ids()
	if ids.is_empty():
		return
	units.issue_scatter_order(ids, world)
	var center := Vector2.ZERO
	var count: int = 0
	for uid in ids:
		var u: Dictionary = units.get_unit(uid)
		if not u.is_empty() and u["alive"]:
			center += Vector2(u["pos"])
			count += 1
	if count > 0:
		effects.spawn_command_ring(center / float(count), false)


func arm_attack_move() -> void:
	if units.get_selected_ids().is_empty():
		return
	attack_move_armed = not attack_move_armed


func toggle_queue_mode() -> bool:
	queue_mode = not queue_mode
	return queue_mode


func toggle_group_assign_mode() -> bool:
	group_assign_mode = not group_assign_mode
	return group_assign_mode


func arm_building_placement(type_id: String, tab: String = "building") -> bool:
	var reg: Node = Services.data_registry(self)
	if reg == null or type_id.is_empty():
		return false
	var def: Dictionary = reg.call("get_building", type_id)
	if def.is_empty():
		return false
	var fp_arr: Array = def.get("footprint", [2, 2])
	placement_active = true
	placement_tab = tab
	placement_type_id = type_id
	placement_footprint = Vector2i(int(fp_arr[0]), int(fp_arr[1]))
	attack_move_armed = false
	placement_valid = buildings.can_place_structure(
		placement_cell, placement_footprint, Services.player_faction(self), world
	)
	return true


func cancel_placement() -> void:
	placement_active = false
	placement_tab = "building"
	placement_type_id = ""
	placement_valid = false


func update_placement_hover(world_iso_pos: Vector2) -> void:
	if not placement_active or world == null:
		return
	var g: Vector2 = world.iso_to_grid_accurate(world_iso_pos)
	var ox: int = clampi(int(round(g.x)) - int(placement_footprint.x * 0.5), 0, world.width - 1)
	var oy: int = clampi(int(round(g.y)) - int(placement_footprint.y * 0.5), 0, world.height - 1)
	placement_cell = Vector2i(ox, oy)
	placement_valid = buildings.can_place_structure(
		placement_cell, placement_footprint, Services.player_faction(self), world
	)


func command_repair_building() -> bool:
	var sel_b: Dictionary = buildings.get_selected_building()
	if sel_b.is_empty():
		return false
	return buildings.toggle_repair(int(sel_b["id"]))


func command_sell_building() -> int:
	var sel_b: Dictionary = buildings.get_selected_building()
	if sel_b.is_empty():
		return 0
	return buildings.sell_building(int(sel_b["id"]), resources)


func assign_control_group(slot: int) -> int:
	if slot < 1 or slot > 3:
		return 0
	var ids: Array[int] = units.get_selected_ids()
	_control_groups[slot] = ids.duplicate()
	group_assign_mode = false
	return ids.size()


func recall_control_group(slot: int, camera: Camera2D = null) -> int:
	if slot < 1 or slot > 3:
		return 0
	var pruned: Array[int] = _prune_control_group(slot)
	if pruned.is_empty():
		return 0
	units.clear_selection()
	buildings.clear_selection()
	var center := Vector2.ZERO
	for uid in pruned:
		units.set_unit_selected(uid, true)
		var u: Dictionary = units.get_unit(uid)
		center += Vector2(u["pos"])
	selection_changed.emit(pruned.size())
	if camera != null and camera is CameraManager:
		(camera as CameraManager).focus_world_iso(world.grid_to_iso(center / float(pruned.size())))
	return pruned.size()


func get_control_group_count(slot: int) -> int:
	if slot < 1 or slot > 3:
		return 0
	return _prune_control_group(slot).size()


func handle_control_group_button(slot: int, camera: Camera2D = null) -> void:
	if group_assign_mode:
		assign_control_group(slot)
	else:
		recall_control_group(slot, camera)


func filter_selected_by_category(category: String) -> int:
	var kept: int = 0
	for uid in units.get_selected_ids():
		var u: Dictionary = units.get_unit(uid)
		if u.is_empty() or not u["alive"]:
			continue
		if str(u["category"]) == category:
			kept += 1
		else:
			u["selected"] = false
	selection_changed.emit(kept)
	return kept


func _prune_control_group(slot: int) -> Array[int]:
	var alive_ids: Array[int] = []
	var stored: Array = _control_groups.get(slot, [])
	for raw_id in stored:
		var uid: int = int(raw_id)
		var u: Dictionary = units.get_unit(uid)
		if not u.is_empty() and u["alive"]:
			alive_ids.append(uid)
	_control_groups[slot] = alive_ids
	return alive_ids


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
