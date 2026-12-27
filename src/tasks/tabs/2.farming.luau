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

-- Sync all remaining saved farming/face/overlap hooks on boot/autoload
const FaceToggle = require("@s/features/face")
const BalloonsToggle = require("@s/listeners/events/balloons")
const BloomsToggle = require("@s/listeners/functions/blooms")
const DupedToggle = require("@s/listeners/functions/duped")
const MarksToggle = require("@s/listeners/functions/marks")
const AlertsToggle = require("@s/listeners/events/alerts")
const PassivesToggle = require("@s/listeners/events/passives")

pcall(
	BalloonsToggle,
	StateConfig.balloons == true
		or StateConfig.face_balloons == true
		or StateConfig.face_gballoons == true
		or StateConfig.hide_balloons == true
)
pcall(
	FaceToggle,
	StateConfig.face_balloons == true
		or StateConfig.face_gballoons == true
		or StateConfig.face_bubbles == true
		or StateConfig.face_gbubbles == true
		or StateConfig.face_blooms == true
		or StateConfig.face_center == true
		or StateConfig.face_fires == true
)
pcall(
	MarksToggle,
	StateConfig.marks == true
		or StateConfig.precise_mark == true
		or StateConfig.precise_mark_stand == true
		or StateConfig.hide_marks == true
)
pcall(
	BloomsToggle,
	StateConfig.blooms == true
		or StateConfig.quest_near_blooms == true
		or StateConfig.face_blooms == true
		or StateConfig.hide_blooms == true
)
if StateConfig.blooms == true or StateConfig.quest_near_blooms == true then
	Manager.EnabledTasks.blooms = true
end
pcall(
	DupedToggle,
	StateConfig.duped_tokens == true
		or StateConfig.quest_duped_tokens == true
		or StateConfig.hide_duped_tokens == true
)
pcall(AlertsToggle, StateConfig.duped_tokens == true or StateConfig.quest_duped_tokens == true)
pcall(PassivesToggle, StateConfig.xflame == true or StateConfig.scorching == true)
Manager.EnabledTasks.interrupt = if StateConfig.scorching == true or StateConfig.pop_star == true or StateConfig.gummy_star == true then true else nil
Manager.EnabledTasks.overlap = if StateConfig.balloons == true or StateConfig.marks == true then true else nil

if type(StateConfig.follow) == "string" and StateConfig.follow ~= "" and StateConfig.follow ~= "None" then
	Manager.EnabledTasks.follow = true
end

return true
