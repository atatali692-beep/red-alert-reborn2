extends Node
## Centralized data-driven registry loading JSON definitions for factions, units,
## buildings, weapons, warheads, and missions. Zero hardcoded stats in simulation code.

const MAP_CATALOG: Array[Dictionary] = [
	{
		"id": "frontier_crossing",
		"short_name": "Frontier",
		"path": "res://data/maps/frontier_crossing.json",
	},
	{
		"id": "twin_canyons",
		"short_name": "Canyons",
		"path": "res://data/maps/twin_canyons.json",
	},
	{
		"id": "delta_bastion",
		"short_name": "Delta",
		"path": "res://data/maps/delta_bastion.json",
	},
]

var factions: Dictionary = {}
var warheads: Dictionary = {}
var weapons: Dictionary = {}
var units: Dictionary = {}
var buildings: Dictionary = {}
var loaded: bool = false


func _ready() -> void:
	load_all()


func load_all() -> bool:
	var faction_data: Dictionary = _load_json("res://data/factions/factions.json")
	var weapon_data: Dictionary = _load_json("res://data/weapons/weapons.json")
	var unit_data: Dictionary = _load_json("res://data/units/units.json")
	var building_data: Dictionary = _load_json("res://data/buildings/buildings.json")

	factions = faction_data.get("factions", {})
	warheads = weapon_data.get("warheads", {})
	weapons = weapon_data.get("weapons", {})
	units = unit_data.get("units", {})
	buildings = building_data.get("buildings", {})

	loaded = (
		not factions.is_empty()
		and not warheads.is_empty()
		and not weapons.is_empty()
		and not units.is_empty()
		and not buildings.is_empty()
	)
	return loaded


func load_mission(path: String) -> Dictionary:
	return _load_json(path)


func get_map_catalog() -> Array[Dictionary]:
	return MAP_CATALOG


func load_map(path_or_id: String) -> Dictionary:
	if path_or_id.begins_with("res://"):
		return _load_json(path_or_id)
	for entry in MAP_CATALOG:
		if str(entry["id"]) == path_or_id:
			return _load_json(str(entry["path"]))
	return {}


func get_faction(faction_id: String) -> Dictionary:
	return factions.get(faction_id, {})


func get_unit(unit_id: String) -> Dictionary:
	return units.get(unit_id, {})


func get_building(building_id: String) -> Dictionary:
	return buildings.get(building_id, {})


func get_weapon(weapon_id: String) -> Dictionary:
	return weapons.get(weapon_id, {})


func get_warhead(warhead_id: String) -> Dictionary:
	return warheads.get(warhead_id, {})


func compute_damage(weapon_id: String, target_armor: String, distance_ratio: float = 0.0) -> float:
	var weapon: Dictionary = get_weapon(weapon_id)
	if weapon.is_empty():
		return 0.0
	var base_damage: float = float(weapon.get("damage", 0.0))
	var warhead_id: String = str(weapon.get("warhead_id", ""))
	var warhead: Dictionary = get_warhead(warhead_id)
	var verses: Dictionary = warhead.get("verses", {})
	var multiplier: float = float(verses.get(target_armor, 1.0))
	var falloff: float = clampf(1.0 - distance_ratio * 0.55, 0.25, 1.0)
	return maxf(1.0, base_damage * multiplier * falloff)


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataRegistry missing JSON file: %s" % path)
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DataRegistry failed to open JSON file: %s" % path)
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DataRegistry invalid JSON root in: %s" % path)
		return {}
	return parsed
