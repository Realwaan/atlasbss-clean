const Manager = require("@s/core/manager")
const State = require("@s/state")
const StateConfig = require("@s/core/config").Values
const Remotes = require("@s/remotes")
const Hive = require("@s/features/hive")

const function any_hive_enabled(): boolean
	return StateConfig["hive_gifted_basic"] == true
		or StateConfig["hive_rj"] == true
		or StateConfig["hive_mutations"] == true
		or StateConfig["hive_lvl_up"] == true
end

const IDLE_RETRY_INTERVAL = 2
local idle_until = 0

Manager.Add("hive", function()
	if not any_hive_enabled() then
		Manager.EnabledTasks.hive = nil
		idle_until = 0
		return true
	end

	const now = os.clock()
	if now < idle_until then
		return true
	end

	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		idle_until = now + IDLE_RETRY_INTERVAL
		return true
	end

	if State.Console then
		State.Console.Status(true, "Running Hive Automation")
	end

	if Hive.StepGiftedBasic(cache) or Hive.StepAutoRJ(cache) or Hive.StepMutations(cache) or Hive.StepLevelUpHive(cache) then
		idle_until = 0
		return true
	end
	idle_until = now + IDLE_RETRY_INTERVAL
	return true
end)

if any_hive_enabled() then
	Manager.EnabledTasks.hive = true
end

return {
	AnyHiveEnabled = any_hive_enabled,
}