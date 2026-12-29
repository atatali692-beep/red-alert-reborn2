class_name SimulationManager
extends Node
## Centralized fixed-tick RTS simulation orchestrator.
## Supports live runtime switching between 20 Hz, 30 Hz, and 60 Hz for benchmarking.

signal tick_completed(tick_index: int, tick_ms: float)

const GameManagerScript = preload("res://scripts/core/game_manager.gd")

var accumulator: float = 0.0
var tick_count: int = 0
var last_tick_ms: float = 0.0
var avg_tick_ms: float = 0.0
var peak_tick_ms: float = 0.0
var last_spatial_checks: int = 0
var interpolation_alpha: float = 0.0

var spatial_hash: SpatialHash2D = SpatialHash2D.new(3.5)

var world: WorldManager
var units: UnitManager
var buildings: BuildingManager
var projectiles: ProjectileManager
var effects: EffectManager
var combat: CombatManager
var ai: AIManager
var resources: ResourceManager
var production: ProductionManager
var fog: FogManager


func setup(
	p_world: WorldManager,
	p_units: UnitManager,
	p_buildings: BuildingManager,
	p_projectiles: ProjectileManager,
	p_effects: EffectManager,
	p_combat: CombatManager,
	p_ai: AIManager,
	p_resources: ResourceManager = null,
	p_production: ProductionManager = null,
	p_fog: FogManager = null
) -> void:
	world = p_world
	units = p_units
	buildings = p_buildings
	projectiles = p_projectiles
	effects = p_effects
	combat = p_combat
	ai = p_ai
	resources = p_resources
	production = p_production
	fog = p_fog


func advance(delta: float) -> void:
	var gm: Node = Services.game_manager(self)
	if gm == null or not bool(gm.call("is_running")):
		return
	var hz: int = maxi(10, int(gm.get("sim_hz")))
	var step: float = 1.0 / float(hz)
	var spd: float = float(gm.get("game_speed"))
	accumulator += minf(delta * spd, 0.25)

	var max_substeps: int = 4
	var steps_done: int = 0
	while accumulator >= step and steps_done < max_substeps:
		run_single_tick(step)
		accumulator -= step
		steps_done += 1

	interpolation_alpha = clampf(accumulator / step, 0.0, 1.0)


func run_single_tick(dt: float) -> void:
	var start_usec: int = Time.get_ticks_usec()
	tick_count += 1

	# Rebuild spatial hash once per tick for O(1) neighbor queries across combat & steering
	spatial_hash.clear()
	var unit_list: Array[Dictionary] = units.get_all_units()
	for u in unit_list:
		if u["alive"]:
			spatial_hash.insert(int(u["id"]), u["pos"])

	ai.step(dt, tick_count)
	units.step_movement(dt, world, spatial_hash)
	last_spatial_checks = combat.step(
		dt, tick_count, units, buildings, projectiles, effects, spatial_hash, world
	)
	projectiles.step(dt, units, buildings, effects, spatial_hash)
	if resources != null:
		resources.step(dt, world, units, buildings)
		buildings.step_repairs(dt, resources)
	if production != null and resources != null:
		production.step(dt, world, units, buildings, resources)
	if fog != null:
		fog.step(dt, units, buildings, Services.player_faction(self))
	effects.step(dt)
	_check_victory_conditions()

	var elapsed_ms: float = float(Time.get_ticks_usec() - start_usec) / 1000.0
	last_tick_ms = elapsed_ms
	avg_tick_ms = lerpf(avg_tick_ms, elapsed_ms, 0.12)
	if elapsed_ms > peak_tick_ms:
		peak_tick_ms = elapsed_ms
	tick_completed.emit(tick_count, elapsed_ms)


func reset_benchmark() -> void:
	avg_tick_ms = last_tick_ms
	peak_tick_ms = last_tick_ms


func _check_victory_conditions() -> void:
	var gm: Node = Services.game_manager(self)
	if gm == null:
		return
	var enemy_f: String = str(gm.get("enemy_faction"))
	var player_f: String = str(gm.get("player_faction"))
	var e_units: int = units.count_alive(enemy_f)
	var e_bld: int = buildings.count_alive(enemy_f)
	var p_units: int = units.count_alive(player_f)
	var p_bld: int = buildings.count_alive(player_f)
	if e_units + e_bld == 0:
		gm.call("set_state", GameManagerScript.GameState.VICTORY)
	elif p_units + p_bld == 0:
		gm.call("set_state", GameManagerScript.GameState.DEFEAT)
