const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").State
const ConfigValues = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const SecureCall = Remotes.SecureCall
const Services = require("@s/services")
const Player = Services.LocalPlayer
const ReplicatedStorage = Services.ReplicatedStorage

const Quests = require("@s/features/quests")
const StateQuests = Quests.State
const Field = require("@s/movement/field")
const Move = require("@s/movement").Move
const Shops = require("@s/movement/shops")
const Equip = require("@s/features/equipment").Equip
const Menus = require("@s/tasks/main/2.menus")
const Webhook = require("@s/integrations/webhook")

const DEFAULT_COLOR_FIELDS: { [string]: string } = {
	Blue = "Pine Tree Forest",
	Red = "Rose Field",
	White = "Spider Field",
}

const BEAR_KEY_BY_NPC: { [string]: string } = {
	["Bee Bear"] = "beebear",
	["Spirit Bear"] = "spiritbear",
	["Gummy Bear"] = "gummybear",
	["Onett"] = "onett",
	["Dapper Bear"] = "dapperbear",
	["Science Bear"] = "sciencebear",
	["Black Bear"] = "blackbear",
	["Mother Bear"] = "motherbear",
	["Panda Bear"] = "pandabear",
	["Brown Bear"] = "brownbear",
	["Polar Bear"] = "polarbear",
	["Bucko Bee"] = "buckobee",
	["Riley Bee"] = "rileybee",
	["Honey Bee"] = "honeybee",
}

-- Rare/Mythic/Event bees are never overwritten by automatic quest Royal Jelly
const PROTECTED_BEES: { [string]: boolean } = {
	Fuzzy = true, Buoyant = true, Precise = true, Spicy = true, Tadpole = true, Vector = true,
	Bear = true, Cobalt = true, Crimson = true, Digital = true, Festive = true, Gummy = true,
	Photon = true, Puppy = true, Tabby = true, Vicious = true, Windy = true,
}

const REFRESH_INTERVAL = 5
local last_refresh = 0
local last_gumdrop_use = 0
local last_priority_step = 0

const function resolve_quest_field(quest: Quests.QuestData): string?
	if type(quest.Field) == "string" and Field.FieldNames[quest.Field] then
		return quest.Field
	end
	if type(quest.Color) == "string" then
		const col = quest.Color
		local pref: any = nil
		if col == "Blue" then
			pref = ConfigValues["quest_best_blue_field"]
		elseif col == "Red" then
			pref = ConfigValues["quest_best_red_field"]
		elseif col == "White" then
			pref = ConfigValues["quest_best_white_field"]
		end
		if type(pref) == "string" and pref ~= "Auto" and Field.FieldNames[pref] then
			return pref
		end
		return DEFAULT_COLOR_FIELDS[col]
	end
	return nil
end

const function has_any_claim_enabled(): boolean
	const claim = StateConfig.quest_claim
	return type(claim) == "table" and next(claim) ~= nil
end

const function is_quest_complete(progress: { [number]: { number } }): boolean
	if type(progress) ~= "table" or #progress == 0 then
		return false
	end
	for _, p in progress do
		if type(p) ~= "table" or type(p[1]) ~= "number" or p[1] < 1 then
			return false
		end
	end
	return true
end

const function try_claim_completed_quests(): boolean
	const claim_map = StateConfig.quest_claim
	if type(claim_map) ~= "table" or not next(claim_map) then
		return false
	end

	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" or type(cache.Quests) ~= "table" or type(cache.Quests.Active) ~= "table" then
		return false
	end

	const npcs_folder = if workspace then workspace:FindFirstChild("NPCs") else nil
	if not npcs_folder then
		return false
	end

	for _, active_q in cache.Quests.Active do
		if Context.Cancelled or not State.Active then
			return false
		end

		const qdata = Remotes.QuestData[active_q.Name]
		if not qdata or type(qdata.NPC) ~= "string" or claim_map[qdata.NPC] ~= true then
			continue
		end

		local tasks = qdata.Tasks
		const prog_ok, progress = pcall(Remotes.QuestProgress, tasks, cache, active_q.StartValues, qdata.Name)
		if not prog_ok or not is_quest_complete(progress) then
			continue
		end

		const npc_obj = npcs_folder:FindFirstChild(qdata.NPC)
		const platform = if npc_obj then npc_obj:FindFirstChild("Platform") else nil
		if not npc_obj or not platform or not platform:IsA("BasePart") then
			continue
		end

		if State.Console then
			State.Console.Status(true, `Claiming quest: {qdata.Name} ({qdata.NPC})`)
		end

		if not Move(platform.Position + Vector3.new(0, 3, 0), qdata.NPC) then
			continue
		end
		if Context.Cancelled or not State.Active then
			return false
		end

		task.wait(0.25)
		const interacted, result = pcall(Remotes.Button, "NPCs", false, Player, npc_obj)
		if not interacted or result == false then return false end
		task.wait(0.4)
		if Context.Cancelled or not State.Active or type(Menus.DoDialog) ~= "function" then return false end
		const dialog_ok, completed = pcall(Menus.DoDialog)
		if not dialog_ok or not completed then return false end

		-- A dialog can close without awarding the quest. Only announce a
		-- completion after the active quest list confirms it.
		task.wait(0.4)
		const refreshed, updated = pcall(Remotes.Cache)
		if not refreshed or type(updated) ~= "table" or type(updated.Quests) ~= "table"
			or type(updated.Quests.Active) ~= "table" then return false end
		for _, remaining in updated.Quests.Active do
			if remaining.Name == active_q.Name then return false end
		end

		local title = qdata.Name
		if type(qdata.DisplayName) == "string" then
			title = qdata.DisplayName
		elseif type(qdata.DisplayName) == "function" then
			const tok, tval = pcall(SecureCall, qdata.DisplayName, ReplicatedStorage.Gui.QuestMenu.QuestMenuData, cache)
			if tok and type(tval) == "string" then
				title = tval
			end
		end

		if type(Webhook.NotifyQuestDone) == "function" then
			task.spawn(Webhook.NotifyQuestDone, qdata.NPC, title)
		end
		last_refresh = 0
		return true
	end

	return false
