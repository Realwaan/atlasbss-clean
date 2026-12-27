const Types = require("@s/types")
const StateConfig = require("@s/core/config").State
const FieldNames = require("@s/movement/field").FieldNames
const Items = require("@s/listeners/state").Items

const SecureCall = require("@s/remotes/secure_call")
const ReplicatedStorage = require("@s/services").ReplicatedStorage

const Remotes = require("@s/remotes")
const Cache = Remotes.Cache

export type QuestData = {
	Title: string,
	Description: string,
	Theme: string?,

	Type: string,
	Progress: { number }?,
	ProgressRatio: number?,
	Amount: number?,
	NPC: string?,
	Field: string?,
	Color: string?,
	Type2: string?,
	Tool: string?,
	MonsterType: string?,
	Toy: string?,
	Planter: string?,
	Item: string?,
	NectarType: string?,
}

export type StateQuests = {
	List: { QuestData },
	Priority: { QuestData },
	Planters: { QuestData },
	Puffshrooms: { QuestData },
}

const StateQuests: StateQuests = {
	List = {},
	Priority = {},
	Planters = {},
	Puffshrooms = {},
}

const NPC_ENABLED_CHECKS: { [string]: () -> any } = {
	["Mother Bear"] = function() return StateConfig.quest_motherbear end,
	["Panda Bear"] = function() return StateConfig.quest_pandabear end,
	["Science Bear"] = function() return StateConfig.quest_sciencebear end,
	["Dapper Bear"] = function() return StateConfig.quest_dapperbear end,
	["Onett"] = function() return StateConfig.quest_onett end,
	["Spirit Bear"] = function() return StateConfig.quest_spiritbear end,
	["Brown Bear"] = function() return StateConfig.quest_brownbear end,
	["Bucko Bee"] = function() return StateConfig.quest_buckobee end,
	["Riley Bee"] = function() return StateConfig.quest_rileybee end,
	["Honey Bee"] = function() return StateConfig.quest_honeybee end,
	["Polar Bear"] = function() return StateConfig.quest_polarbear end,
}

const function npc_enabled(npc: string, repeatable: boolean)
	if npc == "Black Bear" then
		return if repeatable then StateConfig.quest_blackbear2 else StateConfig.quest_blackbear
	end
	const check = NPC_ENABLED_CHECKS[npc]
	if check then
		return check()
	end
	return string.find(npc, "Gummy Bear", 1, true) and StateConfig.quest_gummybear
		or string.find(npc, "Bee Bear", 1, true) and StateConfig.quest_beebear
end

const function get_quest_type(task_info: Types.QuestTask): string?
	if task_info.Type == "Collect Pollen" then
		if task_info.Zone == "Ant Field" then
			return StateConfig.quest_ants and "Ant" or nil
		else
			return if StateConfig.quest_pollen then "Farm" else nil
		end
	elseif task_info.Type == "Collect Goo" then
		if task_info.Zone == "Ant Field" then
			return StateConfig.quest_ants and "Ant" or nil
		else
			return if StateConfig.quest_goo then "Goo" else nil
		end
	elseif task_info.Type == "Defeat Monsters" then
		if type(task_info.MonsterType) == "string" and string.find(task_info.MonsterType, "Ant", 1, true) then
			return StateConfig.quest_ants and "Ant" or nil
		else
			return if StateConfig.quest_mobs then "Mob" else nil
		end
	elseif task_info.Type == "Collect Tokens" then
		if StateConfig.quest_duped_tokens and task_info.Tag == "Duped Ability" then
			return "Duped"
		elseif StateConfig.quest_rage_tokens and task_info.Tag == "Rage" then
			return "Rage"
		elseif StateConfig.quest_planters and type(task_info.Tag) == "string" and string.find(task_info.Tag, "Planter", 1, true) then
			return "Planter Tokens"
		end
	elseif task_info.Type == "Use Toy" then
		return if StateConfig.quest_toys then "Toy" else nil
	elseif task_info.Type == "Match Pairs" then
		return if StateConfig.quest_memory_match then "Match" else nil
	elseif task_info.Type == "Donate To Wind Shrine" then
		return if StateConfig.quest_windshrine then "Donate" else nil
	elseif task_info.Type == "Craft Ingredients" then
		return if StateConfig.quest_craft then "Craft" else nil
	elseif task_info.Type == "Share Jelly Beans" then
		return if StateConfig.quest_share_beans then "Share" else nil
	elseif task_info.Type == "Defeat Puffshrooms" then
		return if StateConfig.quest_puffs then "Puffshrooms" else nil
	elseif task_info.Type == "Have Total" then
		const tag = task_info.Tag
		if StateConfig.quest_near_blooms and type(tag) == "table" and tag[1] == "Petals" then
			return "Blooms"
		end
	elseif task_info.Type == "Use Items" then
		if task_info.Item == "RoyalJelly" then
			return if StateConfig.quest_rj then "RJ" else nil
		else
			return if StateConfig.quest_items or StateConfig.quest_feed_bees then "Items" else nil
		end
	elseif task_info.Type == "Have Bees" then
		return if StateConfig.quest_level_bees and task_info.Level then "Level" else nil
	elseif task_info.Type == "Collect Items" then
		return if StateConfig.quest_planters and task_info.Source == "Planter" then "Planter Items" else nil
	elseif task_info.Type == "Collect Nectar" then
		return if StateConfig.quest_planters and task_info.NectarType then "Planter Nectar" else nil
	end

	return nil
