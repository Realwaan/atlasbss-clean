const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Items = require("@s/listeners/state").Items
const Field = require("@s/movement/field")
const FindField = Field.Find
const Move = require("@s/movement").Move
const Quests = require("@s/features/quests")

const function is_boss_blocking_field(field_name: string): boolean
	if field_name == "Stump Field" and Remotes.IsMobReady("StumpSnail") then
		return true
	elseif field_name == "Coconut Field" and Remotes.IsMobReady("CoconutCrab") then
		return true
	elseif field_name == "Mountain Top Field" and Items.Mondo ~= nil then
		return true
	end
	return false
end

const RARITY_RANK: { [string]: number } = {
	Common = 1,
	Rare = 2,
	Epic = 3,
	Legendary = 4,
	Mythic = 5,
}

export type PuffInfo = {
	Model: Instance,
	Position: Vector3,
	Field: string,
	Rarity: string,
	RarityRank: number,
	Level: number,
	TimeLeft: number,
}

const function parse_rarity(name: string): (string, number)
	if string.find(name, "Mythic", 1, true) then
		return "Mythic", 5
	elseif string.find(name, "Legendary", 1, true) then
		return "Legendary", 4
	elseif string.find(name, "Epic", 1, true) then
		return "Epic", 3
	elseif string.find(name, "Rare", 1, true) then
		return "Rare", 2
	end
	return "Common", 1
end

type CachedPuffRefs = {
	Part: BasePart?,
	Labels: { TextLabel },
	CachedAt: number,
}

const PUFF_CACHE_TTL = 1.0
const model_cache: { [Instance]: CachedPuffRefs? } = setmetatable({}, { __mode = "k" }) :: any

const function get_puff_refs(model: Instance): CachedPuffRefs
	const now = os.clock()
	const cached = model_cache[model]
	if cached and (now - cached.CachedAt) < PUFF_CACHE_TTL then
		return cached
	end

	local part: BasePart? = nil
	const stem = model:FindFirstChild("Puffball Stem")
	if stem and stem:IsA("BasePart") then
		part = stem
	elseif model:IsA("Model") and model.PrimaryPart then
		part = model.PrimaryPart
	end

	const labels: { TextLabel } = {}
	if type(model.GetDescendants) == "function" then
		for _, desc in model:GetDescendants() do
			if not part and desc:IsA("BasePart") then
				part = desc
			elseif desc:IsA("TextLabel") then
				table.insert(labels, desc)
			end
		end
	end

	const refs: CachedPuffRefs = {
		Part = part,
		Labels = labels,
		CachedAt = now,
	}
	model_cache[model] = refs
	return refs
end

const function parse_puff_model(model: Instance): PuffInfo?
	const refs = get_puff_refs(model)
	const part = refs.Part
	if not part then
		return nil
	end
	const pos = part.Position

	const field = FindField(pos)
	if not field then
		return nil
	end

	local level = 1
	local time_left = 120
	for _, label in refs.Labels do
		const txt = label.Text
		const lvl_match = string.match(txt, "[Ll]vl%.?%s*(%d+)") or string.match(txt, "[Ll]evel%s*(%d+)")
		if lvl_match then
			level = tonumber(lvl_match) or level
		end
		const mm, ss = string.match(txt, "(%d+):(%d+)")
		if mm and ss then
			time_left = (tonumber(mm) or 0) * 60 + (tonumber(ss) or 0)
		end
	end

	const rarity, rank = parse_rarity(model.Name)
	return {
		Model = model,
		Position = pos,
		Field = field,
		Rarity = rarity,
		RarityRank = rank,
		Level = level,
		TimeLeft = time_left,
	}
end

const function needs_blessing_maintain(): boolean
	if StateConfig["puffs_maintain"] ~= true then
		return false
	end
	const ok, tile = pcall(Remotes.GetBuffTile, "Puffshroom Blessing")
	if not ok or type(tile) ~= "table" then
		return true
	end
	const combo = if type(tile.Combo) == "number" then tile.Combo else 0
	if combo < 100 then
		return true
	end
	if type(tile.TimerStart) == "number" and type(tile.TimerDur) == "number" then
		const now = if workspace and type(workspace.GetServerTimeNow) == "function"
			then workspace:GetServerTimeNow()
			else os.time()
		return ((tile.TimerStart + tile.TimerDur) - now) < 120
	end
	return false
end

const function get_quest_puff_fields(): { [string]: boolean }?
	if StateConfig["quest_enabled"] ~= true or StateConfig["quest_puffs"] ~= true then
		return nil
	end
	const list = Quests.State.Puffshrooms
	if type(list) ~= "table" or #list == 0 then
		return nil
	end
	const wanted: { [string]: boolean } = {}
	for _, q in list do
		if type(q.Field) == "string" and q.Field ~= "" then
			wanted[q.Field] = true
		else
			wanted["*"] = true
		end
	end
	return wanted
