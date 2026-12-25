const Config = require("@s/core/config")
const OnChange = Config.OnChange
const Manager = require("@s/core/manager")
const State = require("@s/state")
const Remotes = require("@s/remotes")

OnChange("planters_enabled", function(value)
	if type(value) == "boolean" then
		Manager.Cancel("planters", value, State.Task1, "Cancelled", true)
	end
end)

OnChange("planters_rewards_print_timers", function()
	const notify = State.Notify
	const lines = {}
	if type(debug) == "table" and type(debug.getupvalue) == "function" then
		const ok, list = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
		if ok and type(list) == "table" then
			for _, p in list do
				if type(p) == "table" and p.Type and p.Active ~= false and not p.Collected then
					const pct = if type(p.GrowthPercent) == "number"
						then `{math.clamp(math.floor(p.GrowthPercent * 100), 0, 100)}%`
						else "?"
					table.insert(lines, `{tostring(p.Type)}: {pct}`)
				end
			end
		end
	end

	const summary = if #lines > 0 then table.concat(lines, " | ") else "No active planters deployed"
	if State.Console then
		State.Console.Log(`Planters: {summary}`)
	end
	if notify then
		notify("Active Planters", summary, { Type = "info" })
	end
end)

return true
