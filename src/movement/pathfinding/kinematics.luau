const Types = require("@s/types")

const DEFAULT_WALK_SPEED = 28
const MIN_WALK_SPEED = 16
const MAX_WALK_SPEED = 120
const DEFAULT_JUMP_VEL = 70
const DEFAULT_GRAVITY = 196.2

const JUMP_CLEARANCE_MARGIN = 0.85
const JUMP_LEDGE_PAD = 3.0
const JUMP_STEP_PAD = 3.5

const LABEL_OVERHEAD: { [string]: number } = {
	Jump = 0.2,
	Jump1 = 0.25,
	MultiJump = 0.5,
	CoconutJump = 0.5,
	DropWait = 0.6,
	TunnelBearDrop = 0.5,
	Night = 0.6,
	KingBeetle = 0.7,
}

const function ClampSpeed(ws: number?): number
	if type(ws) ~= "number" or ws ~= ws then
		return DEFAULT_WALK_SPEED
	end
	return math.clamp(ws, MIN_WALK_SPEED, MAX_WALK_SPEED)
end

const function ReadHumanoidKinematics(humanoid: any, gravity: number?): (number, number, number)
	const g = if type(gravity) == "number" and gravity > 10 then gravity else DEFAULT_GRAVITY
	if not humanoid then
		return DEFAULT_WALK_SPEED, DEFAULT_JUMP_VEL, g
	end

	const ok_ws, raw_ws = pcall(function()
		return humanoid.WalkSpeed
	end)
	const ws = ClampSpeed(if ok_ws then raw_ws else nil)

	local jump_vel = DEFAULT_JUMP_VEL
	const ok_use, use_jp = pcall(function()
		return humanoid.UseJumpPower
	end)
	if ok_use and use_jp == false then
		const ok_jh, jh = pcall(function()
			return humanoid.JumpHeight
		end)
		if ok_jh and type(jh) == "number" and jh > 0 then
			jump_vel = math.sqrt(2 * g * jh)
		end
	else
		const ok_jp, jp = pcall(function()
			return humanoid.JumpPower
		end)
		if ok_jp and type(jp) == "number" and jp > 0 then
			jump_vel = jp
		end
	end

	return ws, jump_vel, g
end

const function JumpAirTime(jump_vel: number?, dy: number, gravity: number?): number?
	const vy = if type(jump_vel) == "number" and jump_vel > 0 then jump_vel else DEFAULT_JUMP_VEL
	const g = if type(gravity) == "number" and gravity > 10 then gravity else DEFAULT_GRAVITY
	const eff_dy = math.max(dy - JUMP_STEP_PAD, -1000)
	const disc = vy * vy - 2 * g * eff_dy
	if disc < 0 then
		return nil
	end
	return (vy + math.sqrt(disc)) / g
end

const function MaxJumpHorizontal(
	walk_speed: number,
	jump_vel: number?,
	dy: number,
	margin: number?,
	gravity: number?
): number
	const t_air = JumpAirTime(jump_vel, dy, gravity)
	if not t_air then
		return 0
	end
	const ws = ClampSpeed(walk_speed)
	const eff_margin = if type(margin) == "number" then margin else JUMP_CLEARANCE_MARGIN
	return ws * t_air * eff_margin + JUMP_LEDGE_PAD
end

const function CanClearJumpLink(
	from_pos: Vector3,
	to_pos: Vector3,
	walk_speed: number,
	jump_vel: number?,
	gravity: number?
): boolean
	const dx = to_pos.X - from_pos.X
	const dz = to_pos.Z - from_pos.Z
	const dh = math.sqrt(dx * dx + dz * dz)
	const dy = to_pos.Y - from_pos.Y
	const max_dh = MaxJumpHorizontal(walk_speed, jump_vel, dy, JUMP_CLEARANCE_MARGIN, gravity)
	return max_dh > 0 and dh <= max_dh
end

const function EdgeTimeCost(
	from_pos: Vector3,
	to_pos: Vector3,
	label: string,
	walk_speed: number,
	cannon_time: number?
): number
	if type(cannon_time) == "number" and cannon_time > 0 then
		return cannon_time
	end
	const ws = ClampSpeed(walk_speed)
	const dist = (to_pos - from_pos).Magnitude
	const overhead = LABEL_OVERHEAD[label] or 0
	return dist / ws + overhead
end

const function TurnCosine(prev_pos: Vector3, target: Vector3, next_target: Vector3): number?
	const ax, az = target.X - prev_pos.X, target.Z - prev_pos.Z
	const bx, bz = next_target.X - target.X, next_target.Z - target.Z
	const alen = math.sqrt(ax * ax + az * az)
	const blen = math.sqrt(bx * bx + bz * bz)
	if alen < 1e-3 or blen < 1e-3 then
		return nil
	end
	return (ax * bx + az * bz) / (alen * blen)
