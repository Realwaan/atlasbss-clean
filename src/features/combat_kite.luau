-- Shared clean-room combat kite & bee-DPS-range orbit helper.
-- Sized directly from BSS ReplicatedStorage.MonsterTypes physics constants.

export type MobSpec = {
	read AvoidR: number,
	read SafeStandoff: number,
	read DangerDist: number,
	read BeeMaxRange: number,
}

export type FieldBounds = {
	read MinX: number,
	read MaxX: number,
	read MinZ: number,
	read MaxZ: number,
	read MinY: number?,
	read MaxY: number?,
}

const DEFAULT_SPEC: MobSpec = {
	AvoidR = 18,
	SafeStandoff = 19,
	DangerDist = 17,
	BeeMaxRange = 30,
}

-- Verified verbatim against BSS MonsterTypes (WalkSpeed / AttackRadius / LungePower)
const MOB_SPECS: { { read Match: string, read Spec: MobSpec } } = {
	{ Match = "Coconut Crab", Spec = { AvoidR = 30, SafeStandoff = 32, DangerDist = 30, BeeMaxRange = 38 } },
	{ Match = "CocoCrab", Spec = { AvoidR = 30, SafeStandoff = 32, DangerDist = 30, BeeMaxRange = 38 } },
	{ Match = "Mondo", Spec = { AvoidR = 24, SafeStandoff = 25, DangerDist = 22, BeeMaxRange = 36 } },
	{ Match = "Stump Snail", Spec = { AvoidR = 22, SafeStandoff = 23, DangerDist = 20, BeeMaxRange = 34 } },
	{ Match = "Snail", Spec = { AvoidR = 22, SafeStandoff = 23, DangerDist = 20, BeeMaxRange = 34 } },
	{ Match = "Werewolf", Spec = { AvoidR = 22, SafeStandoff = 23, DangerDist = 20, BeeMaxRange = 34 } },
	{ Match = "Snowbear", Spec = { AvoidR = 22, SafeStandoff = 23, DangerDist = 20, BeeMaxRange = 34 } },
	{ Match = "Spider", Spec = { AvoidR = 21, SafeStandoff = 22, DangerDist = 20, BeeMaxRange = 33 } },
	{ Match = "Mantis", Spec = { AvoidR = 20, SafeStandoff = 21, DangerDist = 19, BeeMaxRange = 32 } },
	{ Match = "Scorpion", Spec = { AvoidR = 19, SafeStandoff = 20, DangerDist = 18, BeeMaxRange = 31 } },
	{ Match = "Ladybug", Spec = { AvoidR = 15, SafeStandoff = 16, DangerDist = 14, BeeMaxRange = 28 } },
	{ Match = "Rhino", Spec = { AvoidR = 15, SafeStandoff = 16, DangerDist = 14, BeeMaxRange = 28 } },
	{ Match = "Vicious", Spec = { AvoidR = 16, SafeStandoff = 18, DangerDist = 14, BeeMaxRange = 30 } },
	{ Match = "Windy", Spec = { AvoidR = 16, SafeStandoff = 17, DangerDist = 13, BeeMaxRange = 30 } },
	{ Match = "Party", Spec = { AvoidR = 10, SafeStandoff = 11, DangerDist = 9, BeeMaxRange = 26 } },
}

const DEFAULT_HAZARD_DODGE = 14
const MIN_HALF_SPAN = 18

const function get_mob_spec(name: string?): MobSpec
	if type(name) == "string" then
		for _, entry in MOB_SPECS do
			if string.find(name, entry.Match, 1, true) then
				return entry.Spec
			end
		end
	end
	return DEFAULT_SPEC
end

const function get_field_bounds(zone: any, margin: number?): FieldBounds
	const pad = margin or 4
	const center = zone.Position
	const size = zone.Size
	const half_x = if size and type(size.X) == "number" and size.X > 0
		then math.max(MIN_HALF_SPAN, size.X * 0.5 - pad)
		else 30
	const half_z = if size and type(size.Z) == "number" and size.Z > 0
		then math.max(MIN_HALF_SPAN, size.Z * 0.5 - pad)
		else 30
	return {
		MinX = center.X - half_x,
		MaxX = center.X + half_x,
		MinZ = center.Z - half_z,
		MaxZ = center.Z + half_z,
		MinY = center.Y - 10,
		MaxY = center.Y + 18,
	}
