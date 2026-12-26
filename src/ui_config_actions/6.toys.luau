const Config = require("@s/core/config")
const OnChange = Config.OnChange
const StateConfig = Config.State
const GetUpdateEvent = Config.GetUpdateEvent

const State = require("@s/state")
const Manager = require("@s/core/manager")
const Remotes = require("@s/remotes")
const Player = require("@s/services").LocalPlayer
const Format = require("@s/utils/format")
const FormatNum = Format.FormatNum
const FormatTime = Format.FormatTime
const Amulets = require("@s/features/amulets")
const Beequips = require("@s/features/beequips")
const Progression = require("@s/features/progression")
const HiveCells = require("@s/utils/hive_cells")

const GINGERBREAD_COOLDOWN = 7200 -- 2 hours per gingerbread bear
const STAR_AMULET_SINGLE_COST = 10_000_000_000
const STAR_AMULET_DOUBLE_COST = 500_000_000_000

OnChange("toys_enabled", function(value)
	if type(value) == "boolean" then
		Manager.Cancel("toys", value, State.Task1, "Cancelled", true)
	end
end)

OnChange("check_gingerbread_house", function()
	const notify = assert(State.Notify)
	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" or type(cache.ToyTimes) ~= "table" then
		notify("Gingerbread House", "Unable to read toy cooldown cache", { Type = "error" })
		return
	end

	const last = cache.ToyTimes["Gingerbread House"]
	if type(last) ~= "number" then
		notify("Gingerbread House", "No Gingerbread House timestamp recorded yet", { Type = "info" })
		return
	end

	const elapsed = math.max(0, workspace:GetServerTimeNow() - last)
	const ready_bears = math.floor(elapsed / GINGERBREAD_COOLDOWN)
	const next_in = GINGERBREAD_COOLDOWN - (elapsed % GINGERBREAD_COOLDOWN)
	notify("Gingerbread House", `Ready: {ready_bears} bear(s) | Next in {FormatTime(next_in)}`, { Type = "success" })
end)

OnChange("windshrine_check_favour", function()
	const notify = assert(State.Notify)
	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		notify("Wind Shrine", "Unable to read Wind Shrine cache", { Type = "error" })
		return
	end

	const shrine = (cache :: any).WindShrine
	const favor = if type(shrine) == "table" then (shrine.Favor or shrine.Favour) else (cache :: any).WindShrineFavor
	if type(favor) ~= "number" then
		notify("Wind Shrine", "BSS keeps Wind Shrine favor server-side (not exposed in client cache)", { Type = "info" })
		return
	end

	notify("Wind Shrine Favor", `Current Favor: {FormatNum(favor)}`, { Type = "success" })
end)

OnChange("star_amulet_refresh", function()
	const update = GetUpdateEvent("star_amulet_rolls")
	const ok, honey = pcall(function()
		return Player.CoreStats.Honey.Value
	end)
	if not ok or type(honey) ~= "number" then
		return
	end

	const cost = if StateConfig.star_amulet_double then STAR_AMULET_DOUBLE_COST else STAR_AMULET_SINGLE_COST
	const rolls = math.floor(honey / cost)
	if update then
		update(`Available Rolls: {FormatNum(rolls)}`)
	end
end)

OnChange("hive_refresh_honey", function()
	const update = GetUpdateEvent("hive_honey_needed")
	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" or type((cache :: any).Honeycomb) ~= "table" then
		return
	end

	const target_lvl = if type(StateConfig.hive_target_lvl) == "number"
		then math.clamp(math.floor(StateConfig.hive_target_lvl), 2, 25)
		else 10

	local total_bond_needed = 0
	HiveCells.ForEachCell(cache, function(_c, _r, cell)
		if HiveCells.GetBeeType(cell) then
			total_bond_needed += HiveCells.BondNeededForLevel(cell, target_lvl)
		end
		return false
	end)

	-- 1 Treat = 10 Bond = 10,000 Honey -> 1,000 Honey per Bond (before Bond From Treats bonus)
	const honey_needed = total_bond_needed * 1000
	if update then
		update(`Honey Needed: {FormatNum(honey_needed)}`)
	end
end)

if StateConfig.toys_enabled == true then
	Manager.EnabledTasks.toys = true
end

-- Star Amulet, Hive, Progression, Beequip overlay bindings
OnChange("star_amulet", function(value)
	if value == true then
		pcall(Amulets.StartListener)
	end
	Manager.Cancel("star_amulet", value == true, State.Task1, "Cancelled", true)
end)

const function sync_hive_task()
	const any_hive = StateConfig.hive_gifted_basic == true
		or StateConfig.hive_rj == true
		or StateConfig.hive_mutations == true
		or StateConfig.hive_lvl_up == true
	Manager.Cancel("hive", any_hive, State.Task1, "Cancelled", true)
end

for _, hk in { "hive_gifted_basic", "hive_rj", "hive_mutations", "hive_lvl_up" } do
	OnChange(hk, sync_hive_task)
end

OnChange("bq_real_pot", function()
	pcall(Beequips.SyncInspectorOverlays)
end)

OnChange("bq_wax_predictor", function()
	pcall(Beequips.SyncInspectorOverlays)
end)

OnChange("prog", function(value)
	Manager.Cancel("progression", value == true, State.Task1, "Cancelled", true)
	if value == true then
		Progression.ClearBackoff()
	end
	const ok, cache = pcall(Remotes.Cache)
	if ok and type(cache) == "table" then
		Progression.RefreshLabels(cache)
	end
end)

OnChange("prog_import", function(value)
	const notify = State.Notify
	if type(value) ~= "string" or value == "" then
		return
	end
	const ok, msg = Progression.ImportRoute(value)
	if notify then
		notify("Auto Progression", msg, { Type = if ok then "success" else "error" })
	end
	const cok, cache = pcall(Remotes.Cache)
	if ok and cok and type(cache) == "table" then
		Progression.RefreshLabels(cache)
	end
end)

OnChange("prog_export", function()
	const notify = State.Notify
	const json = Progression.ExportRoute()
	const ok, err = pcall(setclipboard, json)
	if notify then
		if ok then
			notify("Auto Progression", "Exported route JSON to clipboard", { Type = "success" })
		else
			notify("Auto Progression", `Clipboard unavailable: {tostring(err)}`, { Type = "error" })
		end
	end
end)

OnChange("prog_reset", function()
	Progression.ResetRoute()
	const cok, cache = pcall(Remotes.Cache)
	if cok and type(cache) == "table" then
		Progression.RefreshLabels(cache)
	end
	if State.Notify then
		State.Notify("Auto Progression", "Reset route to default Blue progression", { Type = "info" })
	end
end)

return true
