const Manager = require("@s/core/manager")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Items = require("@s/listeners/state").Items
const Player = require("@s/services").LocalPlayer
const FindField = require("@s/movement/field").Find
const AvoidContext = require("@s/tasks/farm/avoid/settings")
const CombatKite = require("@s/features/combat_kite")

Manager.Add("avoidmobs", function(context)
	if not StateConfig.avoid_mobs then
		Manager.EnabledTasks.avoidmobs = nil
		return true
	end

	const field = State.FieldName
	if not field then
		return true
	end

	const player_pos = if State.Root then State.Root.Position else nil
	const prx = if player_pos then player_pos.X else 0
	const pry = if player_pos then player_pos.Y else 0
	const prz = if player_pos then player_pos.Z else 0
	const prior_ignore_convert = context.IgnoreConvert
	local found = false
	local nearest_mob_pos: Vector3? = nil
	local nearest_mob_part: BasePart? = nil
	local nearest_mob_spec: CombatKite.MobSpec? = nil
	local nearest_d_sq = math.huge
	for mob in Items.Mob do
		if not mob or not mob.Parent then
			Items.Mob[mob] = nil
			continue
		end

		const target = mob:FindFirstChild("Target")
		if not target or not target:IsA("ObjectValue") or target.Value ~= Player then
			continue
		end

		const root = mob:FindFirstChild("HumanoidRootPart") or mob:FindFirstChildWhichIsA("BasePart")
		if not root or not root:IsA("BasePart") then
			continue
		end

		const rpos = root.Position
		local d_sq = math.huge
		local near_player = false
		if player_pos then
			const dx, dy, dz = prx - rpos.X, pry - rpos.Y, prz - rpos.Z
			d_sq = dx * dx + dy * dy + dz * dz
			near_player = d_sq < 2025
		end
		if near_player or FindField(rpos) == field then
			const spec = CombatKite.GetMobSpec(mob.Name)
			const avoid = AvoidContext(context)
			avoid[root] = spec.AvoidR
			found = true
			if d_sq < nearest_d_sq then
				nearest_d_sq = d_sq
				nearest_mob_pos = rpos
				nearest_mob_part = root
				nearest_mob_spec = spec
			end
		end
	end

	if found then
		const any_ctx = context :: any
		any_ctx.AvoidMobTarget = nearest_mob_pos
		any_ctx.AvoidMobPart = nearest_mob_part
		any_ctx.AvoidMobSpec = nearest_mob_spec
		-- Keep convert unblocked if the nearest targeting mob is well outside immediate danger
		if nearest_d_sq > 900 then
			context.IgnoreConvert = prior_ignore_convert
		end
	else
		Manager.EnabledTasks.avoidmobs = nil
	end

	return true
end, true, { "IgnoreField", "IgnoreAvoidMobs" })

return nil
