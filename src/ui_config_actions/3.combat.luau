const Config = require("@s/core/config")
const OnChange = Config.OnChange
const StateConfig = Config.Values
const Manager = require("@s/core/manager")
const EnabledTasks = Manager.EnabledTasks
const State = require("@s/state")
const Items = require("@s/listeners/state").Items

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
end

for _, k in COMBAT_KEYS do
	OnChange(k, sync_combat_task)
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
