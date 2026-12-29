class_name UnitManager
extends Node
## Centralized data-oriented unit store handling spawning, AStarGrid2D path
## following, local spatial-hash separation, rotation, recoil, and destruction.

signal unit_destroyed(unit_id: int, pos: Vector2, faction: String, category: String)

var _next_id: int = 1
var _units: Array[Dictionary] = []
var _id_to_index: Dictionary = {}
var _neighbor_scratch: Array[int] = []
var _data_registry: Node = null
var _game_manager: Node = null


func set_dependencies(p_data_registry: Node, p_game_manager: Node) -> void:
	_data_registry = p_data_registry
	_game_manager = p_game_manager


func clear() -> void:
	_units.clear()
	_id_to_index.clear()
	_next_id = 1


func spawn_unit(type_id: String, cell: Vector2i, faction_override: String = "") -> int:
	var reg: Node = _data_registry if _data_registry != null else Services.data_registry(self)
	if reg == null:
		push_error("UnitManager missing DataRegistry dependency")
		return -1
	var def: Dictionary = reg.call("get_unit", type_id)
	if def.is_empty():
		push_error("UnitManager unknown unit type: %s" % type_id)
		return -1
	var uid: int = _next_id
	_next_id += 1
	var start_pos := Vector2(float(cell.x), float(cell.y))
	var faction_id: String = faction_override
	if faction_id.is_empty():
		faction_id = str(def.get("faction", "aegis_alliance"))
	var gm: Node = _game_manager if _game_manager != null else Services.game_manager(self)
	var player_f: String = str(gm.get("player_faction")) if gm != null else "aegis_alliance"
	var facing: float = -PI * 0.25 if faction_id == player_f else PI * 0.75
	var unit := {
		"id": uid,
		"type_id": type_id,
		"name": str(def.get("name", type_id)),
		"faction": faction_id,
		"category": str(def.get("category", "vehicle")),
		"visual_style": str(def.get("visual_style", "tank_aegis")),
		"pos": start_pos,
		"prev_pos": start_pos,
		"vel": Vector2.ZERO,
		"facing": facing,
		"turret_angle": facing,
		"has_turret": bool(def.get("has_turret", false)),
		"radius": float(def.get("radius", 0.4)),
		"speed": float(def.get("speed", 2.0)),
		"turn_rate": float(def.get("turn_rate", 5.0)),
		"turret_turn_rate": float(def.get("turret_turn_rate", 6.0)),
		"sight_range": float(def.get("sight_range", 6.0)),
		"armor": str(def.get("armor", "light_armor")),
		"weapon_id": str(def.get("weapon_id", "")),
		"hp": float(def.get("max_hp", 100.0)),
		"max_hp": float(def.get("max_hp", 100.0)),
		"cooldown": 0.0,
		"recoil": 0.0,
		"walk_phase": 0.0,
		"hit_flash": 0.0,
		"selected": false,
		"alive": true,
		"state": "idle", # idle | move | attack | attack_move | guard
		"path": PackedVector2Array(),
		"path_index": 0,
		"target_kind": "", # unit | building
		"target_id": -1,
		"move_goal": start_pos,
	}
	_id_to_index[uid] = _units.size()
	_units.append(unit)
	return uid


func get_all_units() -> Array[Dictionary]:
	return _units


func get_unit(uid: int) -> Dictionary:
	if not _id_to_index.has(uid):
		return {}
	return _units[int(_id_to_index[uid])]


func count_alive(faction_id: String = "") -> int:
	var c: int = 0
	for u in _units:
		if not u["alive"]:
			continue
		if faction_id.is_empty() or str(u["faction"]) == faction_id:
			c += 1
	return c


func get_selected_ids() -> Array[int]:
	var ids: Array[int] = []
	for u in _units:
		if u["alive"] and u["selected"]:
			ids.append(int(u["id"]))
	return ids


func clear_selection() -> void:
	for u in _units:
		u["selected"] = false


func set_unit_selected(uid: int, selected: bool) -> void:
	var u: Dictionary = get_unit(uid)
	if not u.is_empty() and u["alive"]:
		u["selected"] = selected


func issue_move_order(
	uid: int,
	world_dest: Vector2,
	world: WorldManager,
	is_attack_move: bool = false
) -> void:
	var u: Dictionary = get_unit(uid)
	if u.is_empty() or not u["alive"]:
		return
	var path: PackedVector2Array = world.find_path(u["pos"], world_dest)
	u["path"] = path
	u["path_index"] = 1 if path.size() > 1 else 0
	u["move_goal"] = world_dest
	u["target_kind"] = ""
	u["target_id"] = -1
	u["state"] = "attack_move" if is_attack_move else "move"


func issue_group_move(
	unit_ids: Array[int],
	center_dest: Vector2,
	world: WorldManager,
	is_attack_move: bool = false
) -> void:
	if unit_ids.is_empty():
		return
	var cols: int = maxi(1, int(ceil(sqrt(float(unit_ids.size())))))
	var spacing: float = 1.25
	for i in range(unit_ids.size()):
		var col: int = i % cols
		var row: int = int(floor(float(i) / float(cols)))
		var ox: float = (float(col) - float(cols - 1) * 0.5) * spacing
		var oy: float = (float(row) - float(cols - 1) * 0.5) * spacing
		var dest := Vector2(
			clampf(center_dest.x + ox, 0.5, float(world.width) - 1.5),
			clampf(center_dest.y + oy, 0.5, float(world.height) - 1.5)
		)
		issue_move_order(unit_ids[i], dest, world, is_attack_move)


