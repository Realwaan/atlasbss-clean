const Manager = require("@s/core/manager")
const State = require("@s/state")
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Field = require("@s/movement/field")

-- Canonical BSS field-to-badge names verified against ReplicatedStorage/Badges/init.luau
const FIELD_TO_BADGE: { [string]: string } = {
	["Sunflower Field"] = "Sunflower",
	["Dandelion Field"] = "Dandelion",
	["Mushroom Field"] = "Mushroom",
	["Blue Flower Field"] = "Blue Flower",
	["Clover Field"] = "Clover",
	["Strawberry Field"] = "Strawberry",
	["Spider Field"] = "Spider",
	["Bamboo Field"] = "Bamboo",
	["Pineapple Patch"] = "Pineapple",
	["Stump Field"] = "Stump",
	["Cactus Field"] = "Cactus",
	["Pumpkin Patch"] = "Pumpkin",
	["Pine Tree Forest"] = "Pine Tree",
	["Rose Field"] = "Rose",
	["Mountain Top Field"] = "Mountain Top",
	["Coconut Field"] = "Coconut",
	["Pepper Patch"] = "Pepper",
}

-- Standard field badge pollen thresholds (Cadet -> Hotshot -> Ace -> Master -> Grandmaster)
const DEFAULT_TIER_GOALS = {
	[0] = 10_000,
	[1] = 100_000,
	[2] = 1_000_000,
	[3] = 25_000_000,
	[4] = 250_000_000,
}

const GLOBAL_BADGES = {
	"Honey",
	"Quest",
	"Battle",
	"Ability",
	"Goo",
	"Playtime",
	"Hive Combo",
	"Sticker Stack",
	"Hive Hub",
}

const ALL_BADGE_NAMES: { string } = {}
for _, bname in FIELD_TO_BADGE do
	table.insert(ALL_BADGE_NAMES, bname)
end
for _, bname in GLOBAL_BADGES do
	table.insert(ALL_BADGE_NAMES, bname)
end

const EMPTY_TABLE: { [any]: any } = {}
const BADGE_PICK_INTERVAL = 5

local last_claim_check = 0
local last_badge_pick = 0
local last_badge_field: string? = nil
local last_badge_prio: any = nil
local last_badge_bl: any = nil
local badge_pick_valid = false

const function get_badges_module(): any
	const rs = Services.ReplicatedStorage
	const mod = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("Badges") else nil
	if mod then
		const ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			return res
		end
	end
	return nil
end

const function claim_collectible_badges(cache: any): number
	if StateConfig["badges_claim"] ~= true then
		return 0
	end
	const now = os.clock()
	if now - last_claim_check < 15 then
		return 0
	end
	last_claim_check = now

	const badges_mod = get_badges_module()
	if not badges_mod or type(badges_mod.GetSetData) ~= "function" then
		return 0
	end

	local claimed = 0
	for _, bname in ALL_BADGE_NAMES do
		const ok, set_data = pcall(badges_mod.GetSetData, bname, cache)
		if ok and type(set_data) == "table" and set_data.Collectible == true then
			const cok = pcall(Remotes.Event.BadgeEvent, "Collect", bname)
			if cok then
				claimed += 1
				if State.Console then
					State.Console.Log(`Claimed badge: {bname} (Tier {tostring(set_data.NextTier)})`)
				end
			end
		end
	end
	return claimed
end

