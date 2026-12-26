const Types = require("@s/types")
const Tasks = require("@s/core/tasks")
const Manager = require("@s/core/manager")

const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Remotes = require("@s/remotes")
const SecureCall = Remotes.SecureCall

const LocalCollect = Remotes.LocalCollect
const ClickManager = Remotes.ClickManager

const function autofarm(value: Types.ConfigValue?)
	Context.Cancelled = true

	if type(value) == "boolean" then
		Manager.Cancel("sprinklers", value, State.Task2, "Cancelled2", true)
	end

	if value and not Tasks.Get("autodig") then
		Tasks.Add("autodig", function()
			while true do
				if State.StopDig then
					task.wait(0.1)
					continue
				end

				SecureCall(LocalCollect.Run, ClickManager)
				const t = SecureCall(LocalCollect.GetCollectorCooldown, ClickManager)
				task.wait(t)
			end
		end)
	elseif not value then
		Tasks.Cancel("autodig")
	end
end

Config.OnChange("autofarm", autofarm)
autofarm(StateConfig.autofarm)

-- These listeners have to start even when the saved value equals the schema default.
const Clouds = require("@s/listeners/events/clouds")
const Flowers = require("@s/listeners/events/flowers")
const Sprouts = require("@s/listeners/events/sprouts")
const function sync_clouds()
	Clouds(StateConfig.clouds == true)
end
const function sync_leaves()
	Flowers(StateConfig.leaves == true)
end
Config.OnChange("clouds", sync_clouds)
Config.OnChange("leaves", sync_leaves)
Config.OnChange("sprouts_enabled", Sprouts)
Config.OnChange("sprouts_plant", Sprouts)
sync_clouds()
sync_leaves()
Sprouts()

if type(StateConfig.follow) == "string" and StateConfig.follow ~= "" and StateConfig.follow ~= "None" then
	Manager.EnabledTasks.follow = true
end

return true
