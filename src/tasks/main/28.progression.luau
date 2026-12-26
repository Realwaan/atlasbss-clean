const Manager = require("@s/core/manager")
const StateConfig = require("@s/core/config").Values
const Remotes = require("@s/remotes")
const Progression = require("@s/features/progression")

const CHECK_INTERVAL = 5
local last_check = -math.huge

Manager.Add("progression", function()
	if StateConfig["prog"] ~= true then
		Manager.EnabledTasks.progression = nil
		last_check = -math.huge
		return true
	end
	const now = os.clock()
	if (now - last_check) < CHECK_INTERVAL then
		return true
	end
	last_check = now
	const ok, cache = pcall(Remotes.Cache)
	if ok and type(cache) == "table" then
		if Progression.TryStepProgression(cache) then
			last_check = -math.huge
		end
	end
	return true
end)

if StateConfig["prog"] == true then
	Manager.EnabledTasks.progression = true
end

return true