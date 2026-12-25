const Manager = require("@s/core/manager")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Items = require("@s/listeners/state").Items
const Player = require("@s/services").LocalPlayer
const FindField = require("@s/movement/field").Find
const AvoidContext = require("@s/tasks/farm/avoid/settings")

const MOB_AVOID_RADIUS = 22

Manager.Add("avoidmobs", function(context)
	if not StateConfig.avoid_mobs then
		Manager.EnabledTasks.avoidmobs = nil
		return true
	end

	const field = State.FieldName
	if not field then
		return true
	end

	local found = false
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

		const mob_field = FindField(root.Position)
		if mob_field == field or (State.Root and (State.Root.Position - root.Position).Magnitude < 45) then
			const avoid = AvoidContext(context)
			avoid[root] = MOB_AVOID_RADIUS
			found = true
		end
	end

	if not found then
		Manager.EnabledTasks.avoidmobs = nil
	end

	return true
end, true, { "IgnoreField", "IgnoreAvoidMobs" })

return nil
