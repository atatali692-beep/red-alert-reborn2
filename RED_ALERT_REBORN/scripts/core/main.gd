extends Node2D
## Stage 1 main scene bootstrapper wiring World, Simulation, Units, Buildings,
## Combat, Projectiles, Effects, AI, Camera, Selection, Touch Input, and HUD.

const GameManagerScript = preload("res://scripts/core/game_manager.gd")

var world: WorldManager
var units: UnitManager
var buildings: BuildingManager
var projectiles: ProjectileManager
var effects: EffectManager
var combat: CombatManager
var ai: AIManager
var sim: SimulationManager
var selection: SelectionManager
var camera: CameraManager
var renderer: IsometricRenderer
var input_layer: CanvasLayer
var input_ctrl: MobileInputController
var hud: HudController


func _ready() -> void:
	world = WorldManager.new()
	world.name = "WorldManager"
	add_child(world)

	units = UnitManager.new()
	units.name = "UnitManager"
	add_child(units)

	buildings = BuildingManager.new()
	buildings.name = "BuildingManager"
	add_child(buildings)

	projectiles = ProjectileManager.new()
	projectiles.name = "ProjectileManager"
	add_child(projectiles)

	effects = EffectManager.new()
	effects.name = "EffectManager"
	add_child(effects)

	combat = CombatManager.new()
	combat.name = "CombatManager"
	add_child(combat)

	ai = AIManager.new()
	ai.name = "AIManager"
	add_child(ai)

	sim = SimulationManager.new()
	sim.name = "SimulationManager"
	add_child(sim)

	selection = SelectionManager.new()
	selection.name = "SelectionManager"
	add_child(selection)

	camera = CameraManager.new()
	camera.name = "CameraManager"
	camera.enabled = true
	add_child(camera)

	renderer = IsometricRenderer.new()
	renderer.name = "IsometricRenderer"
	add_child(renderer)

	input_layer = CanvasLayer.new()
	input_layer.name = "InputLayer"
	input_layer.layer = 1
	add_child(input_layer)

	input_ctrl = MobileInputController.new()
	input_ctrl.name = "MobileInputController"
	input_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	input_layer.add_child(input_ctrl)

	hud = HudController.new()
	hud.name = "HudController"
	hud.layer = 5
	add_child(hud)

	units.unit_destroyed.connect(_on_unit_destroyed)
	buildings.building_destroyed.connect(_on_building_destroyed)
	hud.restart_requested.connect(_start_stage1_mission)
	hud.spawn_stress_requested.connect(_spawn_benchmark_wave)

	renderer.setup(world, units, buildings, projectiles, effects, selection)
	sim.setup(world, units, buildings, projectiles, effects, combat, ai)
	selection.setup(units, buildings, world, effects)
	input_ctrl.setup(camera, selection)
	hud.setup(sim, units, buildings, selection, input_ctrl, world, camera)

	_start_stage1_mission()


func _process(delta: float) -> void:
	sim.advance(delta)


func _start_stage1_mission() -> void:
	var reg: Node = Services.data_registry(self)
	var gm: Node = Services.game_manager(self)
	if reg == null or gm == null:
		push_error("Missing DataRegistry or GameManager autoload.")
		return
	var mission: Dictionary = reg.call("load_mission", "res://data/missions/stage1_skirmish.json")
	if mission.is_empty():
		push_error("Failed to load Stage 1 mission JSON.")
		return

	var player_f: String = str(mission.get("player_faction", "aegis_alliance"))
	var enemy_f: String = str(mission.get("enemy_faction", "iron_pact"))
	gm.set("player_faction", player_f)
	gm.set("enemy_faction", enemy_f)
	gm.set("credits", int(mission.get("starting_credits", 2500)))
	gm.call("set_sim_hz", int(mission.get("default_sim_hz", 30)))
	gm.call("set_state", GameManagerScript.GameState.ACTIVE)

	units.set_dependencies(reg, gm)
	buildings.set_dependencies(reg)
	units.clear()
	buildings.clear()
	projectiles.clear()
	effects.clear()
	world.build_stage1_map(int(mission.get("map_width", 32)), int(mission.get("map_height", 32)))
	ai.setup(world, units, buildings)

	for pb in mission.get("player_buildings", []):
		var pc: Array = pb["cell"]
		buildings.spawn_building(str(pb["type"]), Vector2i(int(pc[0]), int(pc[1])), world, player_f)

	for pu in mission.get("player_units", []):
		var uc: Array = pu["cell"]
		units.spawn_unit(str(pu["type"]), Vector2i(int(uc[0]), int(uc[1])), player_f)

	for eb in mission.get("enemy_buildings", []):
		var ec: Array = eb["cell"]
		buildings.spawn_building(str(eb["type"]), Vector2i(int(ec[0]), int(ec[1])), world, enemy_f)

	for eu in mission.get("enemy_units", []):
		var euc: Array = eu["cell"]
		units.spawn_unit(str(eu["type"]), Vector2i(int(euc[0]), int(euc[1])), enemy_f)

	# Focus camera between player Aegis base and front-line tanks
	camera.focus_world_iso(world.grid_to_iso(Vector2(11.0, 20.0)))
	sim.reset_benchmark()


func _spawn_benchmark_wave() -> void:
	# Spawns 5 Aegis and 5 Iron Pact units near central bridges to benchmark 20/30/60 Hz
	var player_f: String = Services.player_faction(self)
	var enemy_f: String = Services.enemy_faction(self)
	for i in range(5):
		var pcell: Vector2i = world.find_nearest_walkable(Vector2i(11 + i, 19))
		var ptype: String = "aegis_vanguard" if i < 2 else "aegis_striker"
		units.spawn_unit(ptype, pcell, player_f)
		var ecell: Vector2i = world.find_nearest_walkable(Vector2i(18 + i, 12))
		var etype: String = "iron_brawler" if i < 2 else "iron_conscript"
		units.spawn_unit(etype, ecell, enemy_f)


func _on_unit_destroyed(_uid: int, pos: Vector2, _faction: String, category: String) -> void:
	var scale: float = 1.15 if category == "vehicle" else 0.55
	effects.spawn_explosion(pos, scale)
	if category == "vehicle":
		effects.spawn_crater(pos, 0.9)


func _on_building_destroyed(_bid: int, pos: Vector2, _faction: String) -> void:
	effects.spawn_explosion(pos, 1.9)
	effects.spawn_crater(pos, 1.65)
