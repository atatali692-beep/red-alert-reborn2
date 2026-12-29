class_name HudController
extends CanvasLayer
## Android-first landscape HUD built cleanly in code for zero broken scene references.
## Displays Credits, Power, Unit Count, Sim Hz Benchmark switch (20 / 30 / 60 Hz),
## Select/Pan mode toggle, Order buttons, Minimap, and Victory/Defeat banner.

signal restart_requested
signal spawn_stress_requested
signal map_cycle_requested
signal grid_overlay_toggled

const GameManagerScript = preload("res://scripts/core/game_manager.gd")

var sim: SimulationManager
var units: UnitManager
var buildings: BuildingManager
var selection: SelectionManager
var input_ctrl: MobileInputController
var world: WorldManager
var renderer: IsometricRenderer
var minimap: MinimapView

var _stats_label: Label
var _sel_label: Label
var _map_btn: Button
var _grid_btn: Button
var _hz_btn: Button
var _mode_btn: Button
var _speed_btn: Button
var _pause_btn: Button
var _atk_move_btn: Button
var _outcome_panel: PanelContainer
var _outcome_label: Label


func setup(
	p_sim: SimulationManager,
	p_units: UnitManager,
	p_buildings: BuildingManager,
	p_selection: SelectionManager,
	p_input_ctrl: MobileInputController,
	p_world: WorldManager,
	p_camera: CameraManager,
	p_renderer: IsometricRenderer = null
) -> void:
	sim = p_sim
	units = p_units
	buildings = p_buildings
	selection = p_selection
	input_ctrl = p_input_ctrl
	world = p_world
	renderer = p_renderer
	_build_ui(p_world, p_camera)


func _build_ui(world: WorldManager, camera: CameraManager) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top operational strip
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 12
	top_bar.offset_top = 10
	top_bar.offset_right = -12
	top_bar.offset_bottom = 58
	root.add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 10)
	top_bar.add_child(top_hbox)

	_stats_label = Label.new()
	_stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_label.text = "Credits: 2500 | Power: +90 | FPS: 60"
	top_hbox.add_child(_stats_label)

	_map_btn = _make_btn("Map: Frontier")
	_map_btn.pressed.connect(func() -> void: map_cycle_requested.emit())
	top_hbox.add_child(_map_btn)

	_grid_btn = _make_btn("Grid")
	_grid_btn.pressed.connect(func() -> void: grid_overlay_toggled.emit())
	top_hbox.add_child(_grid_btn)

	_hz_btn = _make_btn("Sim: 30 Hz")
	_hz_btn.pressed.connect(func() -> void:
		var gm: Node = Services.game_manager(self)
		if gm != null:
			gm.call("cycle_sim_hz")
		sim.reset_benchmark()
	)
	top_hbox.add_child(_hz_btn)

	_speed_btn = _make_btn("1.0x")
	_speed_btn.pressed.connect(func() -> void:
		var gm: Node = Services.game_manager(self)
		if gm != null:
			gm.call("cycle_speed")
	)
	top_hbox.add_child(_speed_btn)

	_pause_btn = _make_btn("Pause")
	_pause_btn.pressed.connect(func() -> void:
		var gm: Node = Services.game_manager(self)
		if gm != null:
			gm.call("toggle_pause")
	)
	top_hbox.add_child(_pause_btn)

	# Bottom-left minimap container
	minimap = MinimapView.new()
	minimap.custom_minimum_size = Vector2(156, 156)
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.offset_left = 14
	minimap.offset_top = -170
	minimap.offset_right = 170
	minimap.offset_bottom = -14
	minimap.setup(world, units, buildings, camera)
	root.add_child(minimap)

	# Bottom-right command bar (Android touch target >= 44px)
	var cmd_bar := HBoxContainer.new()
	cmd_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cmd_bar.offset_left = -560
	cmd_bar.offset_top = -62
	cmd_bar.offset_right = -14
	cmd_bar.offset_bottom = -14
	cmd_bar.alignment = BoxContainer.ALIGNMENT_END
	cmd_bar.add_theme_constant_override("separation", 8)
	root.add_child(cmd_bar)

	_sel_label = Label.new()
	_sel_label.text = "Sel: 0"
	_sel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cmd_bar.add_child(_sel_label)

	_mode_btn = _make_btn("Mode: Select")
	_mode_btn.pressed.connect(func() -> void:
		var next_mode: String = "pan" if input_ctrl.touch_mode == "select" else "select"
		input_ctrl.set_touch_mode(next_mode)
		_mode_btn.text = "Mode: Pan" if next_mode == "pan" else "Mode: Select"
	)
	cmd_bar.add_child(_mode_btn)

	_atk_move_btn = _make_btn("Attack-Move")
	_atk_move_btn.pressed.connect(func() -> void: selection.arm_attack_move())
	cmd_bar.add_child(_atk_move_btn)

	var guard_btn: Button = _make_btn("Guard")
	guard_btn.pressed.connect(func() -> void: selection.command_guard())
	cmd_bar.add_child(guard_btn)

	var stop_btn: Button = _make_btn("Stop")
	stop_btn.pressed.connect(func() -> void: selection.command_stop())
	cmd_bar.add_child(stop_btn)

	var bench_btn: Button = _make_btn("+10 Units")
	bench_btn.pressed.connect(func() -> void: spawn_stress_requested.emit())
	cmd_bar.add_child(bench_btn)

	# Victory / Defeat banner
	_outcome_panel = PanelContainer.new()
	_outcome_panel.visible = false
	_outcome_panel.set_anchors_preset(Control.PRESET_CENTER)
	_outcome_panel.offset_left = -190
	_outcome_panel.offset_top = -74
	_outcome_panel.offset_right = 190
	_outcome_panel.offset_bottom = 74
	root.add_child(_outcome_panel)

	var ovbox := VBoxContainer.new()
	ovbox.alignment = BoxContainer.ALIGNMENT_CENTER
	ovbox.add_theme_constant_override("separation", 12)
	_outcome_panel.add_child(ovbox)

	_outcome_label = Label.new()
	_outcome_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ovbox.add_child(_outcome_label)

	var restart_btn: Button = _make_btn("Restart Skirmish")
	restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	ovbox.add_child(restart_btn)