func issue_attack_order(uid: int, target_kind: String, target_id: int) -> void:
	var u: Dictionary = get_unit(uid)
	if u.is_empty() or not u["alive"]:
		return
	u["state"] = "attack"
	u["target_kind"] = target_kind
	u["target_id"] = target_id


func issue_stop_order(uid: int) -> void:
	var u: Dictionary = get_unit(uid)
	if u.is_empty() or not u["alive"]:
		return
	u["state"] = "idle"
	u["path"] = PackedVector2Array()
	u["path_index"] = 0
	u["target_kind"] = ""
	u["target_id"] = -1


func issue_guard_order(uid: int) -> void:
	var u: Dictionary = get_unit(uid)
	if u.is_empty() or not u["alive"]:
		return
	u["state"] = "guard"
	u["path"] = PackedVector2Array()
	u["path_index"] = 0


func apply_damage(uid: int, amount: float) -> bool:
	var u: Dictionary = get_unit(uid)
	if u.is_empty() or not u["alive"]:
		return false
	u["hp"] = float(u["hp"]) - amount
	u["hit_flash"] = 0.14
	if float(u["hp"]) <= 0.0:
		u["hp"] = 0.0
		u["alive"] = false
		u["selected"] = false
		unit_destroyed.emit(uid, u["pos"], str(u["faction"]), str(u["category"]))
		return true
	return false


func step_movement(dt: float, world: WorldManager, spatial_hash: SpatialHash2D) -> void:
	for u in _units:
		if not u["alive"]:
			continue
		u["prev_pos"] = u["pos"]
		u["cooldown"] = maxf(0.0, float(u["cooldown"]) - dt)
		u["recoil"] = maxf(0.0, float(u["recoil"]) - dt * 4.5)
		u["hit_flash"] = maxf(0.0, float(u["hit_flash"]) - dt)

		var pos: Vector2 = u["pos"]
		var desired_vel := Vector2.ZERO
		var path: PackedVector2Array = u["path"]
		var path_idx: int = int(u["path_index"])

		if path.size() > 0 and path_idx < path.size():
			var wp: Vector2 = path[path_idx]
			var to_wp: Vector2 = wp - pos
			var dist: float = to_wp.length()
			if dist < 0.28:
				path_idx += 1
				u["path_index"] = path_idx
				if path_idx >= path.size():
					u["path"] = PackedVector2Array()
					if str(u["state"]) == "move" or str(u["state"]) == "attack_move":
						u["state"] = "guard"
			else:
				desired_vel = (to_wp / dist) * float(u["speed"])

		# Soft local separation using spatial hash grid
		var sep := Vector2.ZERO
		var radius_u: float = float(u["radius"])
		var uid: int = int(u["id"])
		spatial_hash.query_radius(pos, radius_u * 2.5, _neighbor_scratch)
		for other_id in _neighbor_scratch:
			if other_id == uid:
				continue
			var other: Dictionary = get_unit(other_id)
			if other.is_empty() or not other["alive"]:
				continue
			var diff: Vector2 = pos - Vector2(other["pos"])
			var d: float = diff.length()
			var min_d: float = radius_u + float(other["radius"]) + 0.08
			if d > 0.001 and d < min_d:
				sep += (diff / d) * ((min_d - d) / min_d) * 1.9

		var final_vel: Vector2 = desired_vel + sep
		var max_spd: float = float(u["speed"])
		if final_vel.length() > max_spd and max_spd > 0.0:
			final_vel = final_vel.normalized() * max_spd

		if final_vel.length_squared() > 0.0004:
			var next_pos: Vector2 = pos + final_vel * dt
			var nx: int = clampi(int(round(next_pos.x)), 0, world.width - 1)
			var ny: int = clampi(int(round(next_pos.y)), 0, world.height - 1)
			if world.is_walkable_cell(nx, ny):
				u["pos"] = next_pos
			else:
				u["pos"] = Vector2(
					clampf(pos.x, 0.5, float(world.width) - 1.5),
					clampf(pos.y, 0.5, float(world.height) - 1.5)
				)
			var target_angle: float = final_vel.angle()
			u["facing"] = _rotate_toward(float(u["facing"]), target_angle, float(u["turn_rate"]) * dt)
			if not bool(u["has_turret"]) or str(u["target_kind"]).is_empty():
				u["turret_angle"] = _rotate_toward(
					float(u["turret_angle"]),
					float(u["facing"]),
					float(u["turn_rate"]) * dt
				)
			u["walk_phase"] = float(u["walk_phase"]) + dt * final_vel.length() * 5.2
		u["vel"] = final_vel


func _rotate_toward(current: float, target: float, max_step: float) -> float:
	var diff: float = wrapf(target - current, -PI, PI)
	if absf(diff) <= max_step:
		return target
	return current + signf(diff) * max_step
