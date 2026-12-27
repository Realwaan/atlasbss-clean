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
const WalkTo = require("@s/movement/walk").WalkTo
const Shops = require("@s/movement/shops")
const Equip = require("@s/features/equipment").Equip
const DoMemoryMatch = require("@s/features/memory_match")
const Menus = require("@s/tasks/main/2.menus")
const Webhook = require("@s/integrations/webhook")
const HiveCells = require("@s/utils/hive_cells")

const QUEST_MOB_TARGETS: { [string]: { Spawner: string, Field: string } } = {
	Ladybug = { Spawner = "Ladybug Bush", Field = "Clover Field" },
	["Rhino Beetle"] = { Spawner = "Rhino Bush", Field = "Clover Field" },
	Spider = { Spawner = "Spider Cave", Field = "Spider Field" },
	Mantis = { Spawner = "ForestMantis1", Field = "Pine Tree Forest" },
	Scorpion = { Spawner = "RoseBush", Field = "Rose Field" },
	Werewolf = { Spawner = "WerewolfCave", Field = "Cactus Field" },
	["King Beetle"] = { Spawner = "King Beetle Cave", Field = "Clover Field" },
	["Tunnel Bear"] = { Spawner = "TunnelBear", Field = "Tunnel" },
	["Coconut Crab"] = { Spawner = "CoconutCrab", Field = "Coconut Field" },
}

const MEMORY_MATCH_BOARDS = {
	"Memory Match",
	"Mega Memory Match",
	"Extreme Memory Match",
}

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

const BEAR_SUBSTR_KEYS: { { Match: string, Key: string } } = {
	{ Match = "Bee Bear", Key = "beebear" },
	{ Match = "Gummy Bear", Key = "gummybear" },
	{ Match = "Spirit Bear", Key = "spiritbear" },
	{ Match = "Dapper Bear", Key = "dapperbear" },
	{ Match = "Science Bear", Key = "sciencebear" },
	{ Match = "Black Bear", Key = "blackbear" },
	{ Match = "Mother Bear", Key = "motherbear" },
	{ Match = "Panda Bear", Key = "pandabear" },
	{ Match = "Brown Bear", Key = "brownbear" },
	{ Match = "Polar Bear", Key = "polarbear" },
	{ Match = "Bucko Bee", Key = "buckobee" },
	{ Match = "Riley Bee", Key = "rileybee" },
	{ Match = "Honey Bee", Key = "honeybee" },
	{ Match = "Onett", Key = "onett" },
}

const FIELD_PRIMARY_COLOR: { [string]: string } = {
	["Pine Tree Forest"] = "Blue",
	["Blue Flower Field"] = "Blue",
	["Bamboo Field"] = "Blue",
	["Stump Field"] = "Blue",
	["Rose Field"] = "Red",
	["Pepper Patch"] = "Red",
	["Strawberry Field"] = "Red",
	["Mushroom Field"] = "Red",
	["Spider Field"] = "White",
	["Pumpkin Patch"] = "White",
	["Pineapple Patch"] = "White",
	["Dandelion Field"] = "White",
	["Sunflower Field"] = "White",
	["Coconut Field"] = "White",
}

-- Rare/Mythic/Event bees are never overwritten by automatic quest Royal Jelly
const PROTECTED_BEES: { [string]: boolean } = {
	Fuzzy = true, Buoyant = true, Precise = true, Spicy = true, Tadpole = true, Vector = true,
	Bear = true, Cobalt = true, Crimson = true, Digital = true, Festive = true, Gummy = true,
	Photon = true, Puppy = true, Tabby = true, Vicious = true, Windy = true,
}

const RAGE_FIELDS = { "Spider Field", "Clover Field", "Rose Field" }
const EMPTY_TABLE: { [any]: any } = {}

const REFRESH_INTERVAL = 5
const CLAIM_CHECK_INTERVAL = 5
const PRIORITY_SCAN_INTERVAL = 2
local last_refresh = 0
local last_claim_check = -math.huge
local last_gumdrop_use = 0
local last_priority_step = 0
local last_priority_scan = -math.huge
local active_quest_field: string? = nil

