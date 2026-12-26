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

const function make_goal_cf(root: BasePart, target: Vector3): CFrame
	const cur_cf = (root :: any).CFrame
	if cur_cf and typeof(cur_cf) == "CFrame" and type((CFrame :: any).Angles) == "function" then
		const ok, _, ry = pcall(function()
			const _, y = cur_cf:ToOrientation()
			return nil, y
		end)
		if ok and type(ry) == "number" then
			return CFrame.new(target) * (CFrame :: any).Angles(0, ry, 0)
		end
	end
	return CFrame.new(target)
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
	HoldAt = HoldAt,
}
