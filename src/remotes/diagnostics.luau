const Remotes = require("@s/remotes")
const Services = require("@s/services")
const State = require("@s/state")
const Title = require("@s/build_title")
const Telemetry = require("@s/utils/token_telemetry")

const Player = Services.LocalPlayer

export type CheckStatus = "PASS" | "WARN" | "FAIL"

export type CheckResult = {
	Name: string,
	Status: CheckStatus,
	Detail: string,
}

export type DiagnosticsReport = {
	Results: { CheckResult },
	Passed: number,
	Warned: number,
	Failed: number,
	Total: number,
	Text: string,
}

const EXPECTED_FOLDERS = { "FlowerZones", "Toys", "MonsterSpawners", "Honeycombs", "NPCs" }
const BOSS_SPAWNERS = { "Commando Chick", "CoconutCrab", "TunnelBear", "King Beetle Cave", "StumpSnail" }

local last_report: DiagnosticsReport? = nil

const function count_keys(t: any): number
	if type(t) ~= "table" then
		return 0
	end
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

const function has_identity_api(): boolean
	const get_id = getthreadidentity or getidentity or (type(syn) == "table" and syn.get_thread_identity)
	const set_id = setthreadidentity or setidentity or (type(syn) == "table" and syn.set_thread_identity)
	return type(get_id) == "function" and type(set_id) == "function"
end