const function field_matches_color(field_name: string, color: string): boolean
	if type(field_name) ~= "string" or type(color) ~= "string" then
		return false
	end
	if color == "Blue" and type(Field.ListBlue) == "function" then
		const list = Field.ListBlue()
		if type(list) == "table" and #list > 0 then
			return table.find(list, field_name) ~= nil
		end
	elseif color == "Red" and type(Field.ListRed) == "function" then
		const list = Field.ListRed()
		if type(list) == "table" and #list > 0 then
			return table.find(list, field_name) ~= nil
		end
	elseif color == "White" and type(Field.ListWhite) == "function" then
		const list = Field.ListWhite()
		if type(list) == "table" and #list > 0 then
			return table.find(list, field_name) ~= nil
		end
	end
	return FIELD_PRIMARY_COLOR[field_name] == color
end

const function has_any_true(tbl: any): boolean
	if type(tbl) ~= "table" then
		return false
	end
	for _, v in tbl do
		if v == true then
			return true
		end
	end
	return false
end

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
	return has_any_true(StateConfig.quest_claim)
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

const function normalize_npc_name(npc: string): string
	const qmd_root = if ReplicatedStorage and type(ReplicatedStorage.FindFirstChild) == "function"
		then ReplicatedStorage:FindFirstChild("Gui")
		else nil
	const qmenu = if qmd_root and type(qmd_root.FindFirstChild) == "function" then qmd_root:FindFirstChild("QuestMenu") else nil
	const qmd_mod = if qmenu and type(qmenu.FindFirstChild) == "function" then qmenu:FindFirstChild("QuestMenuData") else nil
	if qmd_mod then
		const ok, qmd = pcall(require, qmd_mod)
		if ok and type(qmd) == "table" and type(qmd.GetNpcKey) == "function" then
			const ok_k, key = pcall(qmd.GetNpcKey, npc)
			if ok_k and type(key) == "string" and key ~= "" then
				return key
			end
		end
	end
	const stripped = npc:gsub(" Old$", ""):gsub(" %d+$", "")
	return stripped
end

const function try_claim_completed_quests(cache_override: any?, progress_out: { [string]: any }?): boolean
	const claim_map = StateConfig.quest_claim
	if not has_any_true(claim_map) then
		return false
	end

	local cache = cache_override
	if type(cache) ~= "table" then
		const ok, fetched = pcall(Remotes.Cache)
		if not ok or type(fetched) ~= "table" then
			return false
		end
		cache = fetched
	end
	if type(cache.Quests) ~= "table" or type(cache.Quests.Active) ~= "table" then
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
		if not qdata or type(qdata.NPC) ~= "string" then
			continue
		end
		const norm_npc = normalize_npc_name(qdata.NPC)
		if claim_map[qdata.NPC] ~= true and claim_map[norm_npc] ~= true then
			continue
		end

		local tasks = qdata.Tasks
		const prog_ok, progress = pcall(Remotes.QuestProgress, tasks, cache, active_q.StartValues, qdata.Name)
		if prog_ok and type(progress) == "table" and progress_out then
			progress_out[active_q.Name] = progress
		end
		if not prog_ok or not is_quest_complete(progress) then
			continue
		end

		const npc_obj = npcs_folder:FindFirstChild(qdata.NPC) or npcs_folder:FindFirstChild(norm_npc)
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
		-- Only throttle idle claim scans; an attempted NPC claim already yields via Move/wait.
		last_claim_check = -math.huge
		if Context.Cancelled or not State.Active then
			return false
		end

		task.wait(0.25)
		const interacted, result = pcall(Remotes.Button, "NPCs", false, Player, npc_obj)
		if not interacted or result == false then
			continue
		end
		task.wait(0.4)
		if Context.Cancelled or not State.Active then
			return false
		end
		if type(Menus.DoDialog) ~= "function" then
			continue
		end
		const dialog_ok, completed = pcall(Menus.DoDialog)
		if not dialog_ok or not completed then
			continue
		end

		-- A dialog can close without awarding the quest. Only announce a
		-- completion after the active quest list confirms it.
		task.wait(0.4)
		const refreshed, updated = pcall(Remotes.Cache)
		if not refreshed or type(updated) ~= "table" or type(updated.Quests) ~= "table"
			or type(updated.Quests.Active) ~= "table" then
			continue
		end
		local still_active = false
		for _, remaining in updated.Quests.Active do
			if remaining.Name == active_q.Name then
				still_active = true
				break
			end
		end
		if still_active then
			continue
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
		last_claim_check = -math.huge
		active_quest_field = nil
		return true
	end

	return false
end

const function get_bear_rank(npc: string?): number
	if StateConfig.quest_bear_priority ~= true or type(npc) ~= "string" then
		return 100
	end
	local key: string? = BEAR_KEY_BY_NPC[npc]
	if not key then
		for _, entry in BEAR_SUBSTR_KEYS do
			if string.find(npc, entry.Match, 1, true) then
				key = entry.Key
				break
			end
		end
	end
	if not key then
		return 100
	end
	const val = ConfigValues[`quest_bear_prio_{key}`]
	return if type(val) == "number" then val else 100
end

const function find_hive_cell(cache: any, filter_fn: (number, number, any) -> boolean): (number?, number?, any?)
	local found_c: number?, found_r: number?, found_cell: any = nil, nil, nil
	HiveCells.ForEachCell(cache, function(c, r, cell)
		if HiveCells.GetBeeType(cell) and filter_fn(c, r, cell) then
			found_c, found_r, found_cell = c, r, cell
			return true
		end
		return false
	end)
	return found_c, found_r, found_cell
end

const function is_bee_rj_allowed(cell: any): boolean
	const bee_type = HiveCells.GetBeeType(cell)
	if not bee_type then
		return false
	end
	if HiveCells.HasTrait(cell, "Gifted") then
		return false
	end
	if PROTECTED_BEES[bee_type] then
		return false
	end
	const bl = ConfigValues["quest_rj_bee_bl"]
	const full_name = bee_type .. "Bee"
	if type(bl) == "table" and (bl[full_name] == true or bl[bee_type] == true) then
		return false
	end
	return true
end

const function any_bee_filter(_c: number, _r: number, _cell: any): boolean
	return true
end

const function rj_bee_filter(_c: number, _r: number, cell: any): boolean
	return is_bee_rj_allowed(cell)
end

const function try_priority_quests(cache_override: any?): boolean
	const now = os.clock()
	if now - last_priority_step < 3 then
		return false
	end
	if #StateQuests.Priority == 0 then
		return false
	end

	local cache = cache_override
	if type(cache) ~= "table" then
		const ok, fetched = pcall(Remotes.Cache)
		if not ok or type(fetched) ~= "table" then
			return false
		end
		cache = fetched
	end

	const spawn_pos = if Player and Player.SpawnPos and Player.SpawnPos.Value
		then Player.SpawnPos.Value.Position
		else nil

	local toys_checked = false
	local toys_folder: any = nil
	const function get_toys(): any
		if not toys_checked then
			toys_checked = true
			toys_folder = if workspace then workspace:FindFirstChild("Toys") else nil
		end
		return toys_folder
	end

	const ordered: { { q: Quests.QuestData, idx: number, xmas: number, rank: number, prog: number } } = {}
	const prio_xmas = StateConfig.quest_xmas_prio == true
	for idx, q in StateQuests.Priority do
		if q.Type ~= "Rage" then
			table.insert(ordered, {
				q = q,
				idx = idx,
				xmas = if prio_xmas and q.Theme == "Xmas" then 0 else 1,
				rank = get_bear_rank(q.NPC),
				prog = if type(q.ProgressRatio) == "number" then q.ProgressRatio else 0,
			})
		end
	end
	table.sort(ordered, function(a, b)
		if a.xmas ~= b.xmas then return a.xmas < b.xmas end
		if a.rank ~= b.rank then return a.rank < b.rank end
		if math.abs(a.prog - b.prog) > 1e-4 then return a.prog > b.prog end
		return a.idx < b.idx
	end)

	for _, entry in ordered do
		const q = entry.q
		if Context.Cancelled or not State.Active then
			return false
		end

		if q.Type == "Feed" and StateConfig.quest_feed_bees == true then
			const item_name = if type(q.Item) == "string" then q.Item else "Treat"
			const have = if type(cache.Eggs) == "table" then (cache.Eggs[item_name] or 0) else 0
			if have > 0 and spawn_pos then
				const col, row = find_hive_cell(cache, any_bee_filter)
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
			HiveCells.ForEachCell(cache, function(c, r, cell)
				if HiveCells.GetBeeType(cell) then
					const lvl = if type(cell.Lvl) == "number" then cell.Lvl else 1
					if lvl < best_lvl then
						best_lvl = lvl
						best_c = c
						best_r = r
					end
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
					const ok_b, need, bmul = pcall(Remotes.Event.GetBondToLevel, best_c, best_r, "Treat")
					const mult = if type(bmul) == "number" and bmul > 0 then bmul else 1
					const qty = if ok_b and type(need) == "number" and need > 0
						then math.min(treats, math.ceil(need / (10 * mult)))
						else math.min(treats, 50)
					pcall(Remotes.Event.ConstructHiveCellFromEgg, best_c, best_r, "Treat", qty)
					task.wait(0.4)
					return true
				end
			end
		elseif q.Type == "RJ" and StateConfig.quest_rj == true then
			const rj_count = if type(cache.Eggs) == "table" then (cache.Eggs.RoyalJelly or 0) else 0
			if rj_count > 0 and spawn_pos then
				const col, row = find_hive_cell(cache, rj_bee_filter)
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
		elseif q.Type == "Craft" and StateConfig.quest_craft == true then
			-- Idle Blender only: never cancel user's active craft or spend Tickets
			if cache.BlenderState == nil and type(q.Item) == "string" and q.Item ~= "" then
				const toys = get_toys()
				const blender = if toys then toys:FindFirstChild("Blender") else nil
				const platform = if blender then blender:FindFirstChild("Platform") else nil
				const target_pos = if platform and platform:IsA("BasePart")
					then platform.Position + Vector3.new(0, 3, 0)
					else Shops.BadgeBearersGuild
				if Move(target_pos, "Blender (Quest Craft)") then
					last_priority_step = now
					const remaining = if type(q.Progress) == "table" and type(q.Progress[3]) == "number" and type(q.Progress[2]) == "number"
						then math.clamp(math.ceil(q.Progress[3] - q.Progress[2]), 1, 25)
						elseif type(q.Progress) == "table" and type(q.Progress[2]) == "number"
						then math.clamp(math.ceil(q.Progress[2]), 1, 25)
						else 1
					pcall(Remotes.Event.BlenderCommand, "PlaceOrder", {
						Recipe = (q.Item:gsub("[%s%-]", "")),
						Count = remaining,
					})
					task.wait(0.5)
					return true
				end
			end
		elseif q.Type == "Mob" and StateConfig.quest_mobs == true and type(q.MonsterType) == "string" then
			const mob = QUEST_MOB_TARGETS[q.MonsterType]
			if mob and Remotes.IsMobReady(mob.Spawner) then
				if q.MonsterType == "Tunnel Bear" then
					const ok_c, combat_mod = pcall(require, "@s/tasks/main/18.combat")
					if ok_c and type(combat_mod) == "table" and type(combat_mod.RunTunnelBear) == "function" then
						last_priority_step = now
						combat_mod.RunTunnelBear(true)
						return true
					end
				end
				const zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
				const zone = if zones then zones:FindFirstChild(mob.Field) else nil
				if zone and zone:IsA("BasePart") and Move(zone.Position + Vector3.new(0, 3, 0), `Quest Mob: {q.MonsterType}`) then
					last_priority_step = now
					const deadline = os.clock() + 14
					local angle = 0
					while os.clock() < deadline and State.Active and not Context.Cancelled and Remotes.IsMobReady(mob.Spawner) do
						angle += 0.9
						WalkTo(State.Humanoid, State.Root, zone.Position + Vector3.new(math.cos(angle) * 12, 3, math.sin(angle) * 12), 4)
						task.wait(0.25)
					end
					return true
				end
			end
		elseif q.Type == "Toy" and StateConfig.quest_toys == true and type(q.Toy) == "string" then
			const toys = get_toys()
			const toy_obj = if toys then toys:FindFirstChild(q.Toy) else nil
			const platform = if toy_obj then toy_obj:FindFirstChild("Platform") else nil
			if toy_obj and platform and platform:IsA("BasePart") then
				const ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, toy_obj)
				if ok_t and color ~= "Red" and disabled ~= true and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true)) then
					if Move(platform.Position + Vector3.new(0, 3, 0), `Quest Toy: {q.Toy}`) then
						last_priority_step = now
						task.wait(0.25)
						pcall(Remotes.Button, "Toys", false, Player, toy_obj)
						task.wait(0.5)
						return true
					end
				end
			end
		elseif q.Type == "Match" and StateConfig.quest_memory_match == true then
			const toys = get_toys()
			if toys then
				for _, board_name in ipairs(MEMORY_MATCH_BOARDS) do
					const board = toys:FindFirstChild(board_name)
					const platform = if board then board:FindFirstChild("Platform") else nil
					if board and platform and platform:IsA("BasePart") then
						const ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, board)
						if ok_t and color ~= "Red" and disabled ~= true and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true)) then
							if Move(platform.Position + Vector3.new(0, 3, 0), `Quest Match: {board_name}`) then
								last_priority_step = now
								task.wait(0.25)
								pcall(Remotes.Button, "Toys", false, Player, board)
								task.wait(0.6)
								pcall(DoMemoryMatch)
								return true
							end
						end
					end
				end
			end
		elseif q.Type == "Donate" and StateConfig.quest_windshrine == true then
			const last = if type(Remotes.StatTools) == "table" and type(Remotes.StatTools.GetLastCooldownTime) == "function"
				then Remotes.StatTools.GetLastCooldownTime(cache, "WindShrine")
				else nil
			const now_srv = if workspace and type(workspace.GetServerTimeNow) == "function"
				then workspace:GetServerTimeNow()
				else os.time()
			if type(last) ~= "number" or (now_srv - last) >= 3600 then
				const eggs = if type(cache.Eggs) == "table" then cache.Eggs else EMPTY_TABLE
				const item_key = if type(q.Item) == "string" and (eggs[q.Item] or 0) > 0
					then q.Item
					elseif (eggs.Treat or 0) > 0 then "Treat"
					else nil
				const npcs = if workspace then workspace:FindFirstChild("NPCs") else nil
				const shrine = if npcs then npcs:FindFirstChild("Wind Shrine") else nil
				const platform = if shrine then shrine:FindFirstChild("Platform") else nil
				if item_key and platform and platform:IsA("BasePart") and Move(platform.Position + Vector3.new(0, 3, 0), "Wind Shrine (Quest)") then
					last_priority_step = now
					pcall(Remotes.Event.WindShrineDonation, item_key, 1)
					pcall(Remotes.Event.WindShrineTrigger)
					task.wait(0.8)
					return true
				end
			end
		end
	end

	return false
