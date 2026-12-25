const Manager = require("@s/core/manager")
const StateConfig = require("@s/core/config").Values
const Remotes = require("@s/remotes")
const Progression = require("@s/features/progression")

Manager.Add("progression", function()
	if StateConfig["prog"] ~= true then
		Manager.EnabledTasks.progression = nil
		return true
	end
	const ok, cache = pcall(Remotes.Cache)
	if ok and type(cache) == "table" then
		Progression.TryStepProgression(cache)
	end
	return true
end)

if StateConfig["prog"] == true then
	Manager.EnabledTasks.progression = true
end

return true