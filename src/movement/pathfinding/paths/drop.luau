const State = require("@s/state")
const WAIT_OFFSET = Vector3.new(0, 0, 2)

const Walk = require("@s/movement/walk")
const Stopped = Walk.Stopped
const MoveTowardFor = Walk.MoveTowardFor
const Jump = Walk.Jump
const WaitUntilLanded = Walk.WaitUntilLanded
const Kinematics = require("@s/movement/pathfinding/kinematics")

const function DropWait(_target: Vector3): boolean
	task.wait(0.5)
	return WaitUntilLanded(State.Character, State.Humanoid)
end

const function TunnelBearDrop(target: Vector3): boolean
	task.wait(0.2)
	const humanoid, root = State.Humanoid, State.Root
	const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
	const leg = math.clamp(0.2 * (32 / ws), 0.1, 0.35)
	return MoveTowardFor(humanoid, root, target, leg) and MoveTowardFor(humanoid, root, target + WAIT_OFFSET, leg)
end

const function Night(target: Vector3): boolean
	const character, humanoid, root = State.Character, State.Humanoid, State.Root
	task.wait(0.25)

	if Stopped(humanoid) then
		return false
	end

	const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
	const hold = math.clamp(32 / ws, 0.45, 1.35)
	Jump()
	return MoveTowardFor(humanoid, root, target, hold) and WaitUntilLanded(character, humanoid)
end

return {
	DropWait = DropWait,
	TunnelBearDrop = TunnelBearDrop,
	Night = Night,
}