end

const function compute_kite_step(
	player_pos: Vector3,
	center: Vector3,
	bounds: FieldBounds?,
	spec: MobSpec,
	angle: number,
	boss_pos: Vector3?,
	hazards: any,
	pull_center: boolean?
): Vector3
	const min_x = if bounds then bounds.MinX else center.X - 30
	const max_x = if bounds then bounds.MaxX else center.X + 30
	const min_z = if bounds then bounds.MinZ else center.Z - 30
	const max_z = if bounds then bounds.MaxZ else center.Z + 30

	-- Priority 1: dodge falling hazards (Items.Coconut) or AoE spikes (Items.Avoid)
	if type(hazards) == "table" then
		for key, val in hazards do
			const hpos = if typeof(key) == "Vector3"
				then key
				elseif type(key) == "table" and type(key.X) == "number" and type(key.Z) == "number" then key
				elseif typeof(key) == "Instance" and key:IsA("BasePart") then key.Position
				elseif type(key) == "table" and key.Position then key.Position
				elseif type(key) == "table" and type(key.IsA) == "function" and key:IsA("BasePart") then key.Position
				else nil
			if hpos and hpos.X and hpos.Z then
				const trig = if type(val) == "number" and val > 0 then val + 4 else DEFAULT_HAZARD_DODGE
				const hdx, hdz = player_pos.X - hpos.X, player_pos.Z - hpos.Z
				const hd_sq = hdx * hdx + hdz * hdz
				if hd_sq < (trig * trig) then
					const dist = math.sqrt(math.max(hd_sq, 1e-4))
					const gx = math.clamp(player_pos.X + (hdx / dist) * 20, min_x, max_x)
					const gz = math.clamp(player_pos.Z + (hdz / dist) * 20, min_z, max_z)
					return Vector3.new(gx, player_pos.Y, gz)
				end
			end
		end
	end

	-- Priority 2: reactive lunge/body evade when boss enters DangerDist
	if boss_pos then
		const bdx, bdz = player_pos.X - boss_pos.X, player_pos.Z - boss_pos.Z
		const bd_sq = bdx * bdx + bdz * bdz
		const danger = spec.DangerDist
		if bd_sq < (danger * danger) then
			const dist = math.sqrt(math.max(bd_sq, 1e-4))
			const ax, az = bdx / dist, bdz / dist
			const tx, tz = -math.sin(angle), math.cos(angle)
			const push = math.max(18, spec.SafeStandoff - dist + 8)
			const gx = math.clamp(player_pos.X + (ax * 0.72 + tx * 0.28) * push, min_x, max_x)
			const gz = math.clamp(player_pos.Z + (az * 0.72 + tz * 0.28) * push, min_z, max_z)
			return Vector3.new(gx, player_pos.Y, gz)
		end

		-- Priority 3: orbit live boss inside Bee-DPS range (SafeStandoff..BeeMaxRange)
		const anchor_x = if pull_center then (boss_pos.X * 0.65 + center.X * 0.35) else boss_pos.X
		const anchor_z = if pull_center then (boss_pos.Z * 0.65 + center.Z * 0.35) else boss_pos.Z
		const gx = math.clamp(anchor_x + math.cos(angle) * spec.SafeStandoff, min_x, max_x)
		const gz = math.clamp(anchor_z + math.sin(angle) * spec.SafeStandoff, min_z, max_z)
		return Vector3.new(gx, player_pos.Y, gz)
	end

	-- Fallback while boss model is spawning/hidden: safe field-clamped orbit around center
	const orbit_r = math.min(spec.SafeStandoff, math.max(12, (max_x - min_x) * 0.4))
	const gx = math.clamp(center.X + math.cos(angle) * orbit_r, min_x, max_x)
	const gz = math.clamp(center.Z + math.sin(angle) * orbit_r, min_z, max_z)
	return Vector3.new(gx, player_pos.Y, gz)
end

