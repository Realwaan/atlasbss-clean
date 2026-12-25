const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Services = require("@s/services")
const TweenService = Services.TweenService
const Heartbeat = Services.RunService.Heartbeat

const Walk = require("@s/movement/walk")
const Stopped = Walk.Stopped

const DEFAULT_TWEEN_SPEED = 65
const MIN_TWEEN_SPEED = 16
const MAX_TWEEN_SPEED = 200
const ARRIVAL_RADIUS = 12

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

const function TweenTo(target: Vector3, speed: number?, force: boolean?, in_field: boolean?): boolean
	const character = State.Character
	const humanoid = State.Humanoid
	const root = State.Root

	if not root or not humanoid or Stopped(humanoid) or not State.Active then
		return false
	end
	if in_field and Context.Cancelled2 then
		return false
	end

	const distance = (root.Position - target).Magnitude
	if distance <= 4 then
		return true
	end

	const raw_speed = if type(speed) == "number"
		then speed
		elseif type(StateConfig["tween_speed"]) == "number" then StateConfig["tween_speed"]
		else DEFAULT_TWEEN_SPEED
	const spd = math.clamp(raw_speed, MIN_TWEEN_SPEED, MAX_TWEEN_SPEED)
	const duration = math.clamp(distance / spd, 0.05, 30)

	const saved_collide = set_noclip(character)
	pcall(function()
		humanoid:Move(Vector3.zero, false)
	end)
	zero_velocity(root)

	const info = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	const tween = TweenService:Create(root, info, { CFrame = CFrame.new(target) })

	local finished = false
	const completed_conn = tween.Completed:Connect(function()
		finished = true
	end)

	tween:Play()

	const deadline = os.clock() + duration + 1.5
	local aborted = false

	while not finished and os.clock() < deadline do
		if
			Stopped(humanoid)
			or not State.Active
			or (not force and StateConfig["tween_enabled"] ~= true)
			or (in_field and (Context.Cancelled2 or StateConfig["tween_farm"] ~= true))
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

	zero_velocity(root)
	restore_noclip(saved_collide)

	if aborted or Stopped(humanoid) then
		return false
	end

	return (root.Position - target).Magnitude <= ARRIVAL_RADIUS
end

return {
	TweenTo = TweenTo,
}
