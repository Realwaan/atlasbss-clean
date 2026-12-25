const Config = require("@s/core/config")
const OnChange = Config.OnChange
const StateConfig = Config.State
const Manager = require("@s/core/manager")
const State = require("@s/state")

const function sync_quests_task()
	const claim = StateConfig.quest_claim
	const active = StateConfig.quest_enabled == true or (type(claim) == "table" and next(claim) ~= nil)
	Manager.Cancel("quests", active, State.Task1, "Cancelled", true)
end

OnChange("quest_enabled", sync_quests_task)
OnChange("quest_claim", sync_quests_task)

return true
