class_name CameraManager
extends Camera2D
## Smooth isometric camera with clamped bounds, two-finger/keyboard pan, pinch zoom,
## and minimap jump support.

const MIN_ZOOM: float = 0.45
const MAX_ZOOM: float = 1.65

var _target_zoom: float = 0.78
var _min_bound := Vector2(-2100.0, -120.0)
var _max_bound := Vector2(2100.0, 2150.0)


func _ready() -> void:
	zoom = Vector2(_target_zoom, _target_zoom)
	position_smoothing_enabled = false


func focus_world_iso(iso_pos: Vector2) -> void:
	position = _clamp_pos(iso_pos)


func pan_by_screen_delta(screen_delta: Vector2) -> void:
	position = _clamp_pos(position - screen_delta / zoom)


func zoom_by_factor(factor: float) -> void:
	_target_zoom = clampf(_target_zoom * factor, MIN_ZOOM, MAX_ZOOM)


func _process(delta: float) -> void:
	# Desktop keyboard pan convenience while testing in editor
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if dir.length_squared() > 0.0:
		position = _clamp_pos(position + dir.normalized() * 680.0 * delta / zoom.x)

	var next_z: float = lerpf(zoom.x, _target_zoom, clampf(delta * 10.0, 0.0, 1.0))
	zoom = Vector2(next_z, next_z)


func _clamp_pos(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, _min_bound.x, _max_bound.x), clampf(p.y, _min_bound.y, _max_bound.y))
