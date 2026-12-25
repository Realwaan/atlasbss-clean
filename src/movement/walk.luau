const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const UserInputService = Services.UserInputService
const Heartbeat = Services.RunService.Heartbeat
const PreRender = Services.RunService.PreRender

const Kinematics = require("@s/movement/pathfinding/kinematics")

const STUCK_WINDOW = 0.35

const function InAir(character: Model?, humanoid: Humanoid): boolean
	if humanoid.Jump then
		return true
	end

	const state = if type(humanoid.GetState) == "function" then humanoid:GetState() else nil
	return state == Enum.HumanoidStateType.Freefall
		or state == Enum.HumanoidStateType.Landed
		or (character ~= nil and character:FindFirstChild("Glider") ~= nil)
end

const function HorizontalDistanceSquared(from: Vector3, to: Vector3): number
	const dx, dz = to.X - from.X, to.Z - from.Z
	return dx * dx + dz * dz
end

const function Stopped(humanoid: Humanoid): boolean
	return humanoid.Health == 0 or Context.Cancelled == true
end

const function Jump()
	const disabled: { any } = {}
	if type(getconnections) == "function" and UserInputService then
		for _, v in getconnections(UserInputService.JumpRequest) do
			if v and type(v.Disable) == "function" and type(v.Enable) == "function" then
				table.insert(disabled, v)
				v:Disable()
			end
		end
	end

	-- stylua: ignore start
	if State.Humanoid then State.Humanoid.Jump = true end
	for _, v in disabled do v:Enable() end
end

const function WaitUntilLanded(character: Model, humanoid: Humanoid): boolean
	const end_time = os.clock() + 4

	while not Stopped(humanoid) and os.clock() < end_time do
		if not InAir(character, humanoid) then
			return true
		end

		Heartbeat:Wait()
	end

	return false
end

const function MoveTowardFor(
	humanoid: Humanoid,
	root: BasePart,
	target: Vector3,
	duration: number,
	radius: number?
): boolean
	const x, z = target.X, target.Z
	const base_r = radius or 4

	while not Stopped(humanoid) do
		const pos = root.Position
		const dx, dz = x - pos.X, z - pos.Z
		const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		const eff_r = base_r + math.clamp((ws - 40) * 0.05, 0, 2.5)

		if dx * dx + dz * dz < eff_r * eff_r or duration <= 0 then
			return true
		end

		humanoid:Move(Vector3.new(dx, 0, dz).Unit, false)
		duration -= PreRender:Wait()
	end

	return false
end

const function WalkTo(
	humanoid: Humanoid,
	root: BasePart,
	target: Vector3,
	radius: number,
	spatial: boolean?,
	next_target: Vector3?,
	route_start_y: number?,
	farm_path: boolean?,
	precision: boolean?
): boolean
	const bounded = not route_start_y and not farm_path
	const x, y, z = target.X, target.Y, target.Z
	const start_pos = root.Position
	const init_dx, init_dz = x - start_pos.X, z - start_pos.Z
	const init_dist = math.sqrt(init_dx * init_dx + init_dz * init_dz)
	const turn_cos = if next_target then Kinematics.TurnCosine(start_pos, target, next_target) else nil
	const is_precise = precision == true or next_target == nil or spatial == true

	local elapsed = 0
	local win_dt = 0
	local win_start_dist = init_dist
	local hopped = false
	local min_ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
	local pos = start_pos

	while not Stopped(humanoid) and not (farm_path and Context.Cancelled2) do
		const dx, dz = x - pos.X, z - pos.Z
		const dy = if spatial then y - pos.Y else 0
		const horizontal = dx * dx + dz * dz
		const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		if ws < min_ws then
			min_ws = ws
		end

		const eff_r = Kinematics.ArrivalRadius(radius, ws, turn_cos, is_precise)
		if horizontal + dy * dy < eff_r * eff_r then
			return true
		end

		if next_target and route_start_y and route_start_y > pos.Y + 2 then
			if horizontal > HorizontalDistanceSquared(pos, next_target) then
				return true
			end
		end

		if next_target and not is_precise and turn_cos and turn_cos > 0.1 then
			if Kinematics.HasOvershot(start_pos, target, pos, eff_r * 1.5) then
				return true
			end
		end

		const max_time = Kinematics.EdgeTimeout(init_dist, min_ws, if bounded then 4.0 else 6.0, 22.0)
		if (not farm_path and elapsed >= max_time) or horizontal == 0 then
			break
		end

		humanoid:Move(Vector3.new(dx, 0, dz).Unit, false)
		const dt = PreRender:Wait()
		elapsed += dt

		pos = root.Position
		if elapsed > 0.2 then
			const cur_dist = math.sqrt(HorizontalDistanceSquared(pos, target))
			win_dt += dt
			if win_dt >= STUCK_WINDOW then
				const progress = win_start_dist - cur_dist
				const expected = math.max(1.5, ws * 0.12) * win_dt
				if progress < expected then
					const in_air = InAir(State.Character, humanoid)
					if not hopped and not farm_path and not in_air then
						hopped = true
						Jump()
						win_dt = 0
						win_start_dist = cur_dist
					elseif not in_air or win_dt >= 1.2 then
						break
					end
				else
					hopped = false
					win_dt = 0
					win_start_dist = cur_dist
				end
			end
		else
			win_start_dist = math.sqrt(HorizontalDistanceSquared(pos, target))
			win_dt = 0
		end
	end

	return false
end

return {
	InAir = InAir,
	HorizontalDistanceSquared = HorizontalDistanceSquared,
	Stopped = Stopped,
	Jump = Jump,
	WaitUntilLanded = WaitUntilLanded,

	MoveTowardFor = MoveTowardFor,
	WalkTo = WalkTo,
}