end

const function ArrivalRadius(
	base_radius: number,
	walk_speed: number,
	turn_cos: number?,
	precision: boolean?
): number
	if precision or turn_cos == nil or turn_cos < 0.35 then
		return base_radius
	end
	const ws = ClampSpeed(walk_speed)
	const speed_bonus = math.clamp((ws - DEFAULT_WALK_SPEED) * 0.06, 0, 3.5)
	const straight_factor = math.clamp((turn_cos - 0.35) / 0.65, 0, 1)
	return base_radius + speed_bonus * straight_factor
end

const function HasOvershot(start_pos: Vector3, target: Vector3, pos: Vector3, lateral_limit: number): boolean
	const sx, sz = target.X - start_pos.X, target.Z - start_pos.Z
	const seg_len = math.sqrt(sx * sx + sz * sz)
	if seg_len < 1.0 then
		return false
	end
	const ux, uz = sx / seg_len, sz / seg_len
	const ox, oz = pos.X - target.X, pos.Z - target.Z
	const along = ox * ux + oz * uz
	if along <= 0 then
		return false
	end
	const lateral = math.abs(ox * uz - oz * ux)
	return lateral <= lateral_limit
end

const function EdgeTimeout(distance: number, walk_speed: number, min_t: number?, max_t: number?): number
	const ws = ClampSpeed(walk_speed)
	const raw = (math.max(distance, 0) / ws) * 2.2 + 2.5
	return math.clamp(raw, min_t or 2.5, max_t or 15.0)
end

const function JumpSettleDelay(walk_speed: number, horiz_vel: number, is_jump1: boolean): number
	if not is_jump1 then
		return 0
	end
	const speed = math.max(ClampSpeed(walk_speed), math.max(horiz_vel, 0))
	if speed <= 46 then
		return 0
	end
	const t = math.clamp((speed - 46) / 39, 0, 1)
	return 0.03 + t * 0.08
end

const function SmoothCollinear(
	path: Types.Path,
	max_segment: number?,
	can_merge: ((Vector3, Vector3) -> boolean)?
): Types.Path
	const n = #path
	if n <= 2 then
		return path
	end

	const seg_cap = math.clamp(max_segment or 48, 20, 75)
	const out: Types.Path = { path[1] }
	local anchor = path[1].Position
	local pending = path[2]

	for i = 3, n do
		const candidate = path[i]
		local merged = false

		if pending.Label == "" and candidate.Label == "" then
			const p_pos = pending.Position
			const c_pos = candidate.Position

			if math.abs(p_pos.Y - anchor.Y) <= 1.5 and math.abs(c_pos.Y - anchor.Y) <= 1.5 then
				const cx, cz = c_pos.X - anchor.X, c_pos.Z - anchor.Z
				const chord = math.sqrt(cx * cx + cz * cz)

				if chord <= seg_cap and chord > 1e-3 then
					const cos_ang = TurnCosine(anchor, p_pos, c_pos)
					const ux, uz = cx / chord, cz / chord
					const px, pz = p_pos.X - anchor.X, p_pos.Z - anchor.Z
					const lateral = math.abs(px * uz - pz * ux)

					if cos_ang and cos_ang >= 0.992 and lateral <= 1.5 then
						if not can_merge or can_merge(anchor, c_pos) then
							pending = candidate
							merged = true
						end
					end
				end
			end
		end

		if not merged then
			out[#out + 1] = pending
			anchor = pending.Position
			pending = candidate
		end
	end

	out[#out + 1] = pending
	return out
end

return {
	DEFAULT_WALK_SPEED = DEFAULT_WALK_SPEED,
	MIN_WALK_SPEED = MIN_WALK_SPEED,
	MAX_WALK_SPEED = MAX_WALK_SPEED,
	DEFAULT_JUMP_VEL = DEFAULT_JUMP_VEL,
	DEFAULT_GRAVITY = DEFAULT_GRAVITY,
	LabelOverhead = LABEL_OVERHEAD,

	ClampSpeed = ClampSpeed,
	ReadHumanoidKinematics = ReadHumanoidKinematics,
	JumpAirTime = JumpAirTime,
	MaxJumpHorizontal = MaxJumpHorizontal,
	CanClearJumpLink = CanClearJumpLink,
	EdgeTimeCost = EdgeTimeCost,
	TurnCosine = TurnCosine,
	ArrivalRadius = ArrivalRadius,
	HasOvershot = HasOvershot,
	EdgeTimeout = EdgeTimeout,
	JumpSettleDelay = JumpSettleDelay,
	SmoothCollinear = SmoothCollinear,
}
