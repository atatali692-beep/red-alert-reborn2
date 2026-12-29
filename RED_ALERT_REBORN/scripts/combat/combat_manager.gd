class_name CombatManager
extends Node
## Manages staggered target acquisition via SpatialHash2D, turret tracking,
## elevation high-ground bonuses, multi-shot bursts, veterancy scaling, and firing.

const HIGH_GROUND_RANGE_MULT: float = 1.12
const HIGH_GROUND_DAMAGE_MULT: float = 1.12

var _scan_candidates: Array[int] = []


func step(
	dt: float,
	tick_index: int,
	units: UnitManager,
	buildings: BuildingManager,
	projectiles: ProjectileManager,
	effects: EffectManager,
	spatial_hash: SpatialHash2D,
	world_ref: WorldManager = null
) -> int:
	var total_checks: int = 0
	var all_units: Array[Dictionary] = units.get_all_units()
	var all_buildings: Array[Dictionary] = buildings.get_all_buildings()

	var w_ref: WorldManager = world_ref
	if w_ref == null and get_parent() != null:
		w_ref = get_parent().get_node_or_null("WorldManager") as WorldManager

	for b in all_buildings:
		if b["alive"]:
			b["hit_flash"] = maxf(0.0, float(b["hit_flash"]) - dt)

	var reg: Node = Services.data_registry(self)
	if reg == null:
		return 0

	total_checks += _step_defense_buildings(
		dt, tick_index, units, buildings, projectiles, effects, spatial_hash, reg
	)

	for u in all_units:
		if not u["alive"]:
			continue
		var weapon_id: String = str(u["weapon_id"])
		if weapon_id.is_empty():
			continue
		var weapon: Dictionary = reg.call("get_weapon", weapon_id)
		if weapon.is_empty():
			continue

		var uid: int = int(u["id"])
		var pos: Vector2 = u["pos"]
		var faction: String = str(u["faction"])
		var base_range: float = float(weapon.get("range", 5.0))
		var sight_w: float = float(u["sight_range"])
		var state: String = str(u["state"])
		var stance: String = str(u.get("stance", "guard"))

		# Validate current target
		var t_kind: String = str(u["target_kind"])
		var t_id: int = int(u["target_id"])
		var target_pos := Vector2.ZERO
		var target_valid: bool = false

		if not t_kind.is_empty() and t_id >= 0:
			if t_kind == "unit":
				var tu: Dictionary = units.get_unit(t_id)
				if not tu.is_empty() and tu["alive"] and str(tu["faction"]) != faction:
					target_pos = tu["pos"]
					target_valid = true
			elif t_kind == "building":
				var tb: Dictionary = buildings.get_building(t_id)
				if not tb.is_empty() and tb["alive"] and str(tb["faction"]) != faction:
					target_pos = tb["pos"]
					target_valid = true
			if not target_valid:
				u["target_kind"] = ""
				u["target_id"] = -1
				u["burst_remaining"] = 0
				if state == "attack":
					u["state"] = "guard"

		# Staggered auto-acquire scan (every 4 ticks per unit slice)
		if not target_valid and (state == "idle" or state == "guard" or state == "attack_move"):
			if (uid + tick_index) % 4 == 0:
				var best_d: float = sight_w * sight_w
				var checks: int = spatial_hash.query_radius(pos, sight_w, _scan_candidates)
				total_checks += checks
				for cid in _scan_candidates:
					if cid == uid:
						continue
					var cand: Dictionary = units.get_unit(cid)
					if cand.is_empty() or not cand["alive"] or str(cand["faction"]) == faction:
						continue
					var d2: float = pos.distance_squared_to(cand["pos"])
					if d2 < best_d:
						best_d = d2
						t_kind = "unit"
						t_id = cid
						target_pos = cand["pos"]
						target_valid = true
				# Fallback to visible enemy buildings if no enemy unit found
				if not target_valid:
					for b in all_buildings:
						if not b["alive"] or str(b["faction"]) == faction:
							continue
						var d2b: float = pos.distance_squared_to(b["pos"])
						if d2b < best_d:
							best_d = d2b
							t_kind = "building"
							t_id = int(b["id"])
							target_pos = b["pos"]
							target_valid = true
				if target_valid:
					u["target_kind"] = t_kind
					u["target_id"] = t_id

		if not target_valid:
			continue

		var high_ground: bool = false
		if w_ref != null:
			high_ground = (
				w_ref.get_elevation_at_world(pos) > w_ref.get_elevation_at_world(target_pos)
			)
		var range_w: float = base_range * (HIGH_GROUND_RANGE_MULT if high_ground else 1.0)

		var to_target: Vector2 = target_pos - pos
		var dist: float = to_target.length()
		var desired_angle: float = to_target.angle()
		var turn_spd: float = float(u["turn_rate"])
		if bool(u["has_turret"]):
			turn_spd = float(u["turret_turn_rate"])
		var diff: float = wrapf(desired_angle - float(u["turret_angle"]), -PI, PI)
		var max_step: float = turn_spd * dt
		if absf(diff) <= max_step:
			u["turret_angle"] = desired_angle
		else:
			u["turret_angle"] = float(u["turret_angle"]) + signf(diff) * max_step

		if not bool(u["has_turret"]):
			u["facing"] = u["turret_angle"]

		# Explicit attack order moves unit closer if outside weapon range (unless holding)
		if dist > range_w:
			u["burst_remaining"] = 0
			if state == "attack" and stance != "hold" and (u["path"] as PackedVector2Array).is_empty():
				var approach_dir: Vector2 = (pos - target_pos).normalized()
				var stand_off: Vector2 = target_pos + approach_dir * (range_w * 0.82)
				if w_ref != null:
					u["path"] = w_ref.find_path(pos, stand_off)
					u["path_index"] = 1 if (u["path"] as PackedVector2Array).size() > 1 else 0
			continue
		elif state == "attack" or state == "attack_move":
			# Hold position once inside effective firing envelope
			if dist <= range_w * 0.92 and state == "attack":
				u["path"] = PackedVector2Array()
				u["path_index"] = 0

		if absf(diff) >= 0.35:
			continue

		var burst_rem: int = int(u.get("burst_remaining", 0))
		var burst_wait: float = float(u.get("burst_timer", 0.0))
		var should_fire: bool = false
		var starting_burst: bool = false

		if burst_rem > 0 and burst_wait <= 0.0:
			should_fire = true
			u["burst_remaining"] = burst_rem - 1
			u["burst_timer"] = float(weapon.get("burst_delay", 0.12))
		elif float(u["cooldown"]) <= 0.0:
			should_fire = true
			starting_burst = true

		if not should_fire:
			continue

		if starting_burst:
			var rate_mult: float = units.get_fire_rate_multiplier(uid)
			u["cooldown"] = float(weapon.get("cooldown", 1.5)) * rate_mult
			var burst_total: int = maxi(1, int(weapon.get("burst", 1)))
			if burst_total > 1:
				u["burst_remaining"] = burst_total - 1
				u["burst_timer"] = float(weapon.get("burst_delay", 0.12))

		u["recoil"] = 1.0
		var muzzle_dir: Vector2 = Vector2.from_angle(float(u["turret_angle"]))
		var muzzle_offset: Vector2 = muzzle_dir * (float(u["radius"]) * 1.15)
		var muzzle_pos: Vector2 = pos + muzzle_offset
		var dmg_mult: float = units.get_damage_multiplier(uid)
		if high_ground:
			dmg_mult *= HIGH_GROUND_DAMAGE_MULT
		projectiles.spawn(muzzle_pos, target_pos, t_kind, t_id, faction, weapon, uid, dmg_mult)
		effects.spawn_muzzle_flash(muzzle_pos, Color(str(weapon.get("muzzle_color", "#FBBF24"))))

	return total_checks


