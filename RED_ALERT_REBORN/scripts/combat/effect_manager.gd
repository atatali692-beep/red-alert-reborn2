class_name EffectManager
extends Node
## Pooled visual effects manager for muzzle flashes, sparks, explosions, shockwaves,
## smoke puffs, move/attack feedback rings, and ground craters.

const MAX_EFFECTS: int = 192
const MAX_CRATERS: int = 48

var _effects: Array[Dictionary] = []
var _craters: Array[Dictionary] = []
var _next_crater_idx: int = 0


func _ready() -> void:
	_effects.clear()
	for i in range(MAX_EFFECTS):
		_effects.append({
			"active": false,
			"kind": "explosion",
			"pos": Vector2.ZERO,
			"age": 0.0,
			"lifetime": 0.5,
			"scale": 1.0,
			"color": Color.ORANGE,
		})
	_craters.clear()


func clear() -> void:
	for e in _effects:
		e["active"] = false
	_craters.clear()
	_next_crater_idx = 0


func get_effects() -> Array[Dictionary]:
	return _effects


func get_craters() -> Array[Dictionary]:
	return _craters


func spawn_muzzle_flash(pos: Vector2, color: Color) -> void:
	_spawn("muzzle", pos, 0.11, 0.65, color)


func spawn_spark(pos: Vector2, color: Color) -> void:
	_spawn("spark", pos, 0.18, 0.45, color)


func spawn_explosion(pos: Vector2, scale: float, tint: Color = Color(1.0, 0.52, 0.12)) -> void:
	_spawn("explosion", pos, 0.52, scale, tint)
	_spawn("shockwave", pos, 0.42, scale * 1.35, Color(1.0, 0.85, 0.5))
	_spawn("smoke", pos + Vector2(0.0, -0.15), 1.15, scale * 1.1, Color(0.18, 0.18, 0.2))


func spawn_crater(pos: Vector2, scale: float) -> void:
	var crater := {"pos": pos, "scale": scale}
	if _craters.size() < MAX_CRATERS:
		_craters.append(crater)
	else:
		_craters[_next_crater_idx] = crater
		_next_crater_idx = (_next_crater_idx + 1) % MAX_CRATERS


func spawn_command_ring(pos: Vector2, is_attack: bool) -> void:
	var col: Color = Color(0.95, 0.28, 0.24) if is_attack else Color(0.32, 0.82, 0.98)
	_spawn("order_ring", pos, 0.55, 1.0, col)


func step(dt: float) -> void:
	for e in _effects:
		if not bool(e["active"]):
			continue
		e["age"] = float(e["age"]) + dt
		if float(e["age"]) >= float(e["lifetime"]):
			e["active"] = false


func _spawn(kind: String, pos: Vector2, lifetime: float, scale: float, color: Color) -> void:
	for e in _effects:
		if bool(e["active"]):
			continue
		e["active"] = true
		e["kind"] = kind
		e["pos"] = pos
		e["age"] = 0.0
		e["lifetime"] = lifetime
		e["scale"] = scale
		e["color"] = color
		return
