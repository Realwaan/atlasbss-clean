const Tasks = require("@s/core/tasks")
const Config = require("@s/core/config")
const GetUpdateEvent = Config.GetUpdateEvent
const Remotes = require("@s/remotes")
const FormatTime = require("@s/utils/format").FormatTime

const BOSSES = {
	{ Id = "boss_commando", Label = "Commando Chick", Spawner = "Commando Chick" },
	{ Id = "boss_crab", Label = "Coconut Crab", Spawner = "CoconutCrab" },
	{ Id = "boss_tunnel", Label = "Tunnel Bear", Spawner = "TunnelBear" },
	{ Id = "boss_kingbeetle", Label = "King Beetle", Spawner = "King Beetle Cave" },
	{ Id = "boss_snail", Label = "Stump Snail", Spawner = "StumpSnail" },
}

const updaters = {}
for _, boss in BOSSES do
	const fn = GetUpdateEvent(boss.Id)
	if fn then
		table.insert(updaters, {
			Label = boss.Label,
			Spawner = boss.Spawner,
			Update = fn,
		})
	end
end

if #updaters == 0 then
	return false
end

Tasks.Add("combat_timers", function()
	while true do
		for _, entry in updaters do
			const remaining = Remotes.GetMobCooldown(entry.Spawner)
			if remaining == nil then
				entry.Update(`{entry.Label}: ?`)
			elseif remaining <= 0 then
				entry.Update(`{entry.Label}: Ready`)
			else
				entry.Update(`{entry.Label}: {FormatTime(remaining)}`)
			end
		end
		task.wait(1)
	end
end)

return true
