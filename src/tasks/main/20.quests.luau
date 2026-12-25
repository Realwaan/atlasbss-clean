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
const Menus = require("@s/tasks/main/2.menus")
const Webhook = require("@s/integrations/webhook")

const DEFAULT_COLOR_FIELDS: { [string]: string } = {
	Blue = "Pine Tree Forest",
	Red = "Rose Field",
	White = "Spider Field",
}

const REFRESH_INTERVAL = 5
local last_refresh = 0
local last_gumdrop_use = 0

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

const function pick_farm_quest(): Quests.QuestData?
	local best: Quests.QuestData? = nil
	const prio_xmas = StateConfig.quest_xmas_prio == true

	for _, q in StateQuests.List do
		if q.Type == "Farm" or q.Type == "Goo" or q.Type == "Blooms" or q.Type == "Duped" then
			if resolve_quest_field(q) then
				if prio_xmas and q.Theme == "Xmas" then
					return q
				end
				if not best then
					best = q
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
}
