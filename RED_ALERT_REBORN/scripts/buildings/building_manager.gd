class_name BuildingManager
extends Node
## Manages player and enemy base structures, footprints, build radii,
## power ledger, repair ticks, selling refunds, rally points, and destruction.

signal building_destroyed(building_id: int, center_pos: Vector2, faction: String)
signal building_sold(building_id: int, refund: int, faction: String)

const SELL_REFUND_RATIO: float = 0.50
const REPAIR_HP_PER_SEC: float = 48.0
const REPAIR_CREDIT_RATIO: float = 0.35

var _next_id: int = 1
var _buildings: Array[Dictionary] = []
var _id_to_index: Dictionary = {}
var _data_registry: Node = null


func set_dependencies(p_data_registry: Node) -> void:
	_data_registry = p_data_registry


func clear() -> void:
	_buildings.clear()
	_id_to_index.clear()
	_next_id = 1


func spawn_building(
	type_id: String,
	origin_cell: Vector2i,
	world: WorldManager,
	faction_override: String = ""
) -> int:
	var reg: Node = _data_registry if _data_registry != null else Services.data_registry(self)
	if reg == null:
		push_error("BuildingManager missing DataRegistry dependency")
		return -1
	var def: Dictionary = reg.call("get_building", type_id)
	if def.is_empty():
		push_error("BuildingManager unknown building type: %s" % type_id)
		return -1
	var bid: int = _next_id
	_next_id += 1
	var fp_arr: Array = def.get("footprint", [2, 2])
	var fp := Vector2i(int(fp_arr[0]), int(fp_arr[1]))
	var center := Vector2(
		float(origin_cell.x) + float(fp.x - 1) * 0.5,
		float(origin_cell.y) + float(fp.y - 1) * 0.5
	)
	var faction_id: String = faction_override
	if faction_id.is_empty():
		faction_id = str(def.get("faction", "aegis_alliance"))

	world.set_building_footprint(origin_cell, fp, true)
	var default_rally: Vector2 = center + Vector2(float(fp.x) * 0.5 + 1.5, float(fp.y) * 0.5 + 1.2)

	var b := {
		"id": bid,
		"type_id": type_id,
		"name": str(def.get("name", type_id)),
		"short_name": str(def.get("short_name", type_id)),
		"faction": faction_id,
		"visual_style": str(def.get("visual_style", "hq_aegis")),
		"role_tint": str(def.get("role_tint", "")),
		"origin": origin_cell,
		"footprint": fp,
		"pos": center,
		"armor": str(def.get("armor", "building")),
		"hp": float(def.get("max_hp", 1000.0)),
		"max_hp": float(def.get("max_hp", 1000.0)),
		"cost": int(def.get("cost", 1000)),
		"power_delta": int(def.get("power_delta", 0)),
		"sight_range": float(def.get("sight_range", 6.0)),
		"build_radius": int(def.get("build_radius", 5)),
		"is_refinery": bool(def.get("is_refinery", false)),
		"is_radar": bool(def.get("is_radar", false)),
		"category_tab": str(def.get("category_tab", "building")),
		"produces": str(def.get("produces", "")),
		"weapon_id": str(def.get("weapon_id", "")),
		"cooldown": 0.0,
		"turret_angle": -0.785,
		"repairing": false,
		"rally_point": Vector2(
			clampf(default_rally.x, 1.0, float(world.width) - 2.0),
			clampf(default_rally.y, 1.0, float(world.height) - 2.0)
		),
		"selected": false,
		"alive": true,
		"hit_flash": 0.0,
		"world_ref": world,
	}
	_id_to_index[bid] = _buildings.size()
	_buildings.append(b)
	return bid


func get_all_buildings() -> Array[Dictionary]:
	return _buildings


func get_building(bid: int) -> Dictionary:
	if not _id_to_index.has(bid):
		return {}
	return _buildings[int(_id_to_index[bid])]


func get_selected_building() -> Dictionary:
	for b in _buildings:
		if b["alive"] and b["selected"]:
			return b
	return {}


func clear_selection() -> void:
	for b in _buildings:
		b["selected"] = false


func count_alive(faction_id: String = "") -> int:
	var c: int = 0
	for b in _buildings:
		if not b["alive"]:
			continue
		if faction_id.is_empty() or str(b["faction"]) == faction_id:
			c += 1
	return c


func has_building_type(type_id: String, faction_id: String) -> bool:
	for b in _buildings:
		if b["alive"] and str(b["faction"]) == faction_id and str(b["type_id"]) == type_id:
			return true
	return false


func has_radar_building(faction_id: String) -> bool:
	for b in _buildings:
		if b["alive"] and str(b["faction"]) == faction_id and bool(b.get("is_radar", false)):
			return true
	return false


func has_active_radar(faction_id: String) -> bool:
	if not has_radar_building(faction_id):
		return false
	var pwr: Dictionary = get_power_balance(faction_id)
	return not bool(pwr["low_power"])


func find_producer_building(category: String, faction_id: String) -> Dictionary:
	for b in _buildings:
		if b["alive"] and str(b["faction"]) == faction_id and str(b["produces"]) == category:
			return b
	return {}


func get_nearest_refinery(pos: Vector2, faction_id: String) -> Dictionary:
	var best_ref: Dictionary = {}
	var best_d2: float = 1e12
	var fallback_hq: Dictionary = {}
	for b in _buildings:
		if not b["alive"] or str(b["faction"]) != faction_id:
			continue
		if bool(b["is_refinery"]):
			var d2: float = pos.distance_squared_to(b["pos"])
			if d2 < best_d2:
				best_d2 = d2
				best_ref = b
		elif str(b["type_id"]) == "aegis_command_hub" or str(b["type_id"]) == "iron_outpost_hq":
			fallback_hq = b
	return best_ref if not best_ref.is_empty() else fallback_hq


