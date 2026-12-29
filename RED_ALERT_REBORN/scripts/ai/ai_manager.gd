class_name AIManager
extends Node
## Stage 5 tactical Iron Pact AI controller with economy awareness,
## reinforcement production cap, base defense response, and escalating waves.

const DECISION_INTERVAL: float = 2.5
const FIRST_WAVE_DELAY: float = 6.0
const WAVE_INTERVAL: float = 18.0
const PASSIVE_DRIP_PER_SEC: float = 22.0
const MAX_AI_UNITS: int = 14
const COST_CONSCRIPT: int = 150
const COST_BRAWLER: int = 550

var wave_count: int = 0

var _world: WorldManager
var _units: UnitManager
var _buildings: BuildingManager
var _resources: ResourceManager
var _production: ProductionManager
var _decision_timer: float = 0.0
var _wave_timer: float = 0.0
var _drip_accum: float = 0.0
var _wave_sent: bool = false


func setup(
	p_world: WorldManager,
	p_units: UnitManager,
	p_buildings: BuildingManager,
	p_resources: ResourceManager = null,
	p_production: ProductionManager = null
) -> void:
	_world = p_world
	_units = p_units
	_buildings = p_buildings
	_resources = p_resources
	_production = p_production
	_decision_timer = 1.5
	_wave_timer = FIRST_WAVE_DELAY
	_drip_accum = 0.0
	_wave_sent = false
	wave_count = 0


func step(dt: float, _tick_index: int) -> void:
	if _units == null or _buildings == null or _world == null:
		return

	var enemy_faction: String = Services.enemy_faction(self)
	if _resources != null:
		_drip_accum += PASSIVE_DRIP_PER_SEC * dt
		if _drip_accum >= 1.0:
			var whole: int = int(floor(_drip_accum))
			_drip_accum -= float(whole)
			_resources.add_credits(enemy_faction, whole)

	_wave_timer -= dt
	_decision_timer -= dt
	if _decision_timer > 0.0:
		return
	_decision_timer = DECISION_INTERVAL

	var player_faction: String = Services.player_faction(self)
	_try_reinforce(enemy_faction)

	var enemy_ids: Array[int] = _collect_alive_units(enemy_faction)
	if enemy_ids.is_empty():
		return

	# Priority 1: rally idle defenders if any Iron Pact building is damaged
	var threat_pos: Vector2 = _find_damaged_base_pos(enemy_faction)
	if threat_pos != Vector2(-1.0, -1.0):
		var defenders: Array[int] = []
		for uid in enemy_ids:
			var u: Dictionary = _units.get_unit(uid)
			if str(u.get("state", "idle")) == "idle" or str(u.get("state", "")) == "guard":
				defenders.append(uid)
				if defenders.size() >= 3:
					break
		if not defenders.is_empty():
			_units.issue_group_move(defenders, threat_pos, _world, true)
			return

	# Priority 2: launch escalating combined-arms attack waves
	if _wave_timer <= 0.0 and _units.count_alive(player_faction) > 0:
		wave_count += 1
		_wave_sent = true
		_wave_timer = WAVE_INTERVAL
		var target_pos: Vector2 = _find_player_target_pos(player_faction)
		var wave_size: int = mini(enemy_ids.size(), mini(2 + wave_count, 6))
		var squad: Array[int] = []
		for i in range(wave_size):
			squad.append(enemy_ids[i])
		_units.issue_group_move(squad, target_pos, _world, true)


func _try_reinforce(enemy_faction: String) -> void:
	if _resources == null:
		return
	if _units.count_alive(enemy_faction) >= MAX_AI_UNITS:
		return
	var producer: Dictionary = _buildings.find_producer_building("vehicle", enemy_faction)
	if producer.is_empty():
		producer = _buildings.get_nearest_refinery(Vector2.ZERO, enemy_faction)
	if producer.is_empty():
		return
	var unit_type: String = "iron_conscript"
	var cost: int = COST_CONSCRIPT
	if _resources.get_credits(enemy_faction) >= COST_BRAWLER and (wave_count % 2 == 0):
		unit_type = "iron_brawler"
		cost = COST_BRAWLER
	if not _resources.spend_credits(enemy_faction, cost):
		return
	var spawn_cell: Vector2i = _buildings.get_spawn_cell_near(int(producer["id"]), _world)
	_units.spawn_unit(unit_type, spawn_cell, enemy_faction)


func _collect_alive_units(faction_id: String) -> Array[int]:
	var out: Array[int] = []
	for u in _units.get_all_units():
		if u["alive"] and str(u["faction"]) == faction_id:
			out.append(int(u["id"]))
	return out


func _find_damaged_base_pos(enemy_faction: String) -> Vector2:
	for b in _buildings.get_all_buildings():
		if not b["alive"] or str(b["faction"]) != enemy_faction:
			continue
		if float(b["hp"]) < float(b["max_hp"]) - 1.0:
			return b["pos"]
	return Vector2(-1.0, -1.0)


func _find_player_target_pos(player_faction: String) -> Vector2:
	for b in _buildings.get_all_buildings():
		if b["alive"] and str(b["faction"]) == player_faction:
			return b["pos"]
	for u in _units.get_all_units():
		if u["alive"] and str(u["faction"]) == player_faction:
			return u["pos"]
	return Vector2(float(_world.width) * 0.5, float(_world.height) * 0.5)
