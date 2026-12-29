class_name HudController
extends CanvasLayer
## Android-first landscape HUD built cleanly in code for zero broken scene references.
## Displays Credits, Power, Unit Count, Sim Hz Benchmark switch (20 / 30 / 60 Hz),
## Select/Pan mode toggle, Order buttons, Minimap, and Victory/Defeat banner.

signal restart_requested
signal spawn_stress_requested
signal map_cycle_requested
signal grid_overlay_toggled
signal fog_toggled

const GameManagerScript = preload("res://scripts/core/game_manager.gd")

var sim: SimulationManager
var units: UnitManager
var buildings: BuildingManager
var selection: SelectionManager
var input_ctrl: MobileInputController
var world: WorldManager
var renderer: IsometricRenderer
var minimap: MinimapView
var resources: ResourceManager
var production: ProductionManager

var camera_ref: CameraManager
var _stats_label: Label
var _sel_label: Label
var _map_btn: Button
var _grid_btn: Button
var _fog_btn: Button
var _build_toggle_btn: Button
var fog_ref: FogManager
var _hz_btn: Button
var _mode_btn: Button
var _speed_btn: Button
var _pause_btn: Button
var _atk_move_btn: Button
var _queue_btn: Button
var _grp_set_btn: Button
var _repair_btn: Button
var _sell_btn: Button
var _grp_btns: Array[Button] = []
var _sidebar_wrapper: HBoxContainer
var _power_bar: Control
var _sidebar_panel: PanelContainer
var _sidebar_open: bool = true
var _active_tab: String = "building"
var _tab_btns: Dictionary = {}
var _prod_list: VBoxContainer
var _prod_status_lbl: Label
var _prod_progress_bar: ProgressBar
var _prod_cancel_btn: Button
var _prod_item_btns: Array[Dictionary] = []
var _last_built_tab: String = ""
var _outcome_panel: PanelContainer
var _outcome_label: Label


func set_economy(p_resources: ResourceManager, p_production: ProductionManager) -> void:
	resources = p_resources
	production = p_production
	_rebuild_production_items()