end

const function get_bear_rank(npc: string?): number
	if StateConfig.quest_bear_priority ~= true or type(npc) ~= "string" then
		return 100
	end
	const key = BEAR_KEY_BY_NPC[npc]
	if not key then
		return 100
	end
	const val = ConfigValues[`quest_bear_prio_{key}`]
	return if type(val) == "number" then val else 100
end

const function find_hive_cell(cache: any, filter_fn: (number, number, any) -> boolean): (number?, number?, any?)
	if type(cache) ~= "table" or type(cache.Honeycomb) ~= "table" then
		return nil, nil, nil
	end
	for col_idx, col in cache.Honeycomb do
		const c = tonumber(col_idx)
		if not c or type(col) ~= "table" then
			continue
		end
		for row_idx, cell in col do
			const r = tonumber(row_idx)
			if r and type(cell) == "table" and type(cell.EL) == "string" and filter_fn(c, r, cell) then
				return c, r, cell
			end
		end
	end
	return nil, nil, nil
end

const function is_bee_rj_allowed(cell: any): boolean
	if type(cell) ~= "table" or type(cell.EL) ~= "string" then
		return false
	end
	if cell.G == true or cell.Gifted == true then
		return false
	end
	if PROTECTED_BEES[cell.EL] then
		return false
	end
	const bl = ConfigValues["quest_rj_bee_bl"]
	const full_name = cell.EL .. "Bee"
	if type(bl) == "table" and (bl[full_name] == true or bl[cell.EL] == true) then
		return false
	end
	return true
end

const function try_priority_quests(): boolean
	const now = os.clock()
	if now - last_priority_step < 3 then
		return false
	end
	if #StateQuests.Priority == 0 then
		return false
	end

	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		return false
	end

	const spawn_pos = if Player and Player.SpawnPos and Player.SpawnPos.Value
		then Player.SpawnPos.Value.Position
		else nil

	for _, q in StateQuests.Priority do
		if Context.Cancelled or not State.Active then
			return false
		end

		if q.Type == "Feed" and StateConfig.quest_feed_bees == true then
			const item_name = if type(q.Item) == "string" then q.Item else "Treat"
			const have = if type(cache.Eggs) == "table" then (cache.Eggs[item_name] or 0) else 0
			if have > 0 and spawn_pos then
				const col, row = find_hive_cell(cache, function()
					return true
				end)
				if col and row and Move(spawn_pos, "Hive (Quest Feed)") then
					last_priority_step = now
					const feed_qty = math.min(have, 50)
					pcall(Remotes.Event.ConstructHiveCellFromEgg, col, row, item_name, feed_qty)
					task.wait(0.4)
					return true
				end
			end
		elseif q.Type == "Level" and StateConfig.quest_level_bees == true then
			-- Find lowest-level bee in hive
			local best_c: number?, best_r: number?, best_lvl = nil, nil, math.huge
			find_hive_cell(cache, function(c, r, cell)
				const lvl = if type(cell.Lvl) == "number" then cell.Lvl else 1
				if lvl < best_lvl then
					best_lvl = lvl
					best_c = c
					best_r = r
				end
				return false
			end)
			if best_c and best_r and spawn_pos then
				const treats = if type(cache.Eggs) == "table" then (cache.Eggs.Treat or 0) else 0
				if treats < 50 and StateConfig.quest_treats == true then
					if Move(Shops.TreatShop, "Treat Shop (Quest Level)") then
						last_priority_step = now
						pcall(Remotes.Event.ItemPackageEvent, "Purchase", { Category = "Eggs", Type = "Treat", Amount = 100 })
						task.wait(0.4)
						return true
					end
				elseif treats > 0 and Move(spawn_pos, "Hive (Quest Level)") then
					last_priority_step = now
					const ok_b, need = pcall(Remotes.Event.GetBondToLevel, best_c, best_r, "Treat")
					const qty = if ok_b and type(need) == "number" and need > 0
						then math.min(treats, math.ceil(need / 10))
						else math.min(treats, 50)
					pcall(Remotes.Event.ConstructHiveCellFromEgg, best_c, best_r, "Treat", qty)
					task.wait(0.4)
					return true
				end
			end
		elseif q.Type == "RJ" and StateConfig.quest_rj == true then
			const rj_count = if type(cache.Eggs) == "table" then (cache.Eggs.RoyalJelly or 0) else 0
			if rj_count > 0 and spawn_pos then
				const col, row = find_hive_cell(cache, function(_, _, cell)
					return is_bee_rj_allowed(cell)
				end)
				if col and row and Move(spawn_pos, "Hive (Quest RJ)") then
					last_priority_step = now
					pcall(Remotes.Event.ConstructHiveCellFromEgg, col, row, "RoyalJelly", 1)
					task.wait(0.5)
					return true
				end
			end
		elseif q.Type == "Tool" and type(q.Tool) == "string" and StateConfig.quest_tools == true then
			last_priority_step = now
			pcall(Equip, q.Tool)
		elseif q.Type == "Share" and StateConfig.quest_share_beans == true then
			const beans = if type(cache.Eggs) == "table" then (cache.Eggs.JellyBeans or 0) else 0
			if beans > 0 and State.FieldName and Field.Find(State.Root.Position) == State.FieldName then
				last_priority_step = now
				pcall(Remotes.Event.PlayerActivesCommand, { Name = "Jelly Beans" })
				return true
			end
		end
	end

	return false
end

const function pick_farm_quest(): Quests.QuestData?
	local best: Quests.QuestData? = nil
	local best_rank = math.huge
	const prio_xmas = StateConfig.quest_xmas_prio == true

	for _, q in StateQuests.List do
		if q.Type == "Farm" or q.Type == "Goo" or q.Type == "Blooms" or q.Type == "Duped" then
			if resolve_quest_field(q) then
				local rank = get_bear_rank(q.NPC)
				if prio_xmas and q.Theme == "Xmas" then
					rank -= 1000
				end
				if not best or rank < best_rank then
					best = q
					best_rank = rank
				end
			end
		end
	end
	return best
end

Manager.Add("quests", function()
	const enabled = StateConfig.quest_enabled == true
	const can_claim = has_any_claim_enabled()

	if not enabled and not can_claim then
		Manager.EnabledTasks.quests = nil
		return true
	end

	-- 1. Claim completed quests first
	if can_claim and try_claim_completed_quests() then
		return true
	end

	if not enabled then
		return true
	end

	-- 2. Refresh parsed quest objectives periodically
	const now = os.clock()
	if now - last_refresh >= REFRESH_INTERVAL then
		last_refresh = now
		pcall(Quests.Refresh)
	end

	-- 2b. Handle non-pollen priority objectives (Feed / Level / RJ / Tool / Share)
	if try_priority_quests() then
		return true
	end

	-- 3. Override farming field for active Farm/Goo/Blooms/Duped quest objective
	const quest = pick_farm_quest()
	if not quest then
		return true
	end

	const target_field = resolve_quest_field(quest)
	if not target_field then
		return true
	end

	if target_field ~= State.FieldName then
		Field.Set(target_field, true, true)
	end

	if
		quest.Type == "Goo"
		and ConfigValues["quest_goo_method"] == "Gumdrops"
		and (now - last_gumdrop_use) >= 4
		and Field.Find(State.Root.Position) == target_field
	then
		last_gumdrop_use = now
		pcall(Remotes.Event.PlayerActivesCommand, { Name = "Gumdrops" })
	end

	if State.Console then
		State.Console.Status(true, `Quest: {quest.Title} ({target_field})`)
	end
	return "farm"
end)

if StateConfig.quest_enabled == true or has_any_claim_enabled() then
	Manager.EnabledTasks.quests = true
end

return {
	ResolveQuestField = resolve_quest_field,
	IsQuestComplete = is_quest_complete,
	PickFarmQuest = pick_farm_quest,
	IsBeeRJAllowed = is_bee_rj_allowed,
	GetBearRank = get_bear_rank,
}
