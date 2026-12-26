const Types = require("@s/types")
const State = require("@s/state")
const ConfigValues = require("@s/core/config").Values
const TweenTo = require("@s/movement/tween").TweenTo
const RunService = require("@s/services").RunService
const PreRender = RunService.PreRender
const Heartbeat = RunService.Heartbeat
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
	const tx, tz = target.X, target.Z

	const start = os.clock()
	local win_dt = 0
	local win_start_dist: number? = nil
	local last_ws = -1
	local eff_r_sq = base_r * base_r
	local position = root.Position

	while true do
		if context.Cancelled or context.Cancelled2 or not bucket[target] then
			return false
		end

		const dx = tx - position.X
		const dz = tz - position.Z
		const distance = dx * dx + dz * dz
		const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		if ws ~= last_ws then
			last_ws = ws
			const eff_r = base_r + math.clamp((ws - 40) * 0.04, 0, 2)
			eff_r_sq = eff_r * eff_r
		end

		if distance < eff_r_sq then
			break
		end

		if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true then
			const stand_y = if State.FieldPosition then State.FieldPosition.Y + 3.0 else position.Y
			const ok = TweenTo(
				Vector3.new(tx, stand_y, tz),
				ConfigValues["tween_speed"],
				false,
				true,
				function()
					return context.Cancelled == true or context.Cancelled2 == true or not bucket[target]
				end
			)
			if not ok then
				return false
			end
			position = root.Position
			continue
		end

		if distance > 0 then
			const inv = 1 / math.sqrt(distance)
			humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
		else
			humanoid:Move(Vector3.zero, false)
		end
		const dt = PreRender:Wait()

		position = root.Position
		if os.clock() - start > 0.2 then
			if win_start_dist == nil then
				const cdx = tx - position.X
				const cdz = tz - position.Z
				win_start_dist = math.sqrt(cdx * cdx + cdz * cdz)
				win_dt = 0
			else
				win_dt += dt
				if win_dt >= STUCK_WINDOW then
					const cdx = tx - position.X
					const cdz = tz - position.Z
					const cur_dist = math.sqrt(cdx * cdx + cdz * cdz)
					const expected = math.max(1.5, ws * 0.12) * win_dt
					if (win_start_dist - cur_dist) < expected then
						return true
					end
					win_start_dist = cur_dist
					win_dt = 0
				end
			end
		else
			win_start_dist = nil
			win_dt = 0
		end
	end

	while not context.Cancelled and not context.Cancelled2 and bucket[target] do
		if disable_movement then
			humanoid:Move(Vector3.zero, false)
			PreRender:Wait()
		else
			Heartbeat:Wait()
		end
	end

	return true
end