func set_fog(p_fog: FogManager) -> void:
	fog_ref = p_fog
	if minimap != null:
		minimap.set_fog(p_fog)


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
	camera_ref = p_camera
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

	_fog_btn = _make_btn("Fog*")
	_fog_btn.pressed.connect(func() -> void: fog_toggled.emit())
	top_hbox.add_child(_fog_btn)

	_build_toggle_btn = _make_btn("Build")
	_build_toggle_btn.pressed.connect(func() -> void:
		_sidebar_open = not _sidebar_open
		_sidebar_wrapper.visible = _sidebar_open
	)
	top_hbox.add_child(_build_toggle_btn)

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

	# Bottom-right tactical command deck (Android touch targets >= 44px)
	var cmd_deck := VBoxContainer.new()
	cmd_deck.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cmd_deck.offset_left = -610
	cmd_deck.offset_top = -108
	cmd_deck.offset_right = -14
	cmd_deck.offset_bottom = -14
	cmd_deck.alignment = BoxContainer.ALIGNMENT_END
	cmd_deck.add_theme_constant_override("separation", 6)
	root.add_child(cmd_deck)

	var grp_row := HBoxContainer.new()
	grp_row.alignment = BoxContainer.ALIGNMENT_END
	grp_row.add_theme_constant_override("separation", 8)
	cmd_deck.add_child(grp_row)

	_sel_label = Label.new()
	_sel_label.text = "Sel: 0"
	_sel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grp_row.add_child(_sel_label)

	_grp_set_btn = _make_btn("Set")
	_grp_set_btn.pressed.connect(func() -> void: selection.toggle_group_assign_mode())
	grp_row.add_child(_grp_set_btn)

	_grp_btns.clear()
	for slot in range(1, 4):
		var g_btn: Button = _make_btn("G%d" % slot)
		g_btn.pressed.connect(func() -> void:
			selection.handle_control_group_button(slot, camera_ref)
		)
		grp_row.add_child(g_btn)
		_grp_btns.append(g_btn)

	_queue_btn = _make_btn("Queue")
	_queue_btn.pressed.connect(func() -> void: selection.toggle_queue_mode())
	grp_row.add_child(_queue_btn)

	_repair_btn = _make_btn("Repair")
	_repair_btn.visible = false
	_repair_btn.pressed.connect(func() -> void: selection.command_repair_building())
	grp_row.add_child(_repair_btn)

	_sell_btn = _make_btn("Sell")
	_sell_btn.visible = false
	_sell_btn.pressed.connect(func() -> void: selection.command_sell_building())
	grp_row.add_child(_sell_btn)

	# Collapsible RA2-style 4-tab Production Sidebar + vertical Power Meter
	_sidebar_wrapper = HBoxContainer.new()
	_sidebar_wrapper.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_sidebar_wrapper.offset_left = -256
	_sidebar_wrapper.offset_top = 66
	_sidebar_wrapper.offset_right = -12
	_sidebar_wrapper.offset_bottom = 472
	_sidebar_wrapper.add_theme_constant_override("separation", 6)
	root.add_child(_sidebar_wrapper)

	_power_bar = Control.new()
	_power_bar.custom_minimum_size = Vector2(18, 0)
	_power_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_power_bar.draw.connect(_draw_power_meter)
	_sidebar_wrapper.add_child(_power_bar)

	_sidebar_panel = PanelContainer.new()
	_sidebar_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sidebar_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sidebar_wrapper.add_child(_sidebar_panel)

	var sb_vbox := VBoxContainer.new()
	sb_vbox.add_theme_constant_override("separation", 6)
	_sidebar_panel.add_child(sb_vbox)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 3)
	sb_vbox.add_child(tab_row)

	var tab_specs: Array[Array] = [
		["building", "Bld"],
		["defense", "Def"],
		["infantry", "Inf"],
		["vehicle", "Veh"],
	]
	for spec in tab_specs:
		var t_key: String = str(spec[0])
		var t_btn: Button = _make_btn(str(spec[1]))
		t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_btn.pressed.connect(func() -> void:
			_active_tab = t_key
			_rebuild_production_items()
		)
		tab_row.add_child(t_btn)
		_tab_btns[t_key] = t_btn

	_prod_status_lbl = Label.new()
	_prod_status_lbl.text = "Queue: Idle"
	_prod_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sb_vbox.add_child(_prod_status_lbl)

	_prod_progress_bar = ProgressBar.new()
	_prod_progress_bar.min_value = 0.0
	_prod_progress_bar.max_value = 100.0
	_prod_progress_bar.value = 0.0
	_prod_progress_bar.show_percentage = false
	_prod_progress_bar.custom_minimum_size = Vector2(0, 12)
	sb_vbox.add_child(_prod_progress_bar)

	_prod_list = VBoxContainer.new()
	_prod_list.add_theme_constant_override("separation", 6)
	_prod_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sb_vbox.add_child(_prod_list)

	_prod_cancel_btn = _make_btn("Cancel")
	_prod_cancel_btn.pressed.connect(func() -> void:
		if production == null or resources == null:
			return
		var p_f: String = Services.player_faction(self)
		var is_struct: bool = _active_tab == "building" or _active_tab == "defense"
		if is_struct and not production.get_ready_for_tab(p_f, _active_tab).is_empty():
			selection.cancel_placement()
		else:
			production.cancel_item(_active_tab, p_f, resources)
	)
	sb_vbox.add_child(_prod_cancel_btn)

	var cmd_bar := HBoxContainer.new()
	cmd_bar.alignment = BoxContainer.ALIGNMENT_END
	cmd_bar.add_theme_constant_override("separation", 8)
	cmd_deck.add_child(cmd_bar)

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

	var scatter_btn: Button = _make_btn("Scatter")
	scatter_btn.pressed.connect(func() -> void: selection.command_scatter())
	cmd_bar.add_child(scatter_btn)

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


func _rebuild_production_items() -> void:
	if _prod_list == null or production == null:
		return
	for child in _prod_list.get_children():
		child.queue_free()
	_prod_item_btns.clear()
	_last_built_tab = _active_tab
	var player_f: String = Services.player_faction(self)
	var items: Array[Dictionary] = production.get_available_items(_active_tab, player_f)
	for def in items:
		var item_id: String = str(def["id"])
		var s_name: String = str(def.get("short_name", item_id))
		var cost_v: int = int(def.get("cost", 0))
		var btn: Button = _make_btn("%s $%d" % [s_name, cost_v])
		btn.pressed.connect(func() -> void: _on_prod_item_pressed(item_id))
		_prod_list.add_child(btn)
		_prod_item_btns.append({
			"id": item_id,
			"short_name": s_name,
			"cost": cost_v,
			"btn": btn,
		})