func _step_defense_buildings(
	dt: float,
	tick_index: int,
	units: UnitManager,
	buildings: BuildingManager,
	projectiles: ProjectileManager,
	effects: EffectManager,
	spatial_hash: SpatialHash2D,
	reg: Node
) -> int:
	var checks: int = 0
	var pwr_cache: Dictionary = {}
	for b in buildings.get_all_buildings():
		if not b["alive"]:
			continue
		var weapon_id: String = str(b.get("weapon_id", ""))
		if weapon_id.is_empty():
			continue
		var cd: float = maxf(0.0, float(b.get("cooldown", 0.0)) - dt)
		b["cooldown"] = cd

		var faction: String = str(b["faction"])
		if not pwr_cache.has(faction):
			pwr_cache[faction] = bool(buildings.get_power_balance(faction)["low_power"])
		# Classic RA2 rule: powered base defenses go offline under low power
		if int(b.get("power_delta", 0)) < 0 and bool(pwr_cache[faction]):
			continue
		if cd > 0.0:
			continue

		var bid: int = int(b["id"])
		if (bid + tick_index) % 2 != 0:
			continue

		var weapon: Dictionary = reg.call("get_weapon", weapon_id)
		if weapon.is_empty():
			continue
		var pos: Vector2 = b["pos"]
		var range_w: float = float(weapon.get("range", 7.0))
		checks += spatial_hash.query_radius(pos, range_w, _scan_candidates)
		var best_id: int = -1
		var best_d2: float = range_w * range_w
		var best_pos := Vector2.ZERO
		for cid in _scan_candidates:
			var cand: Dictionary = units.get_unit(cid)
			if cand.is_empty() or not cand["alive"] or str(cand["faction"]) == faction:
				continue
			var d2: float = pos.distance_squared_to(cand["pos"])
			if d2 < best_d2:
				best_d2 = d2
				best_id = cid
				best_pos = cand["pos"]
		if best_id < 0:
			continue

		b["turret_angle"] = (best_pos - pos).angle()
		b["cooldown"] = float(weapon.get("cooldown", 1.35))
		var muzzle_dir: Vector2 = Vector2.from_angle(float(b["turret_angle"]))
		var muzzle_pos: Vector2 = pos + muzzle_dir * 0.65
		projectiles.spawn(muzzle_pos, best_pos, "unit", best_id, faction, weapon, -bid, 1.0)
		effects.spawn_muzzle_flash(muzzle_pos, Color(str(weapon.get("muzzle_color", "#38BDF8"))))
	return checks

