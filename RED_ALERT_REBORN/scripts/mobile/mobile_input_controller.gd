class_name MobileInputController
extends Control
## Unified Android touchscreen + desktop mouse input controller.
## - Single tap: select unit or issue contextual move/attack order
## - Double tap: select visible friendly units of same type
## - Drag marquee: multi-unit box selection (when mode == "select")
## - One-finger pan mode (when mode == "pan")
## - Two-finger drag & pinch-to-zoom on Android touchscreens

var camera: CameraManager
var selection: SelectionManager

var touch_mode: String = "select" # select | pan
var _touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _prev_two_finger_center: Vector2 = Vector2.ZERO
var _drag_origin: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _last_tap_time_ms: int = 0
var _last_tap_pos: Vector2 = Vector2.ZERO


func setup(p_camera: CameraManager, p_selection: SelectionManager) -> void:
	camera = p_camera
	selection = p_selection
	mouse_filter = Control.MOUSE_FILTER_PASS


func set_touch_mode(mode: String) -> void:
	touch_mode = mode


func _gui_input(event: InputEvent) -> void:
	if camera == null or selection == null:
		return

	if event is InputEventScreenTouch:
		_handle_touch(event)
		accept_event()
	elif event is InputEventScreenDrag:
		_handle_touch_drag(event)
		accept_event()
	elif event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)


func _draw() -> void:
	if selection != null and selection.marquee_active:
		var m_size: Vector2 = selection.marquee_end_screen - selection.marquee_start_screen
		var rect := Rect2(selection.marquee_start_screen, m_size).abs()
		draw_rect(rect, Color(0.28, 0.78, 0.98, 0.16), true)
		draw_rect(rect, Color(0.35, 0.85, 1.0, 0.92), false, 2.0)


func _handle_touch(ev: InputEventScreenTouch) -> void:
	if ev.pressed:
		_touches[ev.index] = ev.position
		if _touches.size() == 1:
			_drag_origin = ev.position
			_dragging = false
			if touch_mode == "select":
				selection.marquee_start_screen = ev.position
				selection.marquee_end_screen = ev.position
		elif _touches.size() == 2:
			selection.marquee_active = false
			var pts: Array = _touches.values()
			_prev_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			_prev_two_finger_center = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
			queue_redraw()
	else:
		var was_single: bool = _touches.size() == 1
		_touches.erase(ev.index)
		if was_single:
			if selection.marquee_active:
				selection.finish_marquee(get_viewport(), camera)
				queue_redraw()
			elif not _dragging:
				_dispatch_tap(ev.position)


func _handle_touch_drag(ev: InputEventScreenDrag) -> void:
	_touches[ev.index] = ev.position
	if _touches.size() >= 2:
		var pts: Array = _touches.values()
		var center: Vector2 = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
		var dist: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		camera.pan_by_screen_delta(center - _prev_two_finger_center)
		if _prev_pinch_dist > 10.0:
			camera.zoom_by_factor(dist / _prev_pinch_dist)
		_prev_two_finger_center = center
		_prev_pinch_dist = dist
		return

	if ev.position.distance_to(_drag_origin) > 12.0:
		_dragging = true
	if _dragging:
		if touch_mode == "pan":
			camera.pan_by_screen_delta(ev.relative)
		else:
			selection.marquee_active = true
			selection.marquee_end_screen = ev.position
			queue_redraw()


func _handle_mouse_button(ev: InputEventMouseButton) -> void:
	if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
		camera.zoom_by_factor(1.12)
		return
	if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
		camera.zoom_by_factor(0.89)
		return
	if ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_drag_origin = ev.position
			_dragging = false
			if touch_mode == "select":
				selection.marquee_start_screen = ev.position
				selection.marquee_end_screen = ev.position
		else:
			if selection.marquee_active:
				selection.finish_marquee(get_viewport(), camera)
				queue_redraw()
			elif not _dragging:
				_dispatch_tap(ev.position)


func _handle_mouse_motion(ev: InputEventMouseMotion) -> void:
	if ev.button_mask & MOUSE_BUTTON_MASK_MIDDLE or ev.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		camera.pan_by_screen_delta(ev.relative)
		return
	if ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if ev.position.distance_to(_drag_origin) > 10.0:
			_dragging = true
		if _dragging:
			if touch_mode == "pan":
				camera.pan_by_screen_delta(ev.relative)
			else:
				selection.marquee_active = true
				selection.marquee_end_screen = ev.position
				queue_redraw()


func _dispatch_tap(screen_pos: Vector2) -> void:
	var now_ms: int = Time.get_ticks_msec()
	var dt_ms: int = now_ms - _last_tap_time_ms
	var dist_px: float = screen_pos.distance_to(_last_tap_pos)
	var is_double: bool = dt_ms < 340 and dist_px < 38.0
	_last_tap_time_ms = now_ms
	_last_tap_pos = screen_pos
	var world_iso: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	selection.handle_tap(world_iso, is_double, camera)