func _on_prod_item_pressed(item_id: String) -> void:
	if production == null:
		return
	var player_f: String = Services.player_faction(self)
	var is_struct: bool = _active_tab == "building" or _active_tab == "defense"
	if is_struct and production.get_ready_for_tab(player_f, _active_tab) == item_id:
		selection.arm_building_placement(item_id, _active_tab)
		return
	production.queue_item(_active_tab, item_id, player_f, buildings)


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
	if fog_ref != null and _fog_btn != null:
		_fog_btn.text = "Fog*" if fog_ref.enabled else "Fog"
	if world != null:
		_map_btn.text = "Map: %s" % world.current_map_title.get_slice(" ", 0)

	var pwr_tag: String = " LOW!" if bool(pwr["low_power"]) else ""
	var inc_txt: String = ""
	if resources != null:
		inc_txt = " (+%d/m)" % resources.get_income_per_minute(player_f)

	_stats_label.text = (
		"Cr %d%s | Pwr %+d%s | %d vs %d | %d FPS | %.2f ms%s"
		% [
			credits_val,
			inc_txt,
			net_pwr,
			pwr_tag,
			p_units,
			e_units,
			Engine.get_frames_per_second(),
			sim.last_tick_ms,
			chunk_txt,
		]
	)
	_build_toggle_btn.text = "Build*" if _sidebar_open else "Build"
	_hz_btn.text = "Sim: %d Hz" % hz_val
	_speed_btn.text = "%.1fx" % spd_val
	_pause_btn.text = "Resume" if cur_state == GameManagerScript.GameState.PAUSED else "Pause"
	var summary: Dictionary = units.get_selected_summary()
	var s_tot: int = int(summary["total"])
	var s_veh: int = int(summary["vehicles"])
	var s_inf: int = int(summary["infantry"])
	var s_vet: int = int(summary["veterans"]) + int(summary["elites"])
	if s_tot == 0:
		_sel_label.text = "Sel: 0"
	elif s_vet > 0:
		_sel_label.text = "Sel: %d (%dV/%dI, %d*)" % [s_tot, s_veh, s_inf, s_vet]
	else:
		_sel_label.text = "Sel: %d (%dV/%dI)" % [s_tot, s_veh, s_inf]

	var sel_b: Dictionary = buildings.get_selected_building()
	var show_b_ops: bool = not sel_b.is_empty() and str(sel_b["faction"]) == player_f
	_repair_btn.visible = show_b_ops
	_sell_btn.visible = show_b_ops
	if show_b_ops:
		_repair_btn.text = "Repair*" if bool(sel_b["repairing"]) else "Repair"

	_atk_move_btn.text = "Attack-Move*" if selection.attack_move_armed else "Attack-Move"
	_queue_btn.text = "Queue*" if selection.queue_mode else "Queue"
	_grp_set_btn.text = "Set*" if selection.group_assign_mode else "Set"
	for i in range(_grp_btns.size()):
		var cnt: int = selection.get_control_group_count(i + 1)
		_grp_btns[i].text = "G%d:%d" % [i + 1, cnt] if cnt > 0 else "G%d" % (i + 1)
	_refresh_production_sidebar(player_f)

	if cur_state == GameManagerScript.GameState.VICTORY:
		_outcome_panel.visible = true
		_outcome_label.text = "Victory — Iron Pact Forces Eliminated"
	elif cur_state == GameManagerScript.GameState.DEFEAT:
		_outcome_panel.visible = true
		_outcome_label.text = "Defeat — Aegis Command Lost"
	else:
		_outcome_panel.visible = false


