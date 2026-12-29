class_name ProjectileManager
extends Node
## Lightweight pooled projectile simulation resolving direct hits, SpatialHash2D
## splash damage via DataRegistry Verses armor multipliers, and kill XP awards.

const MAX_PROJECTILES: int = 256
const BUILDING_KILL_XP: int = 150

var _pool: Array[Dictionary] = []
var _splash_candidates: Array[int] = []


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
			"owner_unit_id": -1,
			"damage_mult": 1.0,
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
	weapon: Dictionary,
	p_owner_id: int = -1,
	p_damage_mult: float = 1.0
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
		p["owner_unit_id"] = p_owner_id
		p["damage_mult"] = maxf(0.1, p_damage_mult)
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
	effects: EffectManager,
	spatial_hash: SpatialHash2D = null
) -> void:
	for p in _pool:
		if not bool(p["active"]):
			continue
		p["age"] = float(p["age"]) + dt
		var t: float = clampf(float(p["age"]) / float(p["flight_time"]), 0.0, 1.0)
		p["pos"] = (p["start_pos"] as Vector2).lerp(p["target_pos"], t)
		if t >= 1.0:
			_detonate(p, units, buildings, effects, spatial_hash)
			p["active"] = false


func _detonate(
	p: Dictionary,
	units: UnitManager,
	buildings: BuildingManager,
	effects: EffectManager,
	spatial_hash: SpatialHash2D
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
	var owner_id: int = int(p["owner_unit_id"])
	var dmg_mult: float = float(p["damage_mult"])

	if ptype == "tracer":
		effects.spawn_spark(impact_pos, p["color"])
	else:
		var escale: float = 0.65 if ptype == "arc_lance" else (0.55 if ptype == "rail_bolt" else 0.9)
		effects.spawn_explosion(impact_pos, escale, p["color"])

	if splash > 0.05:
		_apply_splash_units(
			impact_pos, splash, weapon_id, attacker_faction, owner_id, dmg_mult, reg, units,
			spatial_hash
		)
		for b in buildings.get_all_buildings():
			if not b["alive"] or str(b["faction"]) == attacker_faction:
				continue
			var db: float = impact_pos.distance_to(b["pos"])
			if db <= splash + 1.2:
				var falloff_b: float = db / maxf(0.4, splash + 1.0)
				var b_armor: String = str(b["armor"])
				var dmg_b: float = float(
					reg.call("compute_damage", weapon_id, b_armor, falloff_b)
				) * dmg_mult
				if buildings.apply_damage(int(b["id"]), dmg_b) and owner_id > 0:
					units.award_xp(owner_id, BUILDING_KILL_XP)
	else:
		var t_kind: String = str(p["target_kind"])
		var t_id: int = int(p["target_id"])
		if t_kind == "unit":
			var tu: Dictionary = units.get_unit(t_id)
			if not tu.is_empty() and tu["alive"]:
				var tu_armor: String = str(tu["armor"])
				var dmg_u: float = float(
					reg.call("compute_damage", weapon_id, tu_armor, 0.0)
				) * dmg_mult
				if units.apply_damage(t_id, dmg_u) and owner_id > 0:
					units.award_xp(owner_id, int(tu.get("xp_value", 50)))
		elif t_kind == "building":
			var tb: Dictionary = buildings.get_building(t_id)
			if not tb.is_empty() and tb["alive"]:
				var tb_armor: String = str(tb["armor"])
				var dmg_bd: float = float(
					reg.call("compute_damage", weapon_id, tb_armor, 0.0)
				) * dmg_mult
				if buildings.apply_damage(t_id, dmg_bd) and owner_id > 0:
					units.award_xp(owner_id, BUILDING_KILL_XP)


func _apply_splash_units(
	impact_pos: Vector2,
	splash: float,
	weapon_id: String,
	attacker_faction: String,
	owner_id: int,
	dmg_mult: float,
	reg: Node,
	units: UnitManager,
	spatial_hash: SpatialHash2D
) -> void:
	if spatial_hash != null:
		spatial_hash.query_radius(impact_pos, splash + 0.65, _splash_candidates)
		for cid in _splash_candidates:
			var u: Dictionary = units.get_unit(cid)
			if u.is_empty() or not u["alive"] or str(u["faction"]) == attacker_faction:
				continue
			_damage_splash_target(u, impact_pos, splash, weapon_id, owner_id, dmg_mult, reg, units)
		return
	for u in units.get_all_units():
		if not u["alive"] or str(u["faction"]) == attacker_faction:
			continue
		_damage_splash_target(u, impact_pos, splash, weapon_id, owner_id, dmg_mult, reg, units)


func _damage_splash_target(
	u: Dictionary,
	impact_pos: Vector2,
	splash: float,
	weapon_id: String,
	owner_id: int,
	dmg_mult: float,
	reg: Node,
	units: UnitManager
) -> void:
	var d: float = impact_pos.distance_to(u["pos"])
	if d > splash + float(u["radius"]):
		return
	var ratio_u: float = d / maxf(0.2, splash)
	var u_armor: String = str(u["armor"])
	var dmg: float = float(reg.call("compute_damage", weapon_id, u_armor, ratio_u)) * dmg_mult
	if units.apply_damage(int(u["id"]), dmg) and owner_id > 0:
		units.award_xp(owner_id, int(u.get("xp_value", 50)))