func _make_btn(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 44)
	btn.focus_mode = Control.FOCUS_NONE
	return btn


func _process(_delta: float) -> void:
	if sim == null or units == null or buildings == null:
		return
	var gm: Node = Services.game_manager(self)
	if gm == null:
		return
	var player_f: String = str(gm.get("player_faction"))
	var enemy_f: String = str(gm.get("enemy_faction"))
	var pwr: Dictionary = buildings.get_power_balance(player_f)
	var net_pwr: int = int(pwr["net"])
	var p_units: int = units.count_alive(player_f)
	var e_units: int = units.count_alive(enemy_f)
	var credits_val: int = int(gm.get("credits"))
	var hz_val: int = int(gm.get("sim_hz"))
	var spd_val: float = float(gm.get("game_speed"))
	var cur_state: int = int(gm.get("state"))

	var chunk_txt: String = ""
	if renderer != null:
		var rstats: Dictionary = renderer.get_render_stats()
		chunk_txt = " | Chunks %d/%d" % [
			int(rstats.get("visible_chunks", 0)),
			int(rstats.get("total_chunks", 0)),
		]
		_grid_btn.text = "Grid*" if bool(rstats.get("grid_overlay", false)) else "Grid"
	if world != null:
		_map_btn.text = "Map: %s" % world.current_map_title.get_slice(" ", 0)

	_stats_label.text = (
		"Credits %d | Pwr %+d | %d vs %d | FPS %d | %.2f ms%s"
		% [
			credits_val,
			net_pwr,
			p_units,
			e_units,
			Engine.get_frames_per_second(),
			sim.last_tick_ms,
			chunk_txt,
		]
	)
	_hz_btn.text = "Sim: %d Hz" % hz_val
	_speed_btn.text = "%.1fx" % spd_val
	_pause_btn.text = "Resume" if cur_state == GameManagerScript.GameState.PAUSED else "Pause"
	_sel_label.text = "Sel: %d" % units.get_selected_ids().size()
	_atk_move_btn.text = "Attack-Move*" if selection.attack_move_armed else "Attack-Move"

	if cur_state == GameManagerScript.GameState.VICTORY:
		_outcome_panel.visible = true
		_outcome_label.text = "Victory — Iron Pact Forces Eliminated"
	elif cur_state == GameManagerScript.GameState.DEFEAT:
		_outcome_panel.visible = true
		_outcome_label.text = "Defeat — Aegis Command Lost"
	else:
		_outcome_panel.visible = false