func _refresh_production_sidebar(player_f: String) -> void:
	if production == null or _sidebar_wrapper == null or not _sidebar_wrapper.visible:
		return
	if _power_bar != null:
		_power_bar.queue_redraw()
	if _last_built_tab != _active_tab:
		_rebuild_production_items()
	for tk in _tab_btns.keys():
		var tb: Button = _tab_btns[tk]
		var lbl: String = _tab_short_label(str(tk))
		tb.text = "%s*" % lbl if str(tk) == _active_tab else lbl

	var is_struct: bool = _active_tab == "building" or _active_tab == "defense"
	var ready_id: String = production.get_ready_for_tab(player_f, _active_tab) if is_struct else ""
	var active: Dictionary = production.get_active_entry(player_f, _active_tab)
	if is_struct and not ready_id.is_empty():
		_prod_status_lbl.text = "READY: Tap map"
		if _prod_progress_bar != null:
			_prod_progress_bar.value = 100.0
			_prod_progress_bar.modulate = Color(0.32, 0.95, 0.56)
	elif active.is_empty():
		_prod_status_lbl.text = "Queue: Idle"
		if _prod_progress_bar != null:
			_prod_progress_bar.value = 0.0
			_prod_progress_bar.modulate = Color(0.55, 0.65, 0.78)
	else:
		var pct_f: float = float(active["progress"]) * 100.0
		var pct: int = int(round(pct_f))
		var stalled: bool = bool(active["stalled"])
		var hold: String = " (No Cr)" if stalled else ""
		_prod_status_lbl.text = "%d%%%s" % [pct, hold]
		if _prod_progress_bar != null:
			_prod_progress_bar.value = clampf(pct_f, 0.0, 100.0)
			_prod_progress_bar.modulate = (
				Color(0.98, 0.72, 0.18) if stalled else Color(0.28, 0.85, 1.0)
			)

	for entry in _prod_item_btns:
		var item_id: String = str(entry["id"])
		var s_name: String = str(entry["short_name"])
		var cost_v: int = int(entry["cost"])
		var btn: Button = entry["btn"]
		var q_cnt: int = production.get_queue_count(player_f, _active_tab, item_id)
		var is_ready: bool = is_struct and ready_id == item_id
		var can_q: bool = production.can_queue_item(_active_tab, item_id, player_f, buildings)
		if is_ready:
			btn.text = "%s [PLACE]" % s_name
			btn.disabled = false
		elif q_cnt > 0:
			btn.text = "%s $%d (x%d)" % [s_name, cost_v, q_cnt]
			btn.disabled = false
		else:
			btn.text = "%s $%d" % [s_name, cost_v]
			btn.disabled = not can_q


func _tab_short_label(tab_key: String) -> String:
	if tab_key == "building":
		return "Bld"
	if tab_key == "defense":
		return "Def"
	if tab_key == "infantry":
		return "Inf"
	return "Veh"


func _draw_power_meter() -> void:
	if _power_bar == null or buildings == null:
		return
	var sz: Vector2 = _power_bar.size
	_power_bar.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.07, 0.09, 0.12, 0.94))
	_power_bar.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.32, 0.40, 0.48), false, 1.2)
	var player_f: String = Services.player_faction(self)
	var pwr: Dictionary = buildings.get_power_balance(player_f)
	var produced: float = float(pwr["produced"])
	var drained: float = float(pwr["drained"])
	var net_pwr: int = int(pwr["net"])
	var low_pwr: bool = bool(pwr["low_power"])
	var max_scale: float = maxf(240.0, maxf(produced, drained) * 1.15)
	var segs: int = 12
	var gap: float = 3.0
	var pad: float = 4.0
	var usable_h: float = maxf(20.0, sz.y - pad * 2.0)
	var seg_h: float = (usable_h - gap * float(segs - 1)) / float(segs)
	var prod_segs: int = clampi(int(ceil(produced / max_scale * float(segs))), 0, segs)
	var drain_ratio: float = clampf(drained / max_scale, 0.0, 1.0)
	var fill_col := Color(0.18, 0.86, 0.44)
	if low_pwr:
		fill_col = Color(0.95, 0.24, 0.22)
	elif net_pwr <= 40:
		fill_col = Color(0.96, 0.72, 0.16)
	for i in range(segs):
		var sy: float = sz.y - pad - seg_h - float(i) * (seg_h + gap)
		var r := Rect2(pad, sy, maxf(4.0, sz.x - pad * 2.0), seg_h)
		var lit: bool = i < prod_segs
		var col: Color = fill_col if lit else Color(0.16, 0.20, 0.24, 0.75)
		_power_bar.draw_rect(r, col)
	var marker_y: float = sz.y - pad - drain_ratio * usable_h
	_power_bar.draw_line(
		Vector2(1.0, marker_y),
		Vector2(sz.x - 1.0, marker_y),
		Color(1.0, 0.96, 0.82, 0.95),
		2.0
	)