end

const CRAFT_RECIPES = {
	"Super Smoothie",
	"Purple Potion",
	"Tropical Drink",
	"Blue Extract",
	"Red Extract",
	"Enzymes",
	"Oil",
	"Glue",
	"Moon Charm",
	"Star Jelly",
	"Soft Wax",
	"Hard Wax",
	"Swirled Wax",
	"Caustic Wax",
	"Turpentine",
	"Loaded Dice",
	"Smooth Dice",
	"Field Dice",
	"Gumdrops",
	"Glitter",
}

const function Refresh(cache: Types.ClientStatCache?, prefetched_progress: { [string]: any }?)
	const data = cache or Cache()
	const list, priority = StateQuests.List, StateQuests.Priority
	const planters, puffshrooms = StateQuests.Planters, StateQuests.Puffshrooms

	table.clear(list)
	table.clear(priority)
	table.clear(planters)
	table.clear(puffshrooms)

	if type(data) ~= "table" or type(data.Quests) ~= "table" or type(data.Quests.Active) ~= "table" then
		return
	end

	for _, v in data.Quests.Active do
		const quest_data = Remotes.QuestData[v.Name]

		if
			quest_data
			and quest_data.NPC
			and not quest_data.Hidden
			and (StateConfig.quest_xmas and quest_data.Theme == "Xmas" or quest_data.Theme ~= "Xmas")
			and npc_enabled(quest_data.NPC, quest_data.Repeatable)
		then
			local tasks = quest_data.Tasks
			const cached_prog = if prefetched_progress then prefetched_progress[v.Name] else nil
			const progress = if cached_prog ~= nil
				then cached_prog
				else Remotes.QuestProgress(tasks, data, v.StartValues, quest_data.Name)

			if type(tasks) == "function" then
				tasks = SecureCall(tasks, ReplicatedStorage.Quests, data)
			end

			if type(tasks) == "table" then
				const raw_display_name = quest_data.DisplayName
				local display_name_resolved = not raw_display_name or type(raw_display_name) == "string"
				local resolved_display_name: string? = if type(raw_display_name) == "string" then raw_display_name else nil
				local display_name_invalid = false

				for i, task_prog in progress do
					if task_prog[1] >= 1 then
						continue
					end

					const task_info = tasks[i]
					if type(task_info) ~= "table" then
						continue
					end
					const quest_type = get_quest_type(task_info)

					if not quest_type then
						continue
					end

					-- Cheap pre-checks before expensive SecureCall(Description/DisplayName) & table allocations
					local is_tool_task = false
					local farm_is_zone = false
					local farm_color: string? = nil
					local farm_amount: number? = nil
					local duped_field: string? = nil
					local bloom_field: string? = nil
					local bloom_color: string? = nil

					if quest_type == "Farm" or quest_type == "Goo" then
						if StateConfig.quest_tools and task_info.Tag then
							const collector = Remotes.Collectors[task_info.Tag]
							if not collector or collector.Restricted then
								continue
							end
							is_tool_task = true
						else
							farm_is_zone = task_info.Zone ~= nil and FieldNames[task_info.Zone] ~= nil
							farm_color = task_info.Color
							if not farm_is_zone and not farm_color then
								continue
							end
							local amount = task_info.Amount
							if type(amount) == "function" then
								amount = SecureCall(amount, ReplicatedStorage.Quests, data)
							end
							if type(amount) ~= "number" then
								continue
							end
							farm_amount = amount
						end
					elseif quest_type == "Duped" then
						duped_field = Items.CorruptedField
						if not duped_field then
							continue
						end
					elseif quest_type == "Blooms" then
						if type(task_info.Tag) ~= "table" then
							continue
						end
						const field = if (task_info.Tag[3] == "InByColor" or task_info.Tag[3] == "In")
							then task_info.Tag[4]
							else nil
						const color = if field then task_info.Tag[5] else task_info.Tag[3]
						if field and FieldNames[field] then
							bloom_field = field
						elseif not field and color then
							bloom_color = color
						else
							continue
						end
					end

					local description = task_info.Description
					if type(description) == "function" then
						description = SecureCall(description, ReplicatedStorage.Gui.QuestMenu.QuestMenuData, data)
					end
					if type(description) ~= "string" then
						continue
					end

					const feed = quest_type == "Items" and string.find(description, "Feed", 1, true) ~= nil
					if quest_type == "Items" and not (if feed then StateConfig.quest_feed_bees else StateConfig.quest_items) then
						continue
					end

					if not display_name_resolved then
						display_name_resolved = true
						const dn = SecureCall(raw_display_name, ReplicatedStorage.Gui.QuestMenu.QuestMenuData, data)
						if type(dn) == "string" then
							resolved_display_name = dn
						else
							display_name_invalid = true
						end
					end
					if display_name_invalid then
						break
					end

					const ratio = if type(task_prog) == "table" and type(task_prog[1]) == "number"
						then math.clamp(task_prog[1], 0, 1)
						else 0
					const quest: QuestData = {
						Type = quest_type,
						Title = resolved_display_name or quest_data.Name,
						Description = description,
						Theme = quest_data.Theme,
						NPC = quest_data.NPC,
						ProgressRatio = ratio,
					}

					if quest_type == "Farm" or quest_type == "Goo" then
						if is_tool_task then
							quest.Type = "Tool"
							quest.Tool = task_info.Tag
							table.insert(priority, quest)
							continue
						end

						quest.Amount = farm_amount
						quest.NPC = quest_data.NPC

						if farm_is_zone then
							quest.Type2 = "Field"
							quest.Field = task_info.Zone
						elseif farm_color then
							quest.Type2 = "Color"
							quest.Color = farm_color
						end

						table.insert(list, quest)
					elseif quest_type == "Duped" then
						quest.NPC = quest_data.NPC
						quest.Field = duped_field
						table.insert(list, quest)
					elseif quest_type == "Blooms" then
						if bloom_field then
							quest.Field = bloom_field
							quest.NPC = quest_data.NPC
							table.insert(list, quest)
						elseif bloom_color then
							quest.Color = bloom_color
							quest.NPC = quest_data.NPC
							table.insert(list, quest)
						end
					elseif quest_type == "Items" then
						quest.Type = if feed then "Feed" else "ItemReminder"
						quest.Item = task_info.Item
						quest.Progress = task_prog
						table.insert(priority, quest)
					elseif
						quest_type == "Craft"
						or quest_type == "Share"
						or quest_type == "RJ"
						or quest_type == "Donate"
					then
						local item_name = task_info.Item or (task_info :: any).Recipe
						if not item_name and quest_type == "Craft" and type(description) == "string" then
							for _, recipe in CRAFT_RECIPES do
								if string.find(description, recipe, 1, true) then
									item_name = recipe
									break
								end
							end
						end
						quest.Item = item_name
						quest.Progress = task_prog
						table.insert(priority, quest)
					elseif quest_type == "Level" then
						(quest :: any).Level = task_info.Level
						quest.Progress = task_prog
						table.insert(priority, quest)
					elseif quest_type == "Puffshrooms" then
						quest.Field = task_info.Zone
						table.insert(puffshrooms, quest)
					elseif quest_type == "Ant" or quest_type == "Rage" or quest_type == "Match" then
						table.insert(priority, quest)
					elseif quest_type == "Mob" then
						quest.MonsterType = task_info.MonsterType
						table.insert(priority, quest)
					elseif quest_type == "Toy" then
						quest.Toy = task_info.Toy
						table.insert(priority, quest)
					elseif quest_type == "Planter Tokens" then
						if type(task_info.Tag) ~= "string" then
							continue
						end
						const field, count = string.gsub(task_info.Tag, "Planter In ", "")
						if FieldNames[field] then
							quest.Field = field
						elseif count == 0 then
							quest.Planter = task_info.Tag
						end

						if quest.Field or quest.Planter then
							table.insert(planters, quest)
						end
					elseif quest_type == "Planter Items" then
						quest.Item = task_info.Item
						table.insert(planters, quest)
					elseif quest_type == "Planter Nectar" then
						quest.NectarType = task_info.NectarType
						quest.Progress = task_prog
						table.insert(planters, quest)
					end
				end
			end
		end
	end
end

return {
	State = StateQuests,
	Refresh = Refresh,
}
