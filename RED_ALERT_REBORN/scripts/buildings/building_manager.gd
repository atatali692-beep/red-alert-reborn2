class_name BuildingManager
extends Node
## Manages player and enemy base structures, footprints, power ledger, health,
## and destruction events.

signal building_destroyed(building_id: int, center_pos: Vector2, faction: String)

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

	var b := {
		"id": bid,
		"type_id": type_id,
		"name": str(def.get("name", type_id)),
		"faction": faction_id,
		"visual_style": str(def.get("visual_style", "hq_aegis")),
		"origin": origin_cell,
		"footprint": fp,
		"pos": center,
		"armor": str(def.get("armor", "building")),
		"hp": float(def.get("max_hp", 1000.0)),
		"max_hp": float(def.get("max_hp", 1000.0)),
		"power_delta": int(def.get("power_delta", 0)),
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
		var w: WorldManager = b["world_ref"]
		if w != null:
			w.set_building_footprint(b["origin"], b["footprint"], false)
		building_destroyed.emit(bid, b["pos"], str(b["faction"]))
		return true
	return false
