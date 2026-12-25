const Config = require("@s/core/config")
const OnChange = Config.OnChange
const StateConfig = Config.Values
const Manager = require("@s/core/manager")
const State = require("@s/state")
const RBC = require("@s/features/rbc")
const Amulets = require("@s/features/amulets")
const RbcEventsToggle = require("@s/listeners/events/rbc")
const RbcMobsToggle = require("@s/listeners/functions/rbc_mobs")

const function sync_rbc(enabled: boolean)
	pcall(RbcEventsToggle, enabled)
	pcall(RbcMobsToggle, enabled or StateConfig["hide_bees"] == true or StateConfig["roboparty"] == true)
	if enabled then
		pcall(Amulets.StartListener)
	end
	Manager.Cancel("rbc", enabled, State.Task1, "Cancelled", true)
end

OnChange("rbc_enabled", function(value)
	sync_rbc(value == true)
end)

OnChange("rbc_preset", function(value)
	if type(value) == "string" then
		RBC.ApplyPreset(value)
	end
end)

OnChange("amulet_cog", function(value)
	if value == true then
		pcall(Amulets.StartListener)
	end
end)

if StateConfig["rbc_enabled"] == true then
	sync_rbc(true)
elseif StateConfig["amulet_cog"] == true then
	pcall(Amulets.StartListener)
end

return true