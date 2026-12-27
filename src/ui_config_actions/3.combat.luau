const Config = require("@s/core/config")
const OnChange = Config.OnChange
const StateConfig = Config.Values
const Manager = require("@s/core/manager")
const EnabledTasks = Manager.EnabledTasks
const State = require("@s/state")
const Items = require("@s/listeners/state").Items
const Amulets = require("@s/features/amulets")
const RbcMobsToggle = require("@s/listeners/functions/rbc_mobs")

const COMBAT_KEYS = {
	"ladybug",
	"beetle",
	"spider",
	"mantis",
	"scorpion",
	"werewolf",
	"tunnel_bear",
	"king_beetle",
	"crab",
	"snail",
	"mondo",
	"snowbear",
	"roboparty",
	"roboparty_spawn",
}

const function sync_combat_task()
	local any_on = false
	for _, k in COMBAT_KEYS do
		if StateConfig[k] == true then
			any_on = true
			break
		end
	end
	Manager.Cancel("combat", any_on, State.Task1, "Cancelled", true)
	pcall(RbcMobsToggle, StateConfig["hide_bees"] == true or StateConfig["roboparty"] == true or StateConfig["rbc_enabled"] == true)
end

for _, k in COMBAT_KEYS do
	OnChange(k, sync_combat_task)
end

const function sync_windy_task()
	const active = StateConfig["windy"] == true or StateConfig["vials_donate"] == true
	Manager.Cancel("windy", active, State.Task1, "Cancelled", true)
end

OnChange("windy", sync_windy_task)
OnChange("vials_donate", sync_windy_task)

OnChange("ant", function(value)
	const want = value == true or (StateConfig["quest_enabled"] == true and StateConfig["quest_ants"] == true)
	Manager.Cancel("antchallenge", want, State.Task1, "Cancelled", true)
end)

for _, ak in { "amulet_kb", "amulet_snail", "amulet_ant" } do
	OnChange(ak, function(value)
		if value == true then
			pcall(Amulets.StartListener)
		end
	end)
end

if StateConfig["amulet_kb"] == true or StateConfig["amulet_snail"] == true or StateConfig["amulet_ant"] == true then
	pcall(Amulets.StartListener)
end

OnChange("avoid_mobs", function(value)
	if not value then
		EnabledTasks.avoidmobs = nil
	end
end)

OnChange("vicious", function(value)
	if not value then
		EnabledTasks.vicious = nil
	elseif Items.Vicious then
		EnabledTasks.vicious = true
	end
end)

OnChange("aphid", function(value)
	if not value then
		EnabledTasks.avoidaphid = nil
	elseif next(Items.Aphid) then
		EnabledTasks.avoidaphid = true
	end
end)

return true