end

const function select_best_puffshroom(puffs: { PuffInfo }): PuffInfo?
	const enabled = StateConfig["puffs_enabled"] == true
	const quest_fields = get_quest_puff_fields()
	if not enabled and not quest_fields then
		return nil
	end

	const maintain = enabled and needs_blessing_maintain()
	const min_lvl = if type(StateConfig["puffs_min_lvl"]) == "number" then StateConfig["puffs_min_lvl"] else 1
	const max_lvl = if type(StateConfig["puffs_max_lvl"]) == "number" then StateConfig["puffs_max_lvl"] else 15
	const min_time = if type(StateConfig["puffs_min_time"]) == "number" then StateConfig["puffs_min_time"] else 30
	const min_rarity_name = if type(StateConfig["puffs_min_rarity"]) == "string"
		then StateConfig["puffs_min_rarity"]
		else "Common"
	const min_rank = if maintain then 1 else (RARITY_RANK[min_rarity_name] or 1)
	const bl = StateConfig["puffs_fields_bl"]
	const prio_fields = StateConfig["puffs_priority_fields"]
	const high_lvl = StateConfig["puffs_high_lvl_priority"] == true

	local best: PuffInfo? = nil
	local best_score = -math.huge

	for _, puff in puffs do
		if puff.TimeLeft < min_time then
			continue
		end
		if is_boss_blocking_field(puff.Field) then
			continue
		end

		const matches_quest = quest_fields ~= nil and (quest_fields["*"] == true or quest_fields[puff.Field] == true)
		if not matches_quest then
			if not enabled then
				continue
			end
			if type(bl) == "table" and bl[puff.Field] == true then
				continue
			end
			if not maintain then
				if puff.Level < min_lvl or puff.Level > max_lvl then
					continue
				end
				if puff.RarityRank < min_rank then
					continue
				end
			end
		end

		local score = puff.RarityRank * 1000
		if matches_quest then
			score += 5000
		end
		if type(prio_fields) == "table" and prio_fields[puff.Field] == true then
			score += 2500
		end
		if high_lvl then
			score += puff.Level * 40
		else
			score -= puff.Level * 20
		end
		score += math.min(puff.TimeLeft, 300) * 0.1

		if score > best_score then
			best_score = score
			best = puff
		end
	end

	return best
end

const function scan_puffshrooms(): { PuffInfo }
	const out: { PuffInfo } = {}
	const happenings = if workspace then workspace:FindFirstChild("Happenings") else nil
	const folder = if happenings then happenings:FindFirstChild("Puffshrooms") else nil
	if not folder then
		return out
	end
	for _, child in folder:GetChildren() do
		const info = parse_puff_model(child)
		if info then
			table.insert(out, info)
		end
	end
	return out
end

Manager.Add("puffshrooms", function()
	const enabled = StateConfig["puffs_enabled"] == true
	const quest_fields = get_quest_puff_fields()
	if not enabled and not quest_fields then
		Manager.EnabledTasks.puffshrooms = nil
		return true
	end

	const puffs = scan_puffshrooms()
	const target = select_best_puffshroom(puffs)
	if not target then
		-- Follow landing puffshroom spores if no spawned puffshroom matched yet
		const spores = Items.PuffshroomSpore
		if enabled and type(spores) == "table" then
			const bl = StateConfig["puffs_fields_bl"]
			const now = os.clock()
			for pos, sdata in spores do
				if type(sdata) == "table" and sdata.End > now then
					const sfield = sdata.Field or FindField(pos)
					if sfield and not (type(bl) == "table" and bl[sfield] == true) and not is_boss_blocking_field(sfield) then
						sdata.Field = sfield
						if State.Console then
							State.Console.Status(true, `Chasing Puffshroom Spore ({sfield})`)
						end
						Move(pos + Vector3.new(0, 3, 0), `Puffshroom Spore ({sfield})`)
						return true
					end
				end
			end
		end
		return true
	end

	if target.Field ~= State.FieldName then
		Field.Set(target.Field, true, true)
	end
	if State.Console then
		State.Console.Status(true, `Puffshroom: {target.Rarity} Lvl {target.Level} ({target.Field})`)
	end
	if not Move(target.Position + Vector3.new(0, 3, 0), `Puffshroom ({target.Field})`) then
		return false
	end
	if Context.Cancelled or not State.Active then
		return false
	end
	return "farm"
end)

if StateConfig["puffs_enabled"] == true or (StateConfig["quest_enabled"] == true and StateConfig["quest_puffs"] == true) then
	Manager.EnabledTasks.puffshrooms = true
end

return {
	ParsePuffModel = parse_puff_model,
	SelectBestPuffshroom = select_best_puffshroom,
	ScanPuffshrooms = scan_puffshrooms,
	IsBossBlockingField = is_boss_blocking_field,
	RarityRank = RARITY_RANK,
}