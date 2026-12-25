const Config = require("@s/core/config")
const OnChange = Config.OnChange
const Manager = require("@s/core/manager")
const EnabledTasks = Manager.EnabledTasks
const Items = require("@s/listeners/state").Items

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
