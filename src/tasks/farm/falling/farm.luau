const Types = require("@s/types")
const State = require("@s/state")
const ConfigValues = require("@s/core/config").Values
const GlideTo = require("@s/movement/tween").GlideTo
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
	const eff_r_sq = base_r * base_r
	const tx, tz = target.X, target.Z

	const start = os.clock()
	local win_dt = 0
	local win_start_dist: number? = nil
	local last_move_scale = 1.0
	local position = root.Position

	while true do
		if context.Cancelled or context.Cancelled2 or not bucket[target] then
			return false
		end

		const dx = tx - position.X
		const dz = tz - position.Z
		const distance = dx * dx + dz * dz
		const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)

		if distance < eff_r_sq then
			break
		end

		if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true then
			const stand_y = if State.FieldPosition then State.FieldPosition.Y + 3.0 else position.Y
			const ok = GlideTo(
				Vector3.new(tx, stand_y, tz),
				ConfigValues["tween_speed"],
				function()
					return context.Cancelled == true or context.Cancelled2 == true or not bucket[target]
				end,
				nil,
				true
			)
			if not ok then
				return false
			end
			position = root.Position
			continue
		end

		if distance > 1e-4 then
			const dist = math.sqrt(distance)
			local scale = 1.0
			if ws > 65 then
				const brake_d = math.clamp((ws - 55) * 0.1, 3.0, 6.0)
				if dist < brake_d then
					const min_scale = math.clamp(58 / ws, 0.35, 1.0)
					const t = math.clamp((dist - 2.0) / math.max(brake_d - 2.0, 1.0), 0, 1)
					scale = min_scale + (1.0 - min_scale) * t
				end
			end
			const inv = scale / dist
			humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
			last_move_scale = scale
		else
			humanoid:Move(Vector3.zero, false)
			last_move_scale = 0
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
					const expected = math.max(1.0, ws * math.max(last_move_scale, 0.2) * 0.12) * win_dt
					if (win_start_dist - cur_dist) < expected then
						return false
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
		const cur = root.Position
		const hdx, hdz = tx - cur.X, tz - cur.Z
		const hdist_sq = hdx * hdx + hdz * hdz
		if hdist_sq > eff_r_sq then
			const hdist = math.sqrt(hdist_sq)
			const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
			local scale = 1.0
			if ws > 65 then
				const brake_d = math.clamp((ws - 55) * 0.1, 3.0, 6.0)
				if hdist < brake_d then
					const min_scale = math.clamp(58 / ws, 0.35, 1.0)
					const t = math.clamp((hdist - 2.0) / math.max(brake_d - 2.0, 1.0), 0, 1)
					scale = min_scale + (1.0 - min_scale) * t
				end
			end
			const inv = scale / hdist
			humanoid:Move(Vector3.new(hdx * inv, 0, hdz * inv), false)
			PreRender:Wait()
		elseif disable_movement then
			humanoid:Move(Vector3.zero, false)
			PreRender:Wait()
		else
			humanoid:Move(Vector3.zero, false)
			Heartbeat:Wait()
		end
	end

	return true
end
