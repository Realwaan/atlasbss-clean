const State = require("@s/state")
const Services = require("@s/services")
const PreRender = Services.RunService.PreRender
const WaitWhile = Services.WaitWhile
const UseToy = require("@s/movement/pathfinding/paths/toys")
const Kinematics = require("@s/movement/pathfinding/kinematics")

const Walk = require("@s/movement/walk")
const DistanceSq = Walk.HorizontalDistanceSquared
const Stopped = Walk.Stopped
const InAir = Walk.InAir
const WaitUntilLanded = Walk.WaitUntilLanded

return function(target: Vector3, delay: number, duration: number): boolean
	if not UseToy("Red Cannon") then
		return false
	end

	const character = State.Character
	const humanoid = State.Humanoid
	const root = State.Root

	if duration == 0 then
		-- stylua: ignore
		WaitWhile(function()
			return DistanceSq(root.Position, target) > 16
				and not Stopped(humanoid)
		end, delay)
		if Stopped(humanoid) or not WaitUntilLanded(character, humanoid) then
			return false
		end
		return DistanceSq(root.Position, target) <= 30 * 30
	else
		task.wait(delay)

		if Stopped(humanoid) then
			return false
		end

		humanoid.Jump = true
		humanoid.Jump = false
		humanoid.Jump = true
		humanoid.Jump = false

		const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		local remaining = duration * math.clamp(36 / ws, 0.85, 1.35)
		const tx, ty, tz = target.X, target.Y, target.Z

		while not Stopped(humanoid) and remaining > 0 do
			const pos = root.Position
			const dx, dz = tx - pos.X, tz - pos.Z
			const dist_sq = dx * dx + dz * dz
			const cur_ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
			const arrive_r = 4 + math.clamp((cur_ws - 40) * 0.05, 0, 2.5)

			if dist_sq < arrive_r * arrive_r or (pos.Y <= ty + 4 and dist_sq < 196) or not InAir(character, humanoid) then
				break
			end

			humanoid:Move(Vector3.new(dx, 0, dz).Unit, false)
			remaining -= PreRender:Wait()
		end

		if Stopped(humanoid) then
			return false
		end

		humanoid.Jump = true
	end

	return WaitUntilLanded(character, humanoid)
end
