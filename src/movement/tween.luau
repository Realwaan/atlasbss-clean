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

local glide_char: Model? = nil
local glide_parts: { [BasePart]: boolean } = {}
local glide_stepped_conn: RBXScriptConnection? = nil
local glide_last_active = 0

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

const function make_goal_cf(root: BasePart, target: Vector3): CFrame
	const ry = get_root_yaw(root)
	if ry then
		return CFrame.new(target) * (CFrame :: any).Angles(0, ry, 0)
	end
	return CFrame.new(target)
end

const function set_root_pos(root: BasePart, pos: Vector3, yaw_cf: CFrame?)
	pcall(function()
		if typeof((root :: any).CFrame) == "CFrame" then
			if yaw_cf then
				root.CFrame = CFrame.new(pos) * yaw_cf
			else
				root.CFrame = CFrame.new(pos)
			end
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

	ensure_glide_noclip(character, root)
	pcall(function()
		humanoid:Move(Vector3.zero, false)
	end)

	const ry = get_root_yaw(root)
	const yaw_cf = if ry then (CFrame :: any).Angles(0, ry, 0) else nil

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
			set_root_pos(root, Vector3.new(cur_target.X, goal_y, cur_target.Z), yaw_cf)
			zero_velocity(root)
			return true
		end

		const raw_dt = Heartbeat:Wait()
		const dt = if type(raw_dt) == "number" and raw_dt > 0 then math.clamp(raw_dt, 1 / 240, 0.1) else (1 / 60)

		const cur_pos = root.Position
		const cur_goal_y = resolve_glide_y(cur_target, cur_pos.Y, lock_field_y)
		const cdx = cur_target.X - cur_pos.X
		const cdz = cur_target.Z - cur_pos.Z
		const cdy = cur_goal_y - cur_pos.Y
		const cdist_xz = math.sqrt(cdx * cdx + cdz * cdz)

		local nx, nz = cur_target.X, cur_target.Z
		const step_xz = spd * dt
		if cdist_xz > step_xz and cdist_xz > 1e-4 then
			const scale = step_xz / cdist_xz
			nx = cur_pos.X + cdx * scale
			nz = cur_pos.Z + cdz * scale
		end

		local ny = cur_goal_y
		const step_y = y_spd * dt
		if math.abs(cdy) > step_y then
			ny = cur_pos.Y + (if cdy > 0 then step_y else -step_y)
		end

		set_root_pos(root, Vector3.new(nx, ny, nz), yaw_cf)
		zero_velocity(root)
	end

	const final_pos = root.Position
	const fdx = cur_target.X - final_pos.X
	const fdz = cur_target.Z - final_pos.Z
	return (fdx * fdx + fdz * fdz) <= (FIELD_ARRIVAL_RADIUS * FIELD_ARRIVAL_RADIUS)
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

	const goal_cf = make_goal_cf(root, target)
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
			or (in_field and (Context.Cancelled2 or StateConfig["tween_farm"] ~= true))
			or (should_abort ~= nil and should_abort())
		then
			aborted = true
			break
		end
		zero_velocity(root)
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
	exact_fallback: Vector3?
): boolean
	const humanoid = State.Humanoid
	const root = State.Root
	if not root or not humanoid or Stopped(humanoid) or not State.Active then
		return false
	end
	if is_done() then
		return true
	end

	local goal_cf = make_goal_cf(root, target)
	local shifted = false
	const start = os.clock()
	const mid = start + max_duration * 0.5
	const deadline = start + max_duration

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
			or (in_field and (Context.Cancelled2 or StateConfig["tween_farm"] ~= true))
		then
			return false
		end

		if in_field then
			glide_last_active = os.clock()
		end

		if not shifted and exact_fallback and os.clock() >= mid then
			shifted = true
			if (root.Position - exact_fallback).Magnitude > 1.0 then
				goal_cf = make_goal_cf(root, exact_fallback)
			end
		end

		pcall(function()
			if typeof((root :: any).CFrame) == "CFrame" then
				root.CFrame = goal_cf
			end
		end)
		zero_velocity(root)
		Heartbeat:Wait()
	end

	return is_done()
end

return {
	TweenTo = TweenTo,
	GlideTo = GlideTo,
	HoldAt = HoldAt,
	ReleaseGlide = ReleaseGlide,
}