func is_within_build_radius(origin: Vector2i, fp: Vector2i, faction_id: String) -> bool:
	var target_center := Vector2(
		float(origin.x) + float(fp.x - 1) * 0.5,
		float(origin.y) + float(fp.y - 1) * 0.5
	)
	for b in _buildings:
		if not b["alive"] or str(b["faction"]) != faction_id:
			continue
		var rad: float = float(b["build_radius"]) + float(maxi(fp.x, fp.y)) * 0.5
		if target_center.distance_to(b["pos"]) <= rad:
			return true
	return false


func can_place_structure(
	origin: Vector2i, fp: Vector2i, faction_id: String, world: WorldManager
) -> bool:
	if world == null:
		return false
	if not world.can_place_building(origin, fp):
		return false
	return is_within_build_radius(origin, fp, faction_id)


func get_spawn_cell_near(bid: int, world: WorldManager) -> Vector2i:
	var b: Dictionary = get_building(bid)
	if b.is_empty():
		return Vector2i(1, 1)
	var orig: Vector2i = b["origin"]
	var fp: Vector2i = b["footprint"]
	for ring in range(1, 4):
		for dy in range(-ring, fp.y + ring):
			for dx in range(-ring, fp.x + ring):
				if dx >= 0 and dx < fp.x and dy >= 0 and dy < fp.y:
					continue
				var cx: int = orig.x + dx
				var cy: int = orig.y + dy
				if world.is_walkable_cell(cx, cy):
					return Vector2i(cx, cy)
	return world.find_nearest_walkable(Vector2i(orig.x + fp.x, orig.y + fp.y))


func set_rally_point(bid: int, dest: Vector2, world: WorldManager) -> void:
	var b: Dictionary = get_building(bid)
	if b.is_empty() or not b["alive"]:
		return
	var clamped := Vector2(
		clampf(dest.x, 0.5, float(world.width) - 1.5),
		clampf(dest.y, 0.5, float(world.height) - 1.5)
	)
	b["rally_point"] = clamped


func get_power_balance(faction_id: String) -> Dictionary:
	var produced: int = 0
	var drained: int = 0
	for b in _buildings:
		if not b["alive"] or str(b["faction"]) != faction_id:
			continue
		var delta: int = int(b["power_delta"])
		if delta >= 0:
			produced += delta
		else:
			drained += abs(delta)
	return {
		"produced": produced,
		"drained": drained,
		"net": produced - drained,
		"low_power": produced < drained,
	}


func get_production_speed_mult(faction_id: String) -> float:
	var pwr: Dictionary = get_power_balance(faction_id)
	return 0.5 if bool(pwr["low_power"]) else 1.0


func toggle_repair(bid: int) -> bool:
	var b: Dictionary = get_building(bid)
	if b.is_empty() or not b["alive"]:
		return false
	if float(b["hp"]) >= float(b["max_hp"]) - 0.1:
		b["repairing"] = false
		return false
	b["repairing"] = not bool(b["repairing"])
	return bool(b["repairing"])


func step_repairs(dt: float, resources: ResourceManager) -> void:
	if resources == null:
		return
	for b in _buildings:
		if not b["alive"] or not bool(b["repairing"]):
			continue
		var max_hp: float = float(b["max_hp"])
		var cur_hp: float = float(b["hp"])
		if cur_hp >= max_hp - 0.05:
			b["hp"] = max_hp
			b["repairing"] = false
			continue
		var faction: String = str(b["faction"])
		var spd_mult: float = get_production_speed_mult(faction)
		var heal: float = minf(max_hp - cur_hp, REPAIR_HP_PER_SEC * spd_mult * dt)
		var unit_cost: float = float(b["cost"]) / maxf(1.0, max_hp)
		var cred_need: int = maxi(1, int(ceil(heal * unit_cost * REPAIR_CREDIT_RATIO)))
		if resources.spend_credits(faction, cred_need):
			b["hp"] = minf(max_hp, cur_hp + heal)
			if float(b["hp"]) >= max_hp - 0.05:
				b["hp"] = max_hp
				b["repairing"] = false


func sell_building(bid: int, resources: ResourceManager) -> int:
	var b: Dictionary = get_building(bid)
	if b.is_empty() or not b["alive"]:
		return 0
	var hp_ratio: float = clampf(float(b["hp"]) / maxf(1.0, float(b["max_hp"])), 0.25, 1.0)
	var refund: int = int(round(float(b["cost"]) * SELL_REFUND_RATIO * hp_ratio))
	var faction: String = str(b["faction"])
	b["hp"] = 0.0
	b["alive"] = false
	b["selected"] = false
	b["repairing"] = false
	var w: WorldManager = b["world_ref"]
	if w != null:
		w.set_building_footprint(b["origin"], b["footprint"], false)
	if resources != null and refund > 0:
		resources.add_credits(faction, refund)
	building_sold.emit(bid, refund, faction)
	return refund


func apply_damage(bid: int, amount: float) -> bool:
	var b: Dictionary = get_building(bid)
	if b.is_empty() or not b["alive"]:
		return false
	b["hp"] = float(b["hp"]) - amount
	b["hit_flash"] = 0.16
	if float(b["hp"]) <= 0.0:
		b["hp"] = 0.0
		b["alive"] = false
		b["selected"] = false
		b["repairing"] = false
		var w: WorldManager = b["world_ref"]
		if w != null:
			w.set_building_footprint(b["origin"], b["footprint"], false)
		building_destroyed.emit(bid, b["pos"], str(b["faction"]))
		return true
	return false
