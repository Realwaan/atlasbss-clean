const State = require("@s/state")

const Walk = require("@s/movement/walk")
const Stopped = Walk.Stopped
const WalkTo = Walk.WalkTo
const Jump = Walk.Jump
const Kinematics = require("@s/movement/pathfinding/kinematics")

const START = Vector3.new(219, 4, 125)
const FLOWER_START = Vector3.new(227, 4, 120)
const FLOWER_EDGE = Vector3.new(219, 18, 132)

return function(target: Vector3): boolean
	const humanoid, root = State.Humanoid, State.Root
	const flower = workspace.Decorations.Misc:FindFirstChild("Blue Flower 5")

	if not WalkTo(humanoid, root, if flower then FLOWER_START else START, 2, false, nil, nil, false, true) then
		return false
	end

	-- stylua: ignore start
	const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
	task.wait(math.clamp(0.25 + (ws - 30) * 0.003, 0.2, 0.45))
	if Stopped(humanoid) then return false end
	Jump()
	-- stylua: ignore end

	if flower and not WalkTo(humanoid, root, FLOWER_EDGE, 2, false, nil, nil, false, true) then
		return false
	end

	return WalkTo(humanoid, root, target, 2, false, nil, nil, false, true)
end
