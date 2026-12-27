const State = require("@s/state")

const Services = require("@s/services")
const RunService = Services.RunService
const Player = Services.LocalPlayer

const Movement = require("@s/movement/walk")
const Stopped = Movement.Stopped
const Jump = Movement.Jump
const Kinematics = require("@s/movement/pathfinding/kinematics")

const function Reset(_target: Vector3): boolean
	State.Humanoid.Health = 0
	Player.CharacterAdded:Wait()

	task.wait(1)
	return not Stopped(State.Humanoid)
end

const function jump_to(target: Vector3, coconut: boolean): boolean
	const humanoid, root = State.Humanoid, State.Root
	const x, y, z = target.X, target.Y, target.Z + (if coconut then 10 else 0)
	const start_pos = root.Position
	const init_dist = math.sqrt((x - start_pos.X) ^ 2 + (z - start_pos.Z) ^ 2)
	const timeout = Kinematics.EdgeTimeout(init_dist, humanoid.WalkSpeed, 2.0, 5.0)
	const end_time = os.clock() + timeout

	while not Stopped(humanoid) and os.clock() < end_time do
		const pos = root.Position
		const height = math.abs(pos.Y - y)

		const dx = x - pos.X
		const dz = z - pos.Z
		const distance = dx * dx + dz * dz
		const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		const arrive_r = 4 + math.clamp((ws - 40) * 0.04, 0, 2)

		if
			coconut and height < 2 and humanoid:GetState() == Enum.HumanoidStateType.Landed
			or not coconut and distance < arrive_r * arrive_r
		then
			return true
		end

		if coconut or height > 2 then
			Jump()
		end

		if distance > 1e-4 then
			const inv = 1 / math.sqrt(distance)
			humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
		else
			humanoid:Move(Vector3.zero, false)
		end
		RunService.PreRender:Wait()
	end

	return false
end

const function MultiJump(target: Vector3): boolean
	return jump_to(target, false)
end

const function CoconutJump(target: Vector3): boolean
	return jump_to(target, true)
end

return {
	Reset = Reset,
	MultiJump = MultiJump,
	CoconutJump = CoconutJump,
}
