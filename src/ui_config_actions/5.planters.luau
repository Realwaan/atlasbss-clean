const Config = require("@s/core/config")
const OnChange = Config.OnChange
const Manager = require("@s/core/manager")
const State = require("@s/state")
const Remotes = require("@s/remotes")

const NECTAR_PRESETS: { [string]: { [string]: { Enabled: boolean, Prio: number, Min: number } } } = {
	Blue = {
		comforting = { Enabled = true, Prio = 1, Min = 20 },
		motivating = { Enabled = true, Prio = 2, Min = 18 },
		satisfying = { Enabled = true, Prio = 3, Min = 16 },
		refreshing = { Enabled = true, Prio = 4, Min = 12 },
		invigorating = { Enabled = false, Prio = 5, Min = 8 },
	},
	Red = {
		invigorating = { Enabled = true, Prio = 1, Min = 20 },
		refreshing = { Enabled = true, Prio = 2, Min = 18 },
		motivating = { Enabled = true, Prio = 3, Min = 16 },
		satisfying = { Enabled = true, Prio = 4, Min = 12 },
		comforting = { Enabled = false, Prio = 5, Min = 8 },
	},
	White = {
		satisfying = { Enabled = true, Prio = 1, Min = 20 },
		motivating = { Enabled = true, Prio = 2, Min = 18 },
		comforting = { Enabled = true, Prio = 3, Min = 16 },
		refreshing = { Enabled = true, Prio = 4, Min = 14 },
		invigorating = { Enabled = true, Prio = 5, Min = 10 },
	},
}

OnChange("planters_enabled", function(value)
	if type(value) == "boolean" then
		Manager.Cancel("planters", value, State.Task1, "Cancelled", true)
	end
end)

OnChange("planters_nectar_preset", function(value)
	if type(value) ~= "string" then
		return
	end
	const preset = NECTAR_PRESETS[value]
	if not preset then
		return
	end
	for key, spec in preset do
		Config.Set(`planters_nectar_{key}`, spec.Enabled, true)
		Config.Set(`planters_nectar_{key}_p`, spec.Prio, true)
		Config.Set(`planters_nectar_{key}_min`, spec.Min, true)
	end
end)

OnChange("planters_rewards_enabled", function(value)
	if value == true and Config.Values["planters_enabled"] == true then
		Manager.EnabledTasks.planters = true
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
	local wax_summary = ""
	const ok_p, planters_mod = pcall(require, "@s/tasks/main/22.planters")
	if ok_p and type(planters_mod) == "table" and type(planters_mod.GetMonthlyRewardSummary) == "function" then
		const ok_w, wtxt = pcall(planters_mod.GetMonthlyRewardSummary)
		if ok_w and type(wtxt) == "string" then
			wax_summary = wtxt
		end
	end
	if State.Console then
		State.Console.Log(`Planters: {summary}`)
		if wax_summary ~= "" then
			State.Console.Log(`Planter Monthly Rewards: {wax_summary}`)
		end
	end
	if notify then
		const body = if wax_summary ~= "" then `{summary}\n{wax_summary}` else summary
		notify("Planter Timers", body, { Type = "info" })
	end
end)

return true
