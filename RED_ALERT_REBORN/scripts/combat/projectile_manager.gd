class_name ProjectileManager
extends Node
## Lightweight pooled projectile simulation resolving direct hits and warhead
## splash damage via DataRegistry Verses armor multipliers.

const MAX_PROJECTILES: int = 256

var _pool: Array[Dictionary] = []


func _ready() -> void:
	_pool.clear()
	for i in range(MAX_PROJECTILES):
		_pool.append({
			"active": false,
			"pos": Vector2.ZERO,
			"start_pos": Vector2.ZERO,
			"target_pos": Vector2.ZERO,
			"target_kind": "",
			"target_id": -1,
			"faction": "",
			"weapon_id": "",
			"warhead_id": "",
			"projectile_type": "shell",
			"speed": 12.0,
			"color": Color.WHITE,
			"age": 0.0,
			"flight_time": 0.5,
		})


func clear() -> void:
	for p in _pool:
		p["active"] = false


func get_pool() -> Array[Dictionary]:
	return _pool


func spawn(
	start_pos: Vector2,
	target_pos: Vector2,
	target_kind: String,
	target_id: int,
	faction: String,
	weapon: Dictionary
) -> void:
	for p in _pool:
		if bool(p["active"]):
			continue
		var spd: float = maxf(4.0, float(weapon.get("projectile_speed", 12.0)))
		var dist: float = start_pos.distance_to(target_pos)
		p["active"] = true
		p["start_pos"] = start_pos
		p["pos"] = start_pos
		p["target_pos"] = target_pos
		p["target_kind"] = target_kind
		p["target_id"] = target_id
		p["faction"] = faction
		p["weapon_id"] = str(weapon.get("id", ""))
		p["warhead_id"] = str(weapon.get("warhead_id", ""))
		p["projectile_type"] = str(weapon.get("projectile_type", "shell"))
		p["speed"] = spd
		p["color"] = Color(str(weapon.get("muzzle_color", "#FBBF24")))
		p["age"] = 0.0
		p["flight_time"] = maxf(0.06, dist / spd)
		return


func step(
	dt: float,
	units: UnitManager,
	buildings: BuildingManager,
	effects: EffectManager
) -> void:
	for p in _pool:
		if not bool(p["active"]):
			continue
		p["age"] = float(p["age"]) + dt
		var t: float = clampf(float(p["age"]) / float(p["flight_time"]), 0.0, 1.0)
		p["pos"] = (p["start_pos"] as Vector2).lerp(p["target_pos"], t)
		if t >= 1.0:
			_detonate(p, units, buildings, effects)
			p["active"] = false


func _detonate(
	p: Dictionary,
	units: UnitManager,
	buildings: BuildingManager,
	effects: EffectManager
) -> void:
	var reg: Node = Services.data_registry(self)
	if reg == null:
		return
	var impact_pos: Vector2 = p["target_pos"]
	var weapon_id: String = str(p["weapon_id"])
	var warhead: Dictionary = reg.call("get_warhead", str(p["warhead_id"]))
	var splash: float = float(warhead.get("splash_radius", 0.0))
	var ptype: String = str(p["projectile_type"])
	var attacker_faction: String = str(p["faction"])

	if ptype == "tracer":
		effects.spawn_spark(impact_pos, p["color"])
	else:
		effects.spawn_explosion(impact_pos, 0.55 if ptype == "rail_bolt" else 0.9, p["color"])

	if splash > 0.05:
		for u in units.get_all_units():
			if not u["alive"] or str(u["faction"]) == attacker_faction:
				continue
			var d: float = impact_pos.distance_to(u["pos"])
			if d <= splash + float(u["radius"]):
				var ratio_u: float = d / maxf(0.2, splash)
				var u_armor: String = str(u["armor"])
				var dmg: float = float(
					reg.call("compute_damage", weapon_id, u_armor, ratio_u)
				)
				units.apply_damage(int(u["id"]), dmg)
		for b in buildings.get_all_buildings():
			if not b["alive"] or str(b["faction"]) == attacker_faction:
				continue
			var db: float = impact_pos.distance_to(b["pos"])
			if db <= splash + 1.2:
				var falloff_b: float = db / maxf(0.4, splash + 1.0)
				var b_armor: String = str(b["armor"])
				var dmg_b: float = float(
					reg.call("compute_damage", weapon_id, b_armor, falloff_b)
				)
				buildings.apply_damage(int(b["id"]), dmg_b)
	else:
		var t_kind: String = str(p["target_kind"])
		var t_id: int = int(p["target_id"])
		if t_kind == "unit":
			var tu: Dictionary = units.get_unit(t_id)
			if not tu.is_empty() and tu["alive"]:
				var tu_armor: String = str(tu["armor"])
				var dmg_u: float = float(
					reg.call("compute_damage", weapon_id, tu_armor, 0.0)
				)
				units.apply_damage(t_id, dmg_u)
		elif t_kind == "building":
			var tb: Dictionary = buildings.get_building(t_id)
			if not tb.is_empty() and tb["alive"]:
				var tb_armor: String = str(tb["armor"])
				var dmg_bd: float = float(
					reg.call("compute_damage", weapon_id, tb_armor, 0.0)
				)
				buildings.apply_damage(t_id, dmg_bd)
