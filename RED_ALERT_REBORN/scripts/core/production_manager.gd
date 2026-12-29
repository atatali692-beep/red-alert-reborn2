class_name ProductionManager
extends Node
## Classic RA2-style per-faction production queues for Buildings, Infantry, and
## Vehicles with prerequisite checks, real-time credit drain, low-power slowdown,
## cancellation refunds, ready-to-place building state, and rally spawning.

signal production_completed(faction_id: String, tab: String, item_id: String)
signal building_placed(faction_id: String, type_id: String, origin: Vector2i, building_id: int)
signal unit_trained(faction_id: String, type_id: String, unit_id: int)

const TABS: Array[String] = ["building", "defense", "infantry", "vehicle"]
const MAX_QUEUE_LEN: int = 6

var _queues: Dictionary = {}
var _ready_building: Dictionary = {}
var _ready_defense: Dictionary = {}
var _data_registry: Node = null


func set_dependencies(p_data_registry: Node) -> void:
	_data_registry = p_data_registry


func reset() -> void:
	_queues.clear()
	_ready_building.clear()
	_ready_defense.clear()


func get_available_items(tab: String, faction_id: String) -> Array[Dictionary]:
	var reg: Node = _data_registry if _data_registry != null else Services.data_registry(self)
	if reg == null:
		return []
	var out: Array[Dictionary] = []
	if tab == "building" or tab == "defense":
		var b_dict: Dictionary = reg.get("buildings")
		for key in b_dict.keys():
			var d: Dictionary = b_dict[key]
			var d_tab: String = str(d.get("category_tab", "building"))
			if (
				str(d.get("faction", "")) == faction_id
				and bool(d.get("buildable", false))
				and d_tab == tab
			):
				out.append(d)
	else:
		var u_dict: Dictionary = reg.get("units")
		for key in u_dict.keys():
			var u: Dictionary = u_dict[key]
			if (
				str(u.get("faction", "")) == faction_id
				and bool(u.get("buildable", false))
				and str(u.get("category", "")) == tab
			):
				out.append(u)
	return out


func can_queue_item(
	tab: String, item_id: String, faction_id: String, buildings: BuildingManager
) -> bool:
	var def: Dictionary = _get_item_def(tab, item_id)
	if def.is_empty():
		return false
	if not bool(def.get("buildable", false)):
		return false
	if (tab == "building" or tab == "defense") and not get_ready_for_tab(faction_id, tab).is_empty():
		return false
	var prereq: String = str(def.get("prerequisite", ""))
	if not prereq.is_empty() and not buildings.has_building_type(prereq, faction_id):
		return false
	var q: Array = _get_queue(faction_id, tab)
	return q.size() < MAX_QUEUE_LEN


func queue_item(
	tab: String,
	item_id: String,
	faction_id: String,
	buildings: BuildingManager
) -> bool:
	if not can_queue_item(tab, item_id, faction_id, buildings):
		return false
	var def: Dictionary = _get_item_def(tab, item_id)
	var total_cost: int = maxi(1, int(def.get("cost", 100)))
	var build_time: float = maxf(0.5, float(def.get("build_time", 4.0)))
	var q: Array = _get_queue(faction_id, tab)
	# Building and Defense tabs each allow one active structure construction at a time
	if (tab == "building" or tab == "defense") and not q.is_empty():
		return false
	q.append({
		"id": item_id,
		"tab": tab,
		"cost": total_cost,
		"spent": 0,
		"build_time": build_time,
		"progress": 0.0,
		"stalled": false,
	})
	return true


func cancel_item(tab: String, faction_id: String, resources: ResourceManager) -> int:
	var q: Array = _get_queue(faction_id, tab)
	if q.is_empty():
		return 0
	var entry: Dictionary = q.pop_back()
	var refund: int = int(entry["spent"])
	if refund > 0 and resources != null:
		resources.add_credits(faction_id, refund)
	return refund


func get_active_entry(faction_id: String, tab: String) -> Dictionary:
	var q: Array = _get_queue(faction_id, tab)
	if q.is_empty():
		return {}
	return q[0]


func get_queue_count(faction_id: String, tab: String, item_id: String = "") -> int:
	var q: Array = _get_queue(faction_id, tab)
	if item_id.is_empty():
		return q.size()
	var cnt: int = 0
	for entry in q:
		if str(entry["id"]) == item_id:
			cnt += 1
	return cnt


func get_ready_building(faction_id: String) -> String:
	return str(_ready_building.get(faction_id, ""))


func get_ready_for_tab(faction_id: String, tab: String) -> String:
	if tab == "defense":
		return str(_ready_defense.get(faction_id, ""))
	return str(_ready_building.get(faction_id, ""))


