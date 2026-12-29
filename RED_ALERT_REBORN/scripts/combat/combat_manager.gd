class_name CombatManager
extends Node
## Manages staggered target acquisition via SpatialHash2D, turret tracking,
## weapon cooldowns, and projectile firing. Avoids O(N^2) scanning.

var _scan_candidates: Array[int] = []


func step(
	dt: float,
	tick_index: int,
	units: UnitManager,
	buildings: BuildingManager,
	projectiles: ProjectileManager,
	effects: EffectManager,
	spatial_hash: SpatialHash2D
) -> int:
	var total_checks: int = 0
	var all_units: Array[Dictionary] = units.get_all_units()
	var all_buildings: Array[Dictionary] = buildings.get_all_buildings()

	for b in all_buildings:
		if b["alive"]:
			b["hit_flash"] = maxf(0.0, float(b["hit_flash"]) - dt)

	var reg: Node = Services.data_registry(self)
	if reg == null:
		return 0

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
		var range_w: float = float(weapon.get("range", 5.0))
		var sight_w: float = float(u["sight_range"])
		var state: String = str(u["state"])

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

		# Explicit attack order moves unit closer if outside weapon range
		if dist > range_w:
			if state == "attack" and (u["path"] as PackedVector2Array).is_empty():
				var approach_dir: Vector2 = (pos - target_pos).normalized()
				var stand_off: Vector2 = target_pos + approach_dir * (range_w * 0.82)
				var w_ref: WorldManager = get_parent().get_node_or_null("WorldManager") as WorldManager
				if w_ref != null:
					u["path"] = w_ref.find_path(pos, stand_off)
					u["path_index"] = 1 if (u["path"] as PackedVector2Array).size() > 1 else 0
			continue
		elif state == "attack" or state == "attack_move":
			# Hold position once inside effective firing envelope
			if dist <= range_w * 0.92 and state == "attack":
				u["path"] = PackedVector2Array()
				u["path_index"] = 0

		# Fire weapon when cooldown ready and turret roughly aligned
		if float(u["cooldown"]) <= 0.0 and absf(diff) < 0.35:
			u["cooldown"] = float(weapon.get("cooldown", 1.5))
			u["recoil"] = 1.0
			var muzzle_dir: Vector2 = Vector2.from_angle(float(u["turret_angle"]))
			var muzzle_offset: Vector2 = muzzle_dir * (float(u["radius"]) * 1.15)
			var muzzle_pos: Vector2 = pos + muzzle_offset
			projectiles.spawn(muzzle_pos, target_pos, t_kind, t_id, faction, weapon)
			effects.spawn_muzzle_flash(muzzle_pos, Color(str(weapon.get("muzzle_color", "#FBBF24"))))

	return total_checks
