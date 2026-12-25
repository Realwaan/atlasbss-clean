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
	"Ticket",
	"Sticker Stack",
	"Hive Hub",
}

local last_claim_check = 0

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

	const all_names: { string } = {}
	for _, bname in FIELD_TO_BADGE do
		table.insert(all_names, bname)
	end
	for _, bname in GLOBAL_BADGES do
		table.insert(all_names, bname)
	end

	local claimed = 0
	for _, bname in all_names do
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
	const prio = if type(StateConfig["badges_prio"]) == "string"
		then StateConfig["badges_prio"]
		else "Lowest Pollen Needed"

	const badges_tbl = if type(cache) == "table" and type(cache.Badges) == "table" then cache.Badges else {}
	const totals = if type(cache) == "table" and type(cache.Totals) == "table" then cache.Totals else {}
	const zone_pollen = if type(totals.ZonePollen) == "table" then totals.ZonePollen else {}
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
		if type(bl) == "table" and bl[field_name] == true then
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
				if set_data.Finished == true then
					continue
				end
				if type(set_data.CurrentTier) == "number" then
					tier = set_data.CurrentTier
				end
				if type(set_data.Goal) == "number" and type(set_data.Value) == "number" then
					remaining = math.max(0, set_data.Goal - set_data.Value)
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
		return true
	end

	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		return true
	end

	if claim_on then
		claim_collectible_badges(cache)
	end

	if not farm_on then
		return true
	end

	const target_field = pick_badge_field(cache)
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