end

const function count_field_overlap(field_name: string): number
	local count = 0
	for _, q in StateQuests.List do
		if q.Type == "Farm" or q.Type == "Goo" or q.Type == "Blooms" or q.Type == "Duped" then
			if type(q.Field) == "string" and q.Field == field_name then
				count += 1
			elseif type(q.Field) ~= "string" and type(q.Color) == "string" and field_matches_color(field_name, q.Color) then
				count += 1
			end
		end
	end
	if StateConfig.quest_rage_tokens == true and table.find(RAGE_FIELDS, field_name) ~= nil then
		for _, q in StateQuests.Priority do
			if q.Type == "Rage" then
				count += 1
				break
			end
		end
	end
	return count
end

const function resolve_synergy_field(quest: Quests.QuestData): string?
	if quest.Type == "Rage" then
		local best_rf: string? = nil
		local best_ov = -1
		for _, field_name in RAGE_FIELDS do
			if Field.FieldNames[field_name] then
				const ov = count_field_overlap(field_name)
				if ov > best_ov then
					best_ov = ov
					best_rf = field_name
				end
			end
		end
		return best_rf
	end

	if type(quest.Field) == "string" and Field.FieldNames[quest.Field] then
		return quest.Field
	end

	if type(quest.Color) == "string" then
		-- Prefer a specific active quest field of the same color so both quests advance simultaneously
		local best_syn: string? = nil
		local best_ov = 0
		for _, other in StateQuests.List do
			if type(other.Field) == "string" and Field.FieldNames[other.Field] and field_matches_color(other.Field, quest.Color) then
				const ov = count_field_overlap(other.Field)
				if ov > best_ov then
					best_ov = ov
					best_syn = other.Field
				end
			end
		end
		if best_syn then
			return best_syn
		end
	end

	return resolve_quest_field(quest)
end

const function score_farm_candidate(q: Quests.QuestData, target_field: string, overlap: number): number
	local score = 0
	if StateConfig.quest_xmas_prio == true and q.Theme == "Xmas" then
		score += 100000
	end
	if StateConfig.quest_bear_priority == true then
		score += (100 - math.clamp(get_bear_rank(q.NPC), 1, 100)) * 1000
	end
	score += overlap * 250
	if q.Type2 == "Field" or (type(q.Field) == "string" and q.Field ~= "") then
		score += 60
	elseif q.Type == "Rage" then
		score += 30
	end
	const prog = if type(q.ProgressRatio) == "number"
		then math.clamp(q.ProgressRatio, 0, 1)
		elseif type(q.Progress) == "table" and type(q.Progress[1]) == "number" then math.clamp(q.Progress[1], 0, 1)
		else 0
	score += prog * 150
	if active_quest_field ~= nil and target_field == active_quest_field then
		score += 40
	end
	return score