const function pick_badge_field(cache: any): string?
	const bl = StateConfig["badges_bl"]
	const has_bl = type(bl) == "table"
	const prio = if type(StateConfig["badges_prio"]) == "string"
		then StateConfig["badges_prio"]
		else "Lowest Pollen Needed"

	const badges_tbl = if type(cache) == "table" and type(cache.Badges) == "table" then cache.Badges else EMPTY_TABLE
	const totals = if type(cache) == "table" and type(cache.Totals) == "table" then cache.Totals else EMPTY_TABLE
	const zone_pollen = if type(totals.ZonePollen) == "table" then totals.ZonePollen else EMPTY_TABLE
	const badges_mod = get_badges_module()

	local best_field: string? = nil
	local best_metric = math.huge
	if prio == "Highest Level" then
		best_metric = -math.huge
	end

	for field_name, badge_key in FIELD_TO_BADGE do
		if not Field.FieldNames[field_name] then
			continue
		end
		if has_bl and bl[field_name] == true then
			continue
		end

		local tier = if type(badges_tbl[badge_key]) == "number" then badges_tbl[badge_key] else 0
		if tier >= 5 then
			continue -- Grandmaster already earned
		end

		local remaining = math.max(0, (DEFAULT_TIER_GOALS[tier] or 250_000_000) - (zone_pollen[field_name] or 0))
		if badges_mod and type(badges_mod.GetSetData) == "function" then
			const ok, set_data = pcall(badges_mod.GetSetData, badge_key, cache)
			if ok and type(set_data) == "table" then
				if set_data.NextTier == nil and set_data.LastTier ~= nil then
					continue
				end
				if type(set_data.LastTier) == "number" then
					tier = set_data.LastTier
				end
				if type(set_data.GoalAmount) == "number" and type(set_data.CurrentAmount) == "number" then
					remaining = math.max(0, set_data.GoalAmount - set_data.CurrentAmount)
				end
			end
		end

		if prio == "Highest Level" then
			if tier > best_metric then
				best_metric = tier
				best_field = field_name
			end
		elseif prio == "Lowest Level" then
			if tier < best_metric then
				best_metric = tier
				best_field = field_name
			end
		else
			-- Lowest Pollen Needed
			if remaining < best_metric then
				best_metric = remaining
				best_field = field_name
			end
		end
	end

	return best_field
end

Manager.Add("badges", function()
	const farm_on = StateConfig["badges"] == true
	const claim_on = StateConfig["badges_claim"] == true
	if not farm_on and not claim_on then
		Manager.EnabledTasks.badges = nil
		badge_pick_valid = false
		last_badge_field = nil
		return true
	end

	const now = os.clock()
	const need_claim = claim_on and (now - last_claim_check) >= 15
	const cur_prio = StateConfig["badges_prio"]
	const cur_bl = StateConfig["badges_bl"]
	const need_pick = farm_on
		and (
			not badge_pick_valid
			or (now - last_badge_pick) >= BADGE_PICK_INTERVAL
			or cur_prio ~= last_badge_prio
			or cur_bl ~= last_badge_bl
			or (last_badge_field ~= nil and type(cur_bl) == "table" and cur_bl[last_badge_field] == true)
		)

	if not need_claim and not need_pick then
		if farm_on and last_badge_field and not (State.Context :: any).FarmClaimed then
			if last_badge_field ~= State.FieldName then
				Field.Set(last_badge_field, true, true)
			end
			return "farm"
		end
		return true
	end

	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		return true
	end

	local claimed = 0
	if need_claim then
		claimed = claim_collectible_badges(cache)
	end

	if not farm_on or (State.Context :: any).FarmClaimed then
		return true
	end

	if need_pick or claimed > 0 then
		last_badge_field = pick_badge_field(cache)
		last_badge_pick = now
		last_badge_prio = cur_prio
		last_badge_bl = cur_bl
		badge_pick_valid = true
	end

	const target_field = last_badge_field
	if not target_field then
		return true
	end

	if target_field ~= State.FieldName then
		Field.Set(target_field, true, true)
	end
	if State.Console then
		State.Console.Status(true, `Farming Badge: {FIELD_TO_BADGE[target_field]} ({target_field})`)
	end
	return "farm"
end)

if StateConfig["badges"] == true or StateConfig["badges_claim"] == true then
	Manager.EnabledTasks.badges = true
end

return {
	FieldToBadge = FIELD_TO_BADGE,
	PickBadgeField = pick_badge_field,
	ClaimCollectibleBadges = claim_collectible_badges,
}