func place_ready_building(
	faction_id: String,
	origin: Vector2i,
	world: WorldManager,
	buildings: BuildingManager,
	units: UnitManager,
	tab: String = "building"
) -> int:
	var ready_id: String = get_ready_for_tab(faction_id, tab)
	if ready_id.is_empty():
		return -1
	var def: Dictionary = _get_item_def(tab, ready_id)
	if def.is_empty():
		return -1
	var fp_arr: Array = def.get("footprint", [2, 2])
	var fp := Vector2i(int(fp_arr[0]), int(fp_arr[1]))
	if not buildings.can_place_structure(origin, fp, faction_id, world):
		return -1
	var bid: int = buildings.spawn_building(ready_id, origin, world, faction_id)
	if bid <= 0:
		return -1
	if tab == "defense":
		_ready_defense.erase(faction_id)
	else:
		_ready_building.erase(faction_id)
	building_placed.emit(faction_id, ready_id, origin, bid)

	# Classic RA2 refinery perk: spawns a free ore harvester immediately
	var free_unit: String = str(def.get("free_unit", ""))
	if not free_unit.is_empty() and units != null:
		var spawn_cell: Vector2i = buildings.get_spawn_cell_near(bid, world)
		var uid: int = units.spawn_unit(free_unit, spawn_cell, faction_id)
		if uid > 0:
			unit_trained.emit(faction_id, free_unit, uid)
	return bid


func step(
	dt: float,
	world: WorldManager,
	units: UnitManager,
	buildings: BuildingManager,
	resources: ResourceManager
) -> void:
	if resources == null or buildings == null:
		return
	for faction_id in _queues.keys():
		var spd_mult: float = buildings.get_production_speed_mult(str(faction_id))
		var f_queues: Dictionary = _queues[faction_id]
		for tab in TABS:
			if not f_queues.has(tab):
				continue
			var q: Array = f_queues[tab]
			if q.is_empty():
				continue
			var entry: Dictionary = q[0]
			var b_time: float = float(entry["build_time"])
			var total_cost: int = int(entry["cost"])
			var cur_prog: float = float(entry["progress"])
			var target_prog: float = minf(1.0, cur_prog + (dt * spd_mult) / b_time)
			var target_spent: int = int(ceil(float(total_cost) * target_prog))
			var due: int = maxi(0, target_spent - int(entry["spent"]))
			var paid: int = resources.drain_credits_partial(str(faction_id), due)

			if due > 0 and paid < due:
				var paid_frac: float = float(paid) / float(total_cost)
				entry["spent"] = int(entry["spent"]) + paid
				entry["progress"] = minf(1.0, cur_prog + paid_frac)
				entry["stalled"] = true
				continue

			entry["stalled"] = false
			entry["spent"] = int(entry["spent"]) + paid
			entry["progress"] = target_prog

			if float(entry["progress"]) >= 0.999 and int(entry["spent"]) >= total_cost:
				q.pop_front()
				_complete_entry(str(faction_id), tab, str(entry["id"]), world, units, buildings)


func _complete_entry(
	faction_id: String,
	tab: String,
	item_id: String,
	world: WorldManager,
	units: UnitManager,
	buildings: BuildingManager
) -> void:
	production_completed.emit(faction_id, tab, item_id)
	if tab == "building":
		_ready_building[faction_id] = item_id
		return
	if tab == "defense":
		_ready_defense[faction_id] = item_id
		return
	var prod: Dictionary = buildings.find_producer_building(tab, faction_id)
	if prod.is_empty() or units == null or world == null:
		return
	var spawn_cell: Vector2i = buildings.get_spawn_cell_near(int(prod["id"]), world)
	var uid: int = units.spawn_unit(item_id, spawn_cell, faction_id)
	if uid > 0:
		var rally: Vector2 = prod["rally_point"]
		units.issue_move_order(uid, rally, world, false, false)
		unit_trained.emit(faction_id, item_id, uid)


func _get_queue(faction_id: String, tab: String) -> Array:
	if not _queues.has(faction_id):
		_queues[faction_id] = {}
	var f_map: Dictionary = _queues[faction_id]
	if not f_map.has(tab):
		f_map[tab] = []
	return f_map[tab]


func _get_item_def(tab: String, item_id: String) -> Dictionary:
	var reg: Node = _data_registry if _data_registry != null else Services.data_registry(self)
	if reg == null:
		return {}
	if tab == "building" or tab == "defense":
		return reg.call("get_building", item_id)
	return reg.call("get_unit", item_id)
