const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Services = require("@s/services")
const TweenService = Services.TweenService
const RunService = Services.RunService
const Heartbeat = RunService.Heartbeat

const Walk = require("@s/movement/walk")
const Stopped = Walk.Stopped

const DEFAULT_TWEEN_SPEED = 65
const MIN_TWEEN_SPEED = 16
const MAX_TWEEN_SPEED = 200
const ARRIVAL_RADIUS = 12
const FIELD_ARRIVAL_RADIUS = 2.5
const SKIP_RADIUS = 4
const FIELD_SKIP_RADIUS = 0.75
const GLIDE_IDLE_RELEASE = 0.35
const TURN_RATE = 10.0 -- rad/s (~0.16s for 90 deg turn, frame-rate independent)
const STEER_RATE = 14.0 -- heading blend rate across consecutive token hops
const TIGHT_STEER_DIST = 6.0 -- lock directly onto target inside 6 studs to prevent orbiting

local glide_char: Model? = nil
local glide_parts: { [BasePart]: boolean } = {}
local glide_stepped_conn: RBXScriptConnection? = nil
local glide_last_active = 0
local glide_yaw: number? = nil
local glide_vx = 0
local glide_vz = 0

const function wrap_angle(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

const function look_yaw(dx: number, dz: number): number
	return math.atan2(-dx, -dz)
end

const function step_yaw(cur_yaw: number, target_yaw: number, rate: number, dt: number): number
	const delta = wrap_angle(target_yaw - cur_yaw)
	if math.abs(delta) <= 0.005 then
		return target_yaw
	end
	const alpha = 1 - math.exp(-rate * dt)
	return wrap_angle(cur_yaw + delta * alpha)
end

const function should_auto_rotate(): boolean
	const uis = Services.UserInputService
	const mb_enum = if Enum then (Enum :: any).MouseBehavior else nil
	if uis and mb_enum and uis.MouseBehavior == mb_enum.LockCenter then
		return false
	end
	const gyro = (State :: any).Gyro
	if gyro and gyro.Parent and gyro.MaxTorque and gyro.MaxTorque.Y > 0 then
		return false
	end
	return true
end

const function wait_visual_step(): number
	const rs: any = RunService
	const sig = if rs then (rs.PreRender or rs.RenderStepped or rs.Heartbeat) else nil
	if sig and type(sig.Wait) == "function" then
		const raw_dt = sig:Wait()
		if type(raw_dt) == "number" and raw_dt > 0 then
			return math.clamp(raw_dt, 1 / 240, 0.1)
		end
	end
	return 1 / 60
end

const function set_noclip(character: Model?): { [BasePart]: boolean }
	const saved: { [BasePart]: boolean } = {}
	if not character then
		return saved
	end
	pcall(function()
		for _, desc in character:GetDescendants() do
			if desc:IsA("BasePart") then
				saved[desc] = desc.CanCollide
				desc.CanCollide = false
			end
		end
	end)
	return saved
end

const function enforce_noclip(saved: { [BasePart]: boolean })
	pcall(function()
		for part in saved do
			if part and part.Parent and part.CanCollide then
				part.CanCollide = false
			end
		end
	end)
end

const function restore_noclip(saved: { [BasePart]: boolean })
	pcall(function()
		for part, prev in saved do
			if part and part.Parent then
				part.CanCollide = prev
			end
		end
	end)
end

const function zero_velocity(root: BasePart)
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
end

const function ReleaseGlide()
	if glide_stepped_conn then
		pcall(function()
			glide_stepped_conn:Disconnect()
		end)
		glide_stepped_conn = nil
	end
	if next(glide_parts) ~= nil then
		restore_noclip(glide_parts)
		table.clear(glide_parts)
	end
	glide_char = nil
	glide_last_active = 0
	glide_yaw = nil
	glide_vx = 0
	glide_vz = 0
end

const function ensure_glide_noclip(character: Model?, root: BasePart)
	glide_last_active = os.clock()
	if character and glide_char ~= character then
		ReleaseGlide()
		glide_char = character
		glide_parts = set_noclip(character)
		glide_last_active = os.clock()
	else
		enforce_noclip(glide_parts)
	end

	if not glide_stepped_conn then
		const stepped = (RunService :: any).Stepped
		if stepped and type(stepped.Connect) == "function" then
			glide_stepped_conn = stepped:Connect(function()
				const hum = State.Humanoid
				if
					not State.Active
					or StateConfig["tween_enabled"] ~= true
					or StateConfig["tween_farm"] ~= true
					or not hum
					or Stopped(hum)
					or (os.clock() - glide_last_active) > GLIDE_IDLE_RELEASE
				then
					ReleaseGlide()
					return
				end
				enforce_noclip(glide_parts)
				if State.Root then
					zero_velocity(State.Root)
				end
			end)
		end
	end
	zero_velocity(root)
end

const function get_root_yaw(root: BasePart): number?
	const cur_cf = (root :: any).CFrame
	if cur_cf and typeof(cur_cf) == "CFrame" and type((CFrame :: any).Angles) == "function" then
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

const function make_yaw_cf(pos: Vector3, yaw: number?): CFrame
	if yaw and type((CFrame :: any).Angles) == "function" then
		return CFrame.new(pos) * (CFrame :: any).Angles(0, yaw, 0)
	end
	return CFrame.new(pos)
end

const function make_goal_cf(root: BasePart, target: Vector3): CFrame
	return make_yaw_cf(target, get_root_yaw(root))
end

const function set_root_pos_yaw(root: BasePart, pos: Vector3, yaw: number?)
	pcall(function()
		if typeof((root :: any).CFrame) == "CFrame" then
			root.CFrame = make_yaw_cf(pos, yaw)
		else
			root.Position = pos
		end
	end)
end

const function resolve_glide_y(target_pos: Vector3, player_y: number, lock_field_y: boolean?): number
	if lock_field_y == false then
		return target_pos.Y
	end
	const field_pos = State.FieldPosition
	if not field_pos then
		return target_pos.Y
	end
	const stand_y = field_pos.Y + 3.0
	const field_size = State.FieldSize
	const half_x = if field_size then field_size.X * 0.65 + 6 else 70
	const half_z = if field_size then field_size.Z * 0.65 + 6 else 70
	if
		math.abs(target_pos.X - field_pos.X) <= half_x
		and math.abs(target_pos.Z - field_pos.Z) <= half_z
		and math.abs(stand_y - player_y) <= 12
		and math.abs(target_pos.Y - stand_y) <= 10
	then
		-- Only dip gently if a target sits unusually far below the field surface (>3.5 studs)
		if target_pos.Y > 0 and (stand_y - target_pos.Y) > 3.5 then
			return target_pos.Y + 3.0
		end
		return stand_y
	end
	return target_pos.Y
end

const function GlideTo(
	target: Vector3,
	speed: number?,
	should_abort: (() -> boolean)?,
	dynamic_target: (() -> Vector3?)?,
	lock_field_y: boolean?
): boolean
	const character = State.Character
	const humanoid = State.Humanoid
	const root = State.Root

	if not root or not humanoid or Stopped(humanoid) or not State.Active or Context.Cancelled2 then
		return false
	end
	if StateConfig["tween_enabled"] ~= true or StateConfig["tween_farm"] ~= true then
		return false
	end
	if should_abort and should_abort() then
		return false
	end

	const raw_speed = if type(speed) == "number"
		then speed
		elseif type(StateConfig["tween_speed"]) == "number" then StateConfig["tween_speed"]
		else DEFAULT_TWEEN_SPEED
	const spd = math.clamp(raw_speed, MIN_TWEEN_SPEED, MAX_TWEEN_SPEED)
	const y_spd = math.max(24, spd * 0.6)

	const prev_active = glide_last_active
	ensure_glide_noclip(character, root)
	pcall(function()
		humanoid:Move(Vector3.zero, false)
	end)

	if prev_active == 0 or (os.clock() - prev_active) > GLIDE_IDLE_RELEASE then
		glide_yaw = get_root_yaw(root)
		glide_vx = 0
		glide_vz = 0
	end

	local cur_target = if dynamic_target then (dynamic_target() or target) else target
	const start_pos = root.Position
	const init_dist = (start_pos - cur_target).Magnitude
	const deadline = os.clock() + math.clamp(init_dist / spd + 1.5, 1.5, 15)

	while os.clock() < deadline do
		if
			Stopped(humanoid)
			or not State.Active
			or Context.Cancelled2
			or StateConfig["tween_enabled"] ~= true
			or StateConfig["tween_farm"] ~= true
			or (should_abort ~= nil and should_abort())
		then
			return false
		end

		if dynamic_target then
			const updated = dynamic_target()
			if updated then
				cur_target = updated
			end
		end

		glide_last_active = os.clock()
		const pos = root.Position
		const goal_y = resolve_glide_y(cur_target, pos.Y, lock_field_y)
		const dx = cur_target.X - pos.X
		const dz = cur_target.Z - pos.Z
		const dy = goal_y - pos.Y
		const dist_xz = math.sqrt(dx * dx + dz * dz)

		if dist_xz <= FIELD_SKIP_RADIUS and math.abs(dy) <= 0.5 then
			set_root_pos_yaw(root, Vector3.new(cur_target.X, goal_y, cur_target.Z), glide_yaw)
			zero_velocity(root)
			return true
		end

		if StateConfig["camera_comfort"] then State.TweenCameraFrame = true end
		const dt = wait_visual_step()

		if State.Root ~= root or Stopped(humanoid) or Context.Cancelled2 then
			return false
		end
		const cur_pos = root.Position
		const cur_goal_y = resolve_glide_y(cur_target, cur_pos.Y, lock_field_y)
		const cdx = cur_target.X - cur_pos.X
		const cdz = cur_target.Z - cur_pos.Z
		const cdy = cur_goal_y - cur_pos.Y
		const cdist_xz = math.sqrt(cdx * cdx + cdz * cdz)

		local nx, nz = cur_target.X, cur_target.Z
		local move_x, move_z = cdx, cdz
		const step_xz = spd * dt
		if cdist_xz > step_xz and cdist_xz > 1e-4 then
			const ux, uz = cdx / cdist_xz, cdz / cdist_xz
			if glide_vx == 0 and glide_vz == 0 then
				glide_vx, glide_vz = ux, uz
			else
				const steer_alpha = if cdist_xz <= TIGHT_STEER_DIST then 1 else 1 - math.exp(-STEER_RATE * dt)
				const bx = glide_vx + (ux - glide_vx) * steer_alpha
				const bz = glide_vz + (uz - glide_vz) * steer_alpha
				const blen = math.sqrt(bx * bx + bz * bz)
				if blen > 1e-4 then
					glide_vx, glide_vz = bx / blen, bz / blen
				else
					glide_vx, glide_vz = ux, uz
				end
			end
			move_x, move_z = glide_vx, glide_vz
			nx = cur_pos.X + move_x * step_xz
			nz = cur_pos.Z + move_z * step_xz
		elseif cdist_xz > 1e-4 then
			glide_vx, glide_vz = cdx / cdist_xz, cdz / cdist_xz
		end

		local ny = cur_goal_y
		const step_y = y_spd * dt
		if math.abs(cdy) > step_y then
			ny = cur_pos.Y + (if cdy > 0 then step_y else -step_y)
		end

		if should_auto_rotate() and (move_x * move_x + move_z * move_z) > 1e-6 then
			const desired_yaw = look_yaw(move_x, move_z)
			const base_yaw = glide_yaw or get_root_yaw(root) or desired_yaw
			glide_yaw = step_yaw(base_yaw, desired_yaw, TURN_RATE, dt)
		else
			glide_yaw = get_root_yaw(root) or glide_yaw
		end

		set_root_pos_yaw(root, Vector3.new(nx, ny, nz), glide_yaw)
		zero_velocity(root)
	end

	const final_pos = root.Position
	const fdx = cur_target.X - final_pos.X
	const fdz = cur_target.Z - final_pos.Z
	const fdy = resolve_glide_y(cur_target, final_pos.Y, lock_field_y) - final_pos.Y
	return math.abs(fdy) <= 0.5 and (fdx * fdx + fdz * fdz) <= (FIELD_ARRIVAL_RADIUS * FIELD_ARRIVAL_RADIUS)
end

const function TweenTo(
	target: Vector3,
	speed: number?,
	force: boolean?,
	in_field: boolean?,
	should_abort: (() -> boolean)?
): boolean
	const character = State.Character
	const humanoid = State.Humanoid
	const root = State.Root

	if not root or not humanoid or Stopped(humanoid) or not State.Active then
		return false
	end
	if in_field and Context.Cancelled2 then
		return false
	end
	if should_abort and should_abort() then
		return false
	end

	const distance = (root.Position - target).Magnitude
	const skip_r = if in_field then FIELD_SKIP_RADIUS else SKIP_RADIUS
	if distance <= skip_r then
		zero_velocity(root)
		return true
	end

	ReleaseGlide()

	const raw_speed = if type(speed) == "number"
		then speed
		elseif type(StateConfig["tween_speed"]) == "number" then StateConfig["tween_speed"]
		else DEFAULT_TWEEN_SPEED
	const spd = math.clamp(raw_speed, MIN_TWEEN_SPEED, MAX_TWEEN_SPEED)
	const min_dur = if in_field then 0.02 else 0.05
	const max_dur = if in_field then 15 else 30
	const duration = math.clamp(distance / spd, min_dur, max_dur)

	const saved_collide = set_noclip(character)
	pcall(function()
		humanoid:Move(Vector3.zero, false)
	end)
	zero_velocity(root)

	const rdx = target.X - root.Position.X
	const rdz = target.Z - root.Position.Z
	const goal_yaw = if should_auto_rotate() and (rdx * rdx + rdz * rdz) > 1
		then look_yaw(rdx, rdz)
		else get_root_yaw(root)
	const goal_cf = make_yaw_cf(target, goal_yaw)
	const info = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	const tween = TweenService:Create(root, info, { CFrame = goal_cf })

	local finished = false
	const completed_conn = tween.Completed:Connect(function()
		finished = true
	end)

	local stepped_conn: RBXScriptConnection? = nil
	const stepped = (RunService :: any).Stepped
	if stepped and type(stepped.Connect) == "function" then
		stepped_conn = stepped:Connect(function()
			enforce_noclip(saved_collide)
			zero_velocity(root)
		end)
	end

	tween:Play()

	const deadline = os.clock() + duration + 1.5
	local aborted = false

	while not finished and os.clock() < deadline do
		if
			Stopped(humanoid)
			or not State.Active
			or (not force and StateConfig["tween_enabled"] ~= true)
			or State.Root ~= root
			or State.Humanoid ~= humanoid
			or (in_field and (Context.Cancelled2 or StateConfig["tween_enabled"] ~= true or StateConfig["tween_farm"] ~= true))
			or (should_abort ~= nil and should_abort())
		then
			aborted = true
			break
		end
		zero_velocity(root)
		if StateConfig["camera_comfort"] then State.TweenCameraFrame = true end
		Heartbeat:Wait()
	end

	if not finished then
		pcall(function()
			tween:Cancel()
		end)
	end
	if completed_conn then
		pcall(function()
			completed_conn:Disconnect()
		end)
	end
	if stepped_conn then
		pcall(function()
			stepped_conn:Disconnect()
		end)
	end

	if finished and not aborted and not Stopped(humanoid) then
		pcall(function()
			root.CFrame = goal_cf
		end)
	end

	zero_velocity(root)
	restore_noclip(saved_collide)

	if aborted or Stopped(humanoid) then
		return false
	end

	const arrival_r = if in_field then FIELD_ARRIVAL_RADIUS else ARRIVAL_RADIUS
	return (root.Position - target).Magnitude <= arrival_r
end

const function HoldAt(
	target: Vector3,
	max_duration: number,
	is_done: () -> boolean,
	in_field: boolean?,
	exact_fallback: Vector3?,
	contact_target: (() -> Vector3)?
): boolean
	const humanoid = State.Humanoid
	const root = State.Root
	if not root or not humanoid or Stopped(humanoid) or not State.Active then
		return false
	end
	if is_done() then
		return true
	end

	const hold_yaw = if in_field and glide_yaw ~= nil then glide_yaw else get_root_yaw(root)
	local goal_cf = make_yaw_cf(target, hold_yaw)
	local shifted = false
	const start = os.clock()
	const mid = start + max_duration * 0.5
	local deadline = start + max_duration

	if in_field then
		ensure_glide_noclip(State.Character, root)
	end

	pcall(function()
		humanoid:Move(Vector3.zero, false)
	end)

	while os.clock() < deadline do
		if is_done() then
			return true
		end
		if
			Stopped(humanoid)
			or not State.Active
			or State.Root ~= root
			or State.Humanoid ~= humanoid
			or (in_field and (Context.Cancelled2 or StateConfig["tween_enabled"] ~= true or StateConfig["tween_farm"] ~= true))
		then
			return false
		end

		if in_field then
			glide_last_active = os.clock()
		end

		if not shifted and exact_fallback and os.clock() >= mid then
			shifted = true
			if (root.Position - exact_fallback).Magnitude > 1.0 then
				goal_cf = make_yaw_cf(exact_fallback, hold_yaw)
			end
		end

		pcall(function()
			if typeof((root :: any).CFrame) == "CFrame" then
				root.CFrame = goal_cf
			end
		end)
		zero_velocity(root)
		if contact_target then
			-- Sample after physics. A render-frame CFrame write alone does not demonstrate contact.
			Heartbeat:Wait()
			if is_done() then return true end
			const p, t = root.Position, contact_target()
			if t.X ~= target.X or t.Z ~= target.Z then
				goal_cf = make_yaw_cf(Vector3.new(t.X, t.Y + 1, t.Z), hold_yaw)
			end
			const dx, dy, dz = p.X - t.X, p.Y - t.Y, p.Z - t.Z
			if dx * dx + dy * dy + dz * dz >= 16 then
				deadline = math.min(start + max_duration + 0.5, os.clock() + max_duration)
			end
		else
			wait_visual_step()
		end
	end

	return is_done()
end

return {
	TweenTo = TweenTo,
	GlideTo = GlideTo,
	HoldAt = HoldAt,
	ReleaseGlide = ReleaseGlide,
	WrapAngle = wrap_angle,
	LookYaw = look_yaw,
	StepYaw = step_yaw,
	ShouldAutoRotate = should_auto_rotate,
	WaitVisualStep = wait_visual_step,
}
