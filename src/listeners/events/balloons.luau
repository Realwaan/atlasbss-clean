const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State

const Listeners = require("@s/core/listeners")
const PlayerName = require("@s/services").LocalPlayer.Name

const Items = require("@s/listeners/state").Items
const Balloons = Items.Balloon

const function added(instance: Instance)
	-- stylua: ignore start
	const name = instance:WaitForChild("PlayerName", 2)
	if not name or not name:IsA("StringValue") or name.Value ~= PlayerName or not State.Active then return end

	const body = instance:WaitForChild("BalloonBody", 2)
	if not body or not body:IsA("Part") or not State.Active then return end
	-- stylua: ignore end

	if StateConfig.hide_balloons == true then
		pcall(function()
			body.LocalTransparencyModifier = 1
		end)
	end

	Balloons[instance] = {
		Body = body,
	}
end

const function removed(instance: Instance)
	Balloons[instance] = nil
end

return function(enabled: Types.ConfigValue?)
	if enabled == true and not Listeners.Get("balloons1") then
		const bf = if workspace then workspace:FindFirstChild("Balloons") else nil
		const balloons = if bf then bf:FindFirstChild("FieldBalloons") else nil

		if balloons then
			Listeners.Add("balloons1", balloons.ChildAdded:Connect(added))
			Listeners.Add("balloons2", balloons.ChildRemoved:Connect(removed))
			for _, child in balloons:GetChildren() do
				task.spawn(added, child)
			end
		end
	elseif
		enabled ~= true
		and not StateConfig.balloons
		and not StateConfig.face_balloons
		and not StateConfig.face_gballoons
		and not StateConfig.hide_balloons
	then
		Listeners.Disconnect("balloons1")
		Listeners.Disconnect("balloons2")
		table.clear(Balloons)
	end
end