-- Selects a safe mesh node inside the Bee-DPS-range orbit ring [min_r, max_r] around a targeting mob.
-- Prevents sprinting across the field so bees stay engaged and kill the mob instead of chasing endlessly.
const function pick_orbit_node(
	ids: { number },
	waypoints: { [number]: Vector3 },
	start_pos: Vector3,
	mob_pos: Vector3,
	min_r: number,
	max_r: number,
	in_range_fn: (Vector3) -> boolean
): Vector3?
	const min_sq = min_r * min_r
	const max_sq = max_r * max_r
	const ideal_r = (min_r + max_r) * 0.5
	local best_ring: Vector3? = nil
	local best_ring_cost = math.huge
	local best_fallback: Vector3? = nil
	local best_fallback_d = math.huge

	for _, pid in ids do
		const wp = waypoints[pid]
		const sdx, sdz = wp.X - start_pos.X, wp.Z - start_pos.Z
		const sd_sq = sdx * sdx + sdz * sdz
		if sd_sq < 16 or not in_range_fn(wp) then
			continue
		end
		const mdx, mdz = wp.X - mob_pos.X, wp.Z - mob_pos.Z
		const md_sq = mdx * mdx + mdz * mdz
		if md_sq >= min_sq and md_sq <= max_sq then
			const ring_err = math.abs(math.sqrt(md_sq) - ideal_r)
			const cost = ring_err * 2.0 + math.sqrt(sd_sq) * 0.5
			if cost < best_ring_cost then
				best_ring_cost = cost
				best_ring = wp
			end
		elseif md_sq >= min_sq and md_sq < best_fallback_d then
			best_fallback_d = md_sq
			best_fallback = wp
		end
	end

	return best_ring or best_fallback
end

const function is_cframe(v: any): boolean
	return typeof(v) == "CFrame" or (type(v) == "table" and type(v.ToOrientation) == "function")
end

const function get_root_yaw(root: BasePart): number?
	const cur_cf = (root :: any).CFrame
	if cur_cf and is_cframe(cur_cf) and type((CFrame :: any).Angles) == "function" then
		const ok, _, ry = pcall(function()
			const _, y = cur_cf:ToOrientation()
			return nil, y
		end)
		if ok and type(ry) == "number" then
			return ry
		end
	end
	return nil
end

const function step_move(
	humanoid: Humanoid,
	root: BasePart,
	target: Vector3,
	dt: number,
	use_tween: boolean,
	spd: number,
	cur_yaw: number?,
	tween_mod: any,
	turn_rate: number?
): number?
	const pos = root.Position
	const dx = target.X - pos.X
	const dz = target.Z - pos.Z
	const dist = math.sqrt(dx * dx + dz * dz)
	if dist <= 0.25 then
		pcall(function()
			humanoid:Move(Vector3.zero, false)
		end)
		return cur_yaw
	end

	if use_tween then
		pcall(function()
			humanoid:Move(Vector3.zero, false)
		end)
		const step = math.min(dist, spd * dt)
		const scale = step / dist
		const next_pos = Vector3.new(pos.X + dx * scale, pos.Y, pos.Z + dz * scale)
		local next_yaw = cur_yaw
		if tween_mod and tween_mod.LookYaw and tween_mod.StepYaw and (not tween_mod.ShouldAutoRotate or tween_mod.ShouldAutoRotate()) then
			const desired_yaw = tween_mod.LookYaw(dx, dz)
			const base_yaw = cur_yaw or get_root_yaw(root) or desired_yaw
			next_yaw = tween_mod.StepYaw(base_yaw, desired_yaw, turn_rate or 10.0, dt)
		else
			next_yaw = get_root_yaw(root) or cur_yaw
		end
		pcall(function()
			if is_cframe((root :: any).CFrame) then
				if next_yaw and type((CFrame :: any).Angles) == "function" then
					root.CFrame = CFrame.new(next_pos) * (CFrame :: any).Angles(0, next_yaw, 0)
				else
					root.CFrame = CFrame.new(next_pos)
				end
			else
				root.Position = next_pos
			end
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
		return next_yaw
	else
		const inv = 1 / dist
		humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
		return cur_yaw
	end
end

return {
	DefaultSpec = DEFAULT_SPEC,
	GetMobSpec = get_mob_spec,
	GetFieldBounds = get_field_bounds,
	ComputeKiteStep = compute_kite_step,
	PickOrbitNode = pick_orbit_node,
	GetRootYaw = get_root_yaw,
	StepMove = step_move,
}
