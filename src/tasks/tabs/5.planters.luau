const Tasks = require("@s/core/tasks")
const Config = require("@s/core/config")
const GetUpdateEvent = Config.GetUpdateEvent
const Remotes = require("@s/remotes")

const updaters = {
	GetUpdateEvent("planter_timer_1"),
	GetUpdateEvent("planter_timer_2"),
	GetUpdateEvent("planter_timer_3"),
}

if not updaters[1] and not updaters[2] and not updaters[3] then
	return false
end

Tasks.Add("planter_timers", function()
	while true do
		const active = {}
		if type(debug) == "table" and type(debug.getupvalue) == "function" then
			const ok, list = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
			if ok and type(list) == "table" then
				for _, p in list do
					if type(p) == "table" and p.Type and p.Active ~= false and not p.Collected then
						table.insert(active, p)
					end
				end
			end
		end

		for i = 1, 3 do
			const update = updaters[i]
			if update then
				const p = active[i]
				if p then
					const pct = if type(p.GrowthPercent) == "number"
						then `{math.clamp(math.floor(p.GrowthPercent * 100), 0, 100)}%`
						else "?"
					update(`Planter {i}: {tostring(p.Type)} ({pct})`)
				else
					update(`Planter {i}: Empty`)
				end
			end
		end

		task.wait(1)
	end
end)

return true
