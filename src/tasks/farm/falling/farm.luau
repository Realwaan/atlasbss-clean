const Types = require("@s/types")
const State = require("@s/state")
const RunService = require("@s/services").RunService
const Kinematics = require("@s/movement/pathfinding/kinematics")

const STUCK_WINDOW = 0.35

return function<V>(
	context: Types.Context,
	bucket: { read [Vector3]: V? },
	target: Vector3,
	range_sq: number,
	disable_movement: boolean?
): boolean
	const root, humanoid = State.Root, State.Humanoid
	const base_r = math.sqrt(math.max(range_sq, 1))

	const start = os.clock()
	local win_dt = 0
	local win_start_dist: number? = nil

	while true do
		if context.Cancelled or context.Cancelled2 or not bucket[target] then
			return false
		end

		const position = root.Position
		const dx = target.X - position.X
		const dz = target.Z - position.Z
		const distance = dx * dx + dz * dz
		const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		const eff_r = base_r + math.clamp((ws - 40) * 0.04, 0, 2)

		if distance < eff_r * eff_r then
			break
		end

		humanoid:Move(Vector3.new(dx, 0, dz).Unit, false)
		const dt = RunService.PreRender:Wait()

		const current = root.Position
		const cur_dist = math.sqrt((target.X - current.X) ^ 2 + (target.Z - current.Z) ^ 2)

		if os.clock() - start > 0.2 then
			if win_start_dist == nil then
				win_start_dist = cur_dist
				win_dt = 0
			else
				win_dt += dt
				if win_dt >= STUCK_WINDOW then
					const expected = math.max(1.5, ws * 0.12) * win_dt
					if (win_start_dist - cur_dist) < expected then
						return true
					end
					win_start_dist = cur_dist
					win_dt = 0
				end
			end
		else
			win_start_dist = cur_dist
			win_dt = 0
		end
	end

	while not context.Cancelled and not context.Cancelled2 and bucket[target] do
		if disable_movement then
			humanoid:Move(Vector3.zero, false)
			RunService.PreRender:Wait()
		else
			RunService.Heartbeat:Wait()
		end
	end

	return true
end