const function Run(): DiagnosticsReport
	const results: { CheckResult } = {}

	const function add(name: string, status: CheckStatus, detail: string)
		table.insert(results, { Name = name, Status = status, Detail = detail })
	end

	-- 1. ClientStatCache
	const cache_ok, cache = pcall(Remotes.Cache)
	if cache_ok and type(cache) == "table" then
		const missing_keys = {}
		for _, k in { "ToyTimes", "MonsterTimes", "Eggs", "Quests", "Honeycomb", "Stickers" } do
			if type((cache :: any)[k]) ~= "table" then
				table.insert(missing_keys, k)
			end
		end
		if #missing_keys == 0 then
			add("ClientStatCache", "PASS", "All expected stat tables present")
		else
			add("ClientStatCache", "WARN", `Missing keys: {table.concat(missing_keys, ", ")}`)
		end
	else
		add("ClientStatCache", "FAIL", `Cache() error: {tostring(cache)}`)
	end

	-- 2. BuffTile
	const buff_ok = pcall(Remotes.GetBuffTile, "Comforting Nectar")
	if buff_ok then
		add("BuffTile", "PASS", "GetBuffTile / GetBuffInfo callable")
	else
		add("BuffTile", "FAIL", "GetBuffTile threw error")
	end

	-- 3. Activatables.Toys dry-check (ButtonText only — non-destructive)
	const toys_folder = if workspace then workspace:FindFirstChild("Toys") else nil
	const wc = if toys_folder then toys_folder:FindFirstChild("Wealth Clock") else nil
	if wc then
		const btn_ok, btn_text = pcall(Remotes.Button, "Toys", true, Player, wc)
		if btn_ok and type(btn_text) == "string" then
			add("Activatables.Toys", "PASS", `ButtonText ok ("{btn_text:sub(1, 36)}")`)
		else
			add("Activatables.Toys", "FAIL", `ButtonText failed: {tostring(btn_text)}`)
		end
	else
		add("Activatables.Toys", "WARN", "workspace.Toys['Wealth Clock'] not found")
	end

	-- 4. LocalPlanters upvalue
	if type(debug) == "table" and type(debug.getupvalue) == "function" and type(Remotes.LocalPlanters) == "function" then
		const lp_ok, lp_val = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
		if lp_ok and type(lp_val) == "table" then
			add("LocalPlanters", "PASS", `Upvalue #1 ok ({#lp_val} active planter(s))`)
		else
			add("LocalPlanters", "FAIL", "LocalPlanters upvalue #1 missing or shifted")
		end
	else
		add("LocalPlanters", "WARN", "debug.getupvalue or LocalPlanters unavailable")
	end

	-- 5. Boss spawner cooldowns
	local boss_ok_count = 0
	const boss_missing = {}
	for _, spawner in BOSS_SPAWNERS do
		const ok_cd, cd = pcall(Remotes.GetMobCooldown, spawner)
		if ok_cd and type(cd) == "number" then
			boss_ok_count += 1
		else
			table.insert(boss_missing, spawner)
		end
	end
	if boss_ok_count == #BOSS_SPAWNERS then
		add("Boss Spawners", "PASS", `{boss_ok_count}/{#BOSS_SPAWNERS} cooldowns readable`)
	elseif boss_ok_count > 0 then
		add("Boss Spawners", "WARN", `Missing: {table.concat(boss_missing, ", ")}`)
	else
		add("Boss Spawners", "FAIL", "Unable to read any boss spawner cooldown")
	end

	-- 6. Workspace folders
	const missing_folders = {}
	if workspace then
		for _, fname in EXPECTED_FOLDERS do
			if not workspace:FindFirstChild(fname) then
				table.insert(missing_folders, fname)
			end
		end
	end
	if #missing_folders == 0 then
		add("Workspace Layout", "PASS", `{#EXPECTED_FOLDERS}/{#EXPECTED_FOLDERS} core folders present`)
	else
		add("Workspace Layout", "FAIL", `Missing workspace folders: {table.concat(missing_folders, ", ")}`)
	end

	-- 7. BSS GUI Hierarchy
	const pgui_ok, has_sg, detail_str = pcall(function()
		const sg = Player.PlayerGui:FindFirstChild("ScreenGui")
		if not sg then
			return false, "PlayerGui.ScreenGui missing"
		end
		const npc = sg:FindFirstChild("NPC")
		const mg = sg:FindFirstChild("MinigameLayer")
		if not npc or not mg then
			return false, `Missing: {if not npc then "NPC " else ""}{if not mg then "MinigameLayer" else ""}`
		end
		return true, "ScreenGui.NPC + MinigameLayer present"
	end)
	if pgui_ok and has_sg then
		add("BSS GUI Paths", "PASS", tostring(detail_str))
	else
		add("BSS GUI Paths", "WARN", tostring(detail_str or has_sg))
	end

	-- 8. Static game data tables
	const q_n = count_keys(Remotes.QuestData)
	const npc_n = count_keys(Remotes.NPCData)
	const col_n = count_keys(Remotes.Collectors)
	const st_n = count_keys(Remotes.StickerTypes)
	if q_n > 0 and npc_n > 0 and col_n > 0 then
		add("Game Data Tables", "PASS", `Quests={q_n}, NPCs={npc_n}, Collectors={col_n}, Stickers={st_n}`)
	else
		add("Game Data Tables", "WARN", `Low/empty table(s): Quests={q_n}, NPCs={npc_n}, Collectors={col_n}, Stickers={st_n}`)
	end

	-- 9. Executor APIs
	const missing_apis = {}
	if type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
		table.insert(missing_apis, "debug.getupvalue")
	end
	if type(getconnections) ~= "function" then
		table.insert(missing_apis, "getconnections")
	end
	if type(hookfunction) ~= "function" then
		table.insert(missing_apis, "hookfunction")
	end
	if type(getrenv) ~= "function" then
		table.insert(missing_apis, "getrenv")
	end
	if not has_identity_api() then
		table.insert(missing_apis, "threadidentity")
	end
	if #missing_apis == 0 then
		add("Executor APIs", "PASS", "All required Level-8 APIs available")
	else
		add("Executor APIs", "FAIL", `Missing: {table.concat(missing_apis, ", ")}`)
	end

	-- 10. Filesystem
	if type(isfolder) == "function" and type(isfile) == "function" and type(writefile) == "function" then
		const ok_f, has_f = pcall(isfolder, "atlas")
		if ok_f and has_f then
			add("Filesystem", "PASS", "atlas/ config folder accessible")
		else
			add("Filesystem", "WARN", "atlas/ folder not created yet")
		end
	else
		add("Filesystem", "WARN", "File APIs unavailable (configs won't persist)")
	end

	-- 11. BSS HiveView anti-cheat detection (Tween / WalkSpeed risk)
	local hive_view_active = false
	if type(Remotes.IsHiveViewActive) == "function" then
		const hv_ok, hv_val = pcall(Remotes.IsHiveViewActive)
		hive_view_active = hv_ok and hv_val == true
	else
		const rs = Services.ReplicatedStorage
		if rs and type(rs.FindFirstChild) == "function" then
			const hv_ok, hv_obj = pcall(rs.FindFirstChild, rs, "HiveView")
			hive_view_active = hv_ok and hv_obj ~= nil
		end
	end
	if hive_view_active then
		add(
			"HiveView Anti-Cheat",
			"WARN",
			"ReplicatedStorage.HiveView detected — avoid Tween & Custom WalkSpeed (use walk-only A*)"
		)
	else
		add("HiveView Anti-Cheat", "PASS", "ReplicatedStorage.HiveView absent (legacy movement checks)")
	end

	-- 12. Extended BSS Modules (Badges, Amulets, Wind Shrine, Condenser, Hive, Shops, RBC, Puffshrooms)
	const rs_ext = Services.ReplicatedStorage
	const ext_targets = {
		{ "Badges" },
		{ "LocalNectarCondenser" },
		{ "HoneycombTools" },
		{ "LocalPuffshrooms" },
		{ "Gui", "RewardsPopUp" },
		{ "Gui", "WindShrineGui" },
		{ "Gui", "RoboBearGui" },
		{ "ShopTools", "CyclingShopTools" },
	}
	local ext_found = 0
	const ext_missing = {}
	for _, chain in ext_targets do
		local cur: any = rs_ext
		for _, seg in chain do
			if cur and type(cur.FindFirstChild) == "function" then
				cur = cur:FindFirstChild(seg)
			elseif type(cur) == "table" then
				cur = cur[seg]
			else
				cur = nil
			end
		end
		if cur ~= nil then
			ext_found += 1
		else
			table.insert(ext_missing, table.concat(chain, "."))
		end
	end
	if ext_found == #ext_targets then
		add("Extended BSS Modules", "PASS", `{ext_found}/{#ext_targets} extended modules present`)
	else
		add("Extended BSS Modules", "WARN", `Missing: {table.concat(ext_missing, ", ")}`)
	end

	-- 13. Live Schema Contracts (Honeycomb x/y, ServerOfferReward, StickerStack, RBCUpgrades, Star Generator)
	const contract_issues: { string } = {}
	const evs = Remotes.Events
	const has_offer = if evs and type(evs.FindFirstChild) == "function"
		then evs:FindFirstChild("ServerOfferReward") ~= nil
		elseif type(evs) == "table" then (evs :: any).ServerOfferReward ~= nil
		else false
	if not has_offer then
		table.insert(contract_issues, "Events.ServerOfferReward")
	end
	const star_gen = if toys_folder then toys_folder:FindFirstChild("Supreme Star Amulet Generator") else nil
	if not star_gen then
		table.insert(contract_issues, "Toys['Supreme Star Amulet Generator']")
	end
	const ss_obj = if rs_ext and type(rs_ext.FindFirstChild) == "function"
		then rs_ext:FindFirstChild("StickerStack")
		elseif type(rs_ext) == "table" then (rs_ext :: any).StickerStack
		else nil
	if not ss_obj then
		table.insert(contract_issues, "ReplicatedStorage.StickerStack")
	end
	const rbc_upg_obj = if rs_ext and type(rs_ext.FindFirstChild) == "function"
		then rs_ext:FindFirstChild("RBCUpgrades")
		elseif type(rs_ext) == "table" then (rs_ext :: any).RBCUpgrades
		else nil
	if not rbc_upg_obj then
		table.insert(contract_issues, "ReplicatedStorage.RBCUpgrades")
	end
	if #contract_issues == 0 then
		add("Live Schema Contracts", "PASS", "ServerOfferReward, Star Gen, StickerStack & RBCUpgrades present")
	else
		add("Live Schema Contracts", "WARN", `Missing: {table.concat(contract_issues, ", ")}`)
	end

	-- 14. Token Pickup Telemetry (client-observable Collect/Destroy/End + swept touch, WalkSpeed vs Tween)
	if cache_ok and type(cache) == "table" and Telemetry.GetTotalsDelta(cache) == nil then
		Telemetry.SyncTotalsBaseline(cache)
	end
	const snap = Telemetry.GetSnapshot()
	const summary = Telemetry.FormatSummary(if cache_ok then cache else nil)
	const ws_bad = snap.WalkSpeed.Attempted >= 20
		and ((snap.WalkSpeed.AttemptedConfirmed / snap.WalkSpeed.Attempted) < 0.99
			or (snap.WalkSpeed.Unconfirmed / snap.WalkSpeed.Attempted) >= 0.01
			or (snap.WalkSpeed.SweptTouched >= 20 and snap.WalkSpeed.GhostTouches / snap.WalkSpeed.SweptTouched >= 0.01))
	const tw_bad = snap.Tween.Attempted >= 20
		and ((snap.Tween.AttemptedConfirmed / snap.Tween.Attempted) < 0.99
			or (snap.Tween.Unconfirmed / snap.Tween.Attempted) >= 0.01
			or (snap.Tween.SweptTouched >= 20 and snap.Tween.GhostTouches / snap.Tween.SweptTouched >= 0.01))
	if ws_bad or tw_bad then
		add("Token Pickup Telemetry", "WARN", summary)
	else
		add("Token Pickup Telemetry", "PASS", summary)
	end

	local passed, warned, failed = 0, 0, 0
	const lines = { `=== {Title} BSS Self-Test ===` }
	for _, r in results do
		if r.Status == "PASS" then
			passed += 1
		elseif r.Status == "WARN" then
			warned += 1
		else
			failed += 1
		end
		const line = `[{r.Status}] {r.Name}: {r.Detail}`
		table.insert(lines, line)
		if State.Console then
			if r.Status == "PASS" then
				State.Console.Log(line)
			elseif r.Status == "WARN" then
				State.Console.Warn(line)
			else
				State.Console.Error(line)
			end
		end
	end

	if type(Remotes.HealthIssues) == "table" and #Remotes.HealthIssues > 0 then
		table.insert(lines, `Boot Issues ({#Remotes.HealthIssues}): {table.concat(Remotes.HealthIssues, "; ")}`)
	end
	table.insert(lines, `Summary: {passed}/{#results} PASS | {warned} WARN | {failed} FAIL`)

	const report: DiagnosticsReport = {
		Results = results,
		Passed = passed,
		Warned = warned,
		Failed = failed,
		Total = #results,
		Text = table.concat(lines, "\n"),
	}
	last_report = report
	return report
end

const function GetLastReport(): DiagnosticsReport?
	return last_report
end

return {
	Run = Run,
	GetLastReport = GetLastReport,
}