end

const function pick_farm_quest(): (Quests.QuestData?, string?, number)
	local best: Quests.QuestData? = nil
	local best_field: string? = nil
	local best_overlap = 0
	local best_score = -math.huge

	for _, q in StateQuests.List do
		if q.Type == "Farm" or q.Type == "Goo" or q.Type == "Blooms" or q.Type == "Duped" then
			const tf = resolve_synergy_field(q)
			if tf then
				const ov = math.max(1, count_field_overlap(tf))
				const sc = score_farm_candidate(q, tf, ov)
				if sc > best_score then
					best_score = sc
					best = q
					best_field = tf
					best_overlap = ov
				end
			end
		end
	end

	if StateConfig.quest_rage_tokens == true then
		for _, q in StateQuests.Priority do
			if q.Type == "Rage" then
				const tf = resolve_synergy_field(q)
				if tf then
					const ov = math.max(1, count_field_overlap(tf))
					const sc = score_farm_candidate(q, tf, ov)
					if sc > best_score then
						best_score = sc
						best = q
						best_field = tf
						best_overlap = ov
					end
				end
			end
		end
	end

	active_quest_field = best_field
	return best, best_field, best_overlap
end

const function reset_quest_selection()
	active_quest_field = nil
end

Manager.Add("quests", function()
	const enabled = StateConfig.quest_enabled == true
	const can_claim = has_any_claim_enabled()

	if not enabled and not can_claim then
		Manager.EnabledTasks.quests = nil
		return true
	end

	const now = os.clock()
	local tick_cache: any = nil
	local tick_progress: { [string]: any }? = nil
	const function get_tick_cache(): any
		if tick_cache ~= nil then
			return tick_cache
		end
		const ok, fetched = pcall(Remotes.Cache)
		if ok and type(fetched) == "table" then
			tick_cache = fetched
			return fetched
		end
		return nil
	end

	-- 1. Claim completed quests first (throttled to avoid per-tick Cache + QuestProgress churn)
	if can_claim and (now - last_claim_check) >= CLAIM_CHECK_INTERVAL then
		last_claim_check = now
		const cache = get_tick_cache()
		if cache then
			tick_progress = {}
			if try_claim_completed_quests(cache, tick_progress) then
				return true
			end
		end
	end

	if not enabled then
		return true
	end

	-- 2. Refresh parsed quest objectives periodically (reuses tick cache + progress)
	if now - last_refresh >= REFRESH_INTERVAL then
		last_refresh = now
		last_priority_scan = -math.huge
		const cache = get_tick_cache()
		if cache then
			pcall(Quests.Refresh, cache, tick_progress)
		end
	end

	-- 2b. Handle non-pollen priority objectives (Feed / Level / RJ / Tool / Share)
	if #StateQuests.Priority > 0 and (now - last_priority_scan) >= PRIORITY_SCAN_INTERVAL then
		const cache = get_tick_cache()
		if cache and try_priority_quests(cache) then
			last_priority_scan = -math.huge
			return true
		end
		last_priority_scan = now
	end

	-- 3. Override farming field for active Farm/Goo/Blooms/Duped/Rage quest objective
	if (Context :: any).FarmClaimed then
		return true
	end
	const quest, resolved_field, overlap = pick_farm_quest()
	if not quest then
		return true
	end

	const target_field = resolved_field or resolve_quest_field(quest)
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
		const pct = math.floor(math.clamp(quest.ProgressRatio or 0, 0, 1) * 100 + 0.5)
		const ov_txt = if overlap > 1 then `{overlap}x overlap, ` else ""
		State.Console.Status(true, `Quest: {quest.Title} -> {target_field} ({ov_txt}{pct}%)`)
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
	ResetQuestSelection = reset_quest_selection,
	IsBeeRJAllowed = is_bee_rj_allowed,
	GetBearRank = get_bear_rank,
	TryPriorityQuests = try_priority_quests,
}
