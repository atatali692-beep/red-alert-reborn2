class_name AIManager
extends Node
## Lightweight Stage 1 tactical enemy AI controller. Holds defensive posture until
## provoked or periodically probes toward the center bridges without random spam.

var _world: WorldManager
var _units: UnitManager
var _buildings: BuildingManager
var _decision_timer: float = 0.0
var _wave_sent: bool = false


func setup(p_world: WorldManager, p_units: UnitManager, p_buildings: BuildingManager) -> void:
	_world = p_world
	_units = p_units
	_buildings = p_buildings
	_decision_timer = 4.0
	_wave_sent = false


func step(dt: float, _tick_index: int) -> void:
	_decision_timer -= dt
	if _decision_timer > 0.0:
		return
	_decision_timer = 3.5

	if _units == null or _buildings == null or _world == null:
		return

	var enemy_faction: String = Services.enemy_faction(self)
	var player_faction: String = Services.player_faction(self)

	# Locate closest player unit or building to any enemy scout
	var enemy_ids: Array[int] = []
	for u in _units.get_all_units():
		if u["alive"] and str(u["faction"]) == enemy_faction:
			enemy_ids.append(int(u["id"]))
	if enemy_ids.is_empty():
		return

	if not _wave_sent and _units.count_alive(player_faction) > 0:
		_wave_sent = true
		var scouts: Array[int] = []
		for i in range(mini(2, enemy_ids.size())):
			scouts.append(enemy_ids[i])
		_units.issue_group_move(scouts, Vector2(15.5, 14.5), _world, true)
