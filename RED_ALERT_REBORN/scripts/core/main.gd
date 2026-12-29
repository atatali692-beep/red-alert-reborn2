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
var resources: ResourceManager
var production: ProductionManager
var fog: FogManager
var selection: SelectionManager
var camera: CameraManager
var renderer: IsometricRenderer
var input_layer: CanvasLayer
var input_ctrl: MobileInputController
var hud: HudController


var _map_index: int = 0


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

	resources = ResourceManager.new()
	resources.name = "ResourceManager"
	add_child(resources)

	production = ProductionManager.new()
	production.name = "ProductionManager"
	add_child(production)

	fog = FogManager.new()
	fog.name = "FogManager"
	add_child(fog)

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
	hud.restart_requested.connect(_start_active_map)
	hud.spawn_stress_requested.connect(_spawn_benchmark_wave)
	hud.map_cycle_requested.connect(_cycle_map)
	hud.grid_overlay_toggled.connect(_on_toggle_grid_overlay)
	hud.fog_toggled.connect(_on_toggle_fog)

	renderer.setup(world, units, buildings, projectiles, effects, selection)
	renderer.set_resources(resources)
	renderer.set_fog(fog)
	sim.setup(world, units, buildings, projectiles, effects, combat, ai, resources, production, fog)
	selection.setup(units, buildings, world, effects)
	selection.set_economy(resources, production)
	input_ctrl.setup(camera, selection)
	hud.setup(sim, units, buildings, selection, input_ctrl, world, camera, renderer)
	hud.set_economy(resources, production)
	hud.set_fog(fog)

	_start_active_map()


func _process(delta: float) -> void:
	sim.advance(delta)


func _input(event: InputEvent) -> void:
	if selection == null or not selection.placement_active:
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		var xform: Transform2D = get_viewport().get_canvas_transform().affine_inverse()
		selection.update_placement_hover(xform * event.position)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if ke.keycode == KEY_ESCAPE and selection.placement_active:
		selection.cancel_placement()
	elif ke.keycode == KEY_X:
		selection.command_scatter()
	elif ke.keycode >= KEY_1 and ke.keycode <= KEY_3:
		var slot: int = int(ke.keycode) - int(KEY_0)
		if ke.ctrl_pressed:
			selection.assign_control_group(slot)
		else:
			selection.recall_control_group(slot, camera)


func _cycle_map() -> void:
	var reg: Node = Services.data_registry(self)
	if reg == null:
		return
	var catalog: Array = reg.call("get_map_catalog")
	if catalog.is_empty():
		return
	_map_index = (_map_index + 1) % catalog.size()
	_start_active_map()


func _on_toggle_grid_overlay() -> void:
	renderer.toggle_grid_overlay()


func _on_toggle_fog() -> void:
	fog.toggle_enabled()
	if fog.enabled:
		fog.update_vision(units, buildings, Services.player_faction(self), true)


func _start_active_map() -> void:
	var reg: Node = Services.data_registry(self)
	var gm: Node = Services.game_manager(self)
	if reg == null or gm == null:
		push_error("Missing DataRegistry or GameManager autoload.")
		return
	var catalog: Array = reg.call("get_map_catalog")
	var map_data: Dictionary = {}
	if not catalog.is_empty():
		var entry: Dictionary = catalog[_map_index % catalog.size()]
		map_data = reg.call("load_map", str(entry["path"]))
	if map_data.is_empty():
		map_data = reg.call("load_mission", "res://data/missions/stage1_skirmish.json")
	if map_data.is_empty():
		push_error("Failed to load active map JSON.")
		return

	var player_f: String = str(map_data.get("player_faction", "aegis_alliance"))
	var enemy_f: String = str(map_data.get("enemy_faction", "iron_pact"))
	gm.set("player_faction", player_f)
	gm.set("enemy_faction", enemy_f)
	gm.set("credits", int(map_data.get("starting_credits", 2500)))
	gm.call("set_sim_hz", int(map_data.get("default_sim_hz", 30)))
	gm.call("set_state", GameManagerScript.GameState.ACTIVE)

	units.set_dependencies(reg, gm)
	buildings.set_dependencies(reg)
	resources.set_dependencies(gm)
	production.set_dependencies(reg)
	units.clear()
	buildings.clear()
	projectiles.clear()
	effects.clear()
	selection.cancel_placement()
	if not map_data.has("features"):
		world.build_stage1_map(
			int(map_data.get("map_width", 32)),
			int(map_data.get("map_height", 32))
		)
	else:
		world.load_map_data(map_data)
	resources.reset(world, int(map_data.get("starting_credits", 2500)), player_f, enemy_f)
	production.reset()
	hud.set_economy(resources, production)
	camera.set_bounds_from_world(world.get_world_iso_bounds())
	fog.setup(world.width, world.height)
	ai.setup(world, units, buildings, resources, production)

	for pb in map_data.get("player_buildings", []):
		var pc: Array = pb["cell"]
		buildings.spawn_building(str(pb["type"]), Vector2i(int(pc[0]), int(pc[1])), world, player_f)

	for pu in map_data.get("player_units", []):
		var uc: Array = pu["cell"]
		var p_cell: Vector2i = world.find_nearest_walkable(Vector2i(int(uc[0]), int(uc[1])))
		units.spawn_unit(str(pu["type"]), p_cell, player_f)

	for eb in map_data.get("enemy_buildings", []):
		var ec: Array = eb["cell"]
		buildings.spawn_building(str(eb["type"]), Vector2i(int(ec[0]), int(ec[1])), world, enemy_f)

	for eu in map_data.get("enemy_units", []):
		var euc: Array = eu["cell"]
		var e_cell: Vector2i = world.find_nearest_walkable(Vector2i(int(euc[0]), int(euc[1])))
		units.spawn_unit(str(eu["type"]), e_cell, enemy_f)

	fog.update_vision(units, buildings, player_f, true)
	camera.focus_world_iso(world.grid_to_iso(world.camera_focus_cell))
	sim.reset_benchmark()


func _spawn_benchmark_wave() -> void:
	var player_f: String = Services.player_faction(self)
	var enemy_f: String = Services.enemy_faction(self)
	var mid_x: int = int(world.width * 0.5)
	var mid_y: int = int(world.height * 0.5)
	for i in range(5):
		var pcell: Vector2i = world.find_nearest_walkable(Vector2i(mid_x - 5 + i, mid_y + 4))
		var ptype: String = "aegis_vanguard" if i < 2 else "aegis_striker"
		units.spawn_unit(ptype, pcell, player_f)
		var ecell: Vector2i = world.find_nearest_walkable(Vector2i(mid_x + 2 + i, mid_y - 4))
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
