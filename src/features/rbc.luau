const Config = require("@s/core/config")
const StateConfig = Config.Values
const Remotes = require("@s/remotes")
const Field = require("@s/movement/field")
const Shops = require("@s/movement/shops")
const Move = require("@s/movement").Move
const Equip = require("@s/features/equipment").Equip
const Stickers = require("@s/features/stickers")
const HiveCells = require("@s/utils/hive_cells")

export type RbcLiveState = {
	Phase: "Idle" | "Bee" | "Upgrade" | "Quest" | "Round" | "End",
	BeeOptions: { any }?,
	UpgradeOptions: { any }?,
	QuestOptions: { any }?,
	MaxQuestRerolls: number,
	LastDialogStart: number,
}

const LiveState: RbcLiveState = {
	Phase = "Idle",
	BeeOptions = nil,
	UpgradeOptions = nil,
	QuestOptions = nil,
	MaxQuestRerolls = 0,
	LastDialogStart = 0,
}

const function ResetLiveState()
	LiveState.Phase = "Idle"
	LiveState.BeeOptions = nil
	LiveState.UpgradeOptions = nil
	LiveState.QuestOptions = nil
	LiveState.MaxQuestRerolls = 0
end

-- Real BSS Cog-granting upgrades verified in ReplicatedStorage/RBCUpgrades.luau (positive CogsPerRound)
const COG_UPGRADES: { [string]: boolean } = {
	Botnet = true,
	Credit = true,
	RAM = true,
	Crypto = true,
	Subscribe = true,
	beeBay = true,
	NFT = true,
	Fission = true,
	["Stack Overflow"] = true,
}

const PRESET_DEFAULTS: { [string]: { BlueField: string, RedField: string, WhiteField: string, Mask: string, Tool: string } } = {
	Blue = {
		BlueField = "Pine Tree Forest",
		RedField = "Rose Field",
		WhiteField = "Spider Field",
		Mask = "Diamond Mask",
		Tool = "Tide Popper",
	},
	Red = {
		BlueField = "Pine Tree Forest",
		RedField = "Pepper Patch",
		WhiteField = "Spider Field",
		Mask = "Demon Mask",
		Tool = "Dark Scythe",
	},
	White = {
		BlueField = "Pine Tree Forest",
		RedField = "Rose Field",
		WhiteField = "Spider Field",
		Mask = "Gummy Mask",
		Tool = "Gummyballer",
	},
}

const DRIVE_KEY_MAP: { [string]: string } = {
	Blue = "BlueDrive",
	Red = "RedDrive",
	White = "WhiteDrive",
	Glitched = "GlitchedDrive",
}

const DRIVE_BUNDLE_MAP: { [string]: string } = {
	Blue = "Robo Bear Blue Drive",
	Red = "Robo Bear Red Drive",
	White = "Robo Bear White Drive",
	Glitched = "Robo Bear Glitched Drive",
}

const MATERIAL_BUFF_MAP: { [string]: string } = {
	["Cloud Vial"] = "Cloud Boost",
	["Jelly Beans"] = "Jelly Bean Sharing",
}

const COLOR_DEFAULT_FIELDS: { [string]: string } = {
	Blue = "Pine Tree Forest",
	Red = "Pepper Patch",
	White = "Spider Field",
}

const BEE_BONUS_SCORE: { [string]: number } = {
	Digital = 250,
	Precise = 60,
	Spicy = 60,
	Buoyant = 60,
	Tadpole = 60,
	Vector = 60,
	Fuzzy = 60,
	Music = 45,
	Baby = 45,
	Bear = 45,
	Tabby = 45,
	Vicious = 45,
}

const EMPTY_TABLE: { [any]: any } = {}

local last_pass_buy = 0

const function ApplyPreset(preset_name: string)
	const spec = PRESET_DEFAULTS[preset_name]
	if not spec then
		return
	end
	Config.Set("rbc_best_blue_field", spec.BlueField, true)
	Config.Set("rbc_best_red_field", spec.RedField, true)
	Config.Set("rbc_best_white_field", spec.WhiteField, true)
	if preset_name == "Blue" then
		Config.Set("rbc_blue_mask", spec.Mask, true)
		Config.Set("rbc_blue_tool", spec.Tool, true)
	elseif preset_name == "Red" then
		Config.Set("rbc_red_mask", spec.Mask, true)
		Config.Set("rbc_red_tool", spec.Tool, true)
	elseif preset_name == "White" then
		Config.Set("rbc_white_mask", spec.Mask, true)
		Config.Set("rbc_white_tool", spec.Tool, true)
	end
end

const function GetActiveChallenge(cache: any): any
	if type(cache) ~= "table" or type(cache.RoboChallenges) ~= "table" then
		return nil
	end
	return cache.RoboChallenges.ActiveChallenge
end

const function GetPlayerCogs(cache: any, active: any): number
	-- Verified against Gui/RoboBearGui.luau:534 & 685: Cogs live in cache.Eggs.Cog
	if type(cache) == "table" and type(cache.Eggs) == "table" and type(cache.Eggs.Cog) == "number" then
		return cache.Eggs.Cog
	end
	if type(active) == "table" and type(active.Cogs) == "number" then
		return active.Cogs
	end
	return 0
end

-- Resolves real BSS RoboBearBeeSelect entries ({ col, row } -> HiveCells.GetCell) as well as { Type = "..." } test tables
const function resolve_bee_option_name(opt: any, cache: any): (string, boolean)
	if type(opt) == "table" then
		if type(opt[1]) == "number" and type(opt[2]) == "number" then
			const cell = HiveCells.GetCell(cache, opt[1], opt[2])
			const bt = HiveCells.GetBeeType(cell)
			return bt or "", HiveCells.HasTrait(cell, "Gifted")
		end
		const name = tostring(opt.Type or opt.Bee or opt.Name or "")
		return name, opt.Gifted == true
	end
	return tostring(opt), false
end

const function PickBestBeeIndex(options: { any }, rerolls_used: number, cache: any?): (number?, boolean)
	if type(options) ~= "table" or #options == 0 then
		return nil, false
	end
	const prio_map = StateConfig["rbc_bee_priority"]
	const want_digital = StateConfig["rbc_reroll_bees"] == true
	const max_rerolls = if type(StateConfig["rbc_reroll_bees_max"]) == "number" then StateConfig["rbc_reroll_bees_max"] else 2

	local has_digital = false
	local best_idx = 1
	local best_score = -math.huge

	for i, opt in options do
		const name, gifted = resolve_bee_option_name(opt, cache)
		if name == "Digital" then
			has_digital = true
		end
		local score = 10
		if gifted then
			score += 20
		end
		if type(prio_map) == "table" and prio_map[name] == true then
			score += 100
		end
		const bonus = BEE_BONUS_SCORE[name]
		if bonus then
			score += bonus
		end
		if score > best_score then
			best_score = score
			best_idx = i
		end
	end

	if want_digital and not has_digital and rerolls_used < max_rerolls then
		const has_cog_info = type(cache) == "table" and type(cache.Eggs) == "table" and type(cache.Eggs.Cog) == "number"
		const reroll_cost = 3 * (rerolls_used + 1)
		if not has_cog_info or cache.Eggs.Cog >= reroll_cost then
			return nil, true
		end
	end
	return best_idx, false
end

-- Inspects real BSS QuestOption ({ Tasks = { ... }, Reward = number }) and simplified fixtures
const function inspect_quest_option(q: any): (string, number, boolean)
	if type(q) ~= "table" then
		return "", 10, false
	end
	const cogs = if type(q.Reward) == "number"
		then q.Reward
		elseif type(q.Cogs) == "number" then q.Cogs
		else 10
	local color = if type(q.Color) == "string" then q.Color else ""
	local has_convert = q.HasConvert == true

	if type(q.Tasks) == "table" then
		for _, t in ipairs(q.Tasks) do
			if type(t) == "table" then
				if color == "" and type(t.Color) == "string" then
					color = t.Color
				end
				if type(t.Type) == "string" and string.find(t.Type, "Convert", 1, true) then
					has_convert = true
				end
			end
		end
	end
	return color, cogs, has_convert
end

const function PickBestQuestIndex(options: { any }, round: number, quest_rerolls: number?, max_rerolls: number?): (number?, boolean)
	if type(options) ~= "table" or #options == 0 then
		return nil, false
	end
	const preset = if type(StateConfig["rbc_preset"]) == "string" then StateConfig["rbc_preset"] else "Red"
	const highest_cog = StateConfig["rbc_highest_cog"] == true
	const allow_convert = StateConfig["rbc_cog_convert"] == true
	const cog_max_round = if type(StateConfig["rbc_cog_max_round"]) == "number" then StateConfig["rbc_cog_max_round"] else 9
	const reroll_color = StateConfig["rbc_reroll_quests"] == true
	const reroll_min = if type(StateConfig["rbc_reroll_quests_min"]) == "number" then StateConfig["rbc_reroll_quests_min"] else 10

	local best_idx = 1
	local best_score = -math.huge
	local matched_hive_color = false

	for i, q in options do
		local score = 0
		const color, cogs, is_convert = inspect_quest_option(q)

		if color == preset then
			score += 100
			matched_hive_color = true
		end
		if highest_cog and round <= cog_max_round then
			if not is_convert or allow_convert then
				score += cogs * 5
			else
				score -= 80
			end
		elseif is_convert and not allow_convert then
			score -= 60
		end
		if score > best_score then
			best_score = score
			best_idx = i
		end
	end

	const can_reroll = max_rerolls == nil or (quest_rerolls or 0) < max_rerolls
	if reroll_color and round >= reroll_min and not matched_hive_color and can_reroll then
		return nil, true
	end
	return best_idx, false
end

const function PickUpgradeIndex(options: { any }, cogs: number): number?
	if type(options) ~= "table" or #options == 0 then
		return nil
	end
	const buy_cog = StateConfig["rbc_cog_upgrades"] == true
	const buy_custom = StateConfig["rbc_upgrades"] == true
	const custom_map = StateConfig["rbc_custom_upgrades"]

	for i, upg in options do
		-- Real BSS marks already-purchased upgrade slots as the string "None"
		if upg == "None" or type(upg) ~= "table" then
			continue
		end
		const name = tostring(upg[1] or upg.Name or "")
		const cost = if type(upg[2]) == "number" then upg[2] elseif type(upg.Cost) == "number" then upg.Cost else 999
		if cost > cogs then
			continue
		end
		if buy_cog and (COG_UPGRADES[name] == true or string.find(string.lower(name), "cog", 1, true) ~= nil) then
			return i
		end
		if buy_custom and type(custom_map) == "table" and custom_map[name] == true then
			return i
		end
	end
	return nil
end

const function ResolveRBCField(color: string?): string
	const c = color or (if type(StateConfig["rbc_preset"]) == "string" then StateConfig["rbc_preset"] else "Red")
	local chosen: any = nil
	if c == "Blue" then
		chosen = StateConfig["rbc_best_blue_field"]
	elseif c == "Red" then
		chosen = StateConfig["rbc_best_red_field"]
	elseif c == "White" then
		chosen = StateConfig["rbc_best_white_field"]
	end
	if type(chosen) == "string" and chosen ~= "None" and Field.FieldNames[chosen] then
		return chosen
	end
	return COLOR_DEFAULT_FIELDS[c] or "Rose Field"
end

const function ApplyRoundEquipment(round: number, color: string?)
	const c = color or (if type(StateConfig["rbc_preset"]) == "string" then StateConfig["rbc_preset"] else "Red")
	if StateConfig["rbc_mask"] == true then
		const min_r = if type(StateConfig["rbc_mask_min_round"]) == "number" then StateConfig["rbc_mask_min_round"] else 5
		if round >= min_r then
			const mask = if c == "Blue"
				then StateConfig["rbc_blue_mask"]
				elseif c == "Red" then StateConfig["rbc_red_mask"]
				else StateConfig["rbc_white_mask"]
			if type(mask) == "string" then
				pcall(Equip, mask)
			end
		end
	end
	if StateConfig["rbc_tool"] == true then
		const min_r = if type(StateConfig["rbc_tool_min_round"]) == "number" then StateConfig["rbc_tool_min_round"] else 4
		if round >= min_r then
			const tool = if c == "Blue"
				then StateConfig["rbc_blue_tool"]
				elseif c == "Red" then StateConfig["rbc_red_tool"]
				else StateConfig["rbc_white_tool"]
			if type(tool) == "string" then
				pcall(Equip, tool)
			end
		end
	end
end

const function TryBuyDrivesAndPass(cache: any): boolean
	const want_pass = StateConfig["rbc_buy_pass"] == true
	const buy_drives = StateConfig["rbc_buy_drives"]
	local has_drive_cfg = false
	if type(buy_drives) == "table" then
		for _, enabled in buy_drives do
			if enabled == true then
				has_drive_cfg = true
				break
			end
		end
	end
	if not want_pass and not has_drive_cfg then
		return false
	end

	const eggs = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else EMPTY_TABLE

	if want_pass and (eggs.RoboPass or 0) <= 0 then
		const now = os.clock()
		const cd_mins = if type(StateConfig["rbc_pass_cooldown"]) == "number" then StateConfig["rbc_pass_cooldown"] else 0
		if (now - last_pass_buy) >= (cd_mins * 60) then
			const toys = if workspace then workspace:FindFirstChild("Toys") else nil
			const disp = if toys then toys:FindFirstChild("Free Robo Pass Dispenser") else nil
			const platform = if disp then disp:FindFirstChild("Platform") else nil
			const player = require("@s/services").LocalPlayer
			if disp and platform and platform:IsA("BasePart") then
				const ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, player, disp)
				if ok_t and color ~= "Red" and disabled ~= true and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true)) then
					if Move(platform.Position + Vector3.new(0, 3, 0), "Free Robo Pass Dispenser") then
						last_pass_buy = now
						pcall(Remotes.Event.ToyEvent, "Free Robo Pass Dispenser")
						task.wait(0.4)
						return true
					end
				end
			end
		end
	end

	if has_drive_cfg then
		for color_name, enabled in buy_drives do
			if enabled == true then
				const dkey = DRIVE_KEY_MAP[color_name]
				const bundle_name = DRIVE_BUNDLE_MAP[color_name]
				if dkey and bundle_name and (eggs[dkey] or 0) < 5 then
					if Move(Shops.DigitalBeeShop, `Buy {color_name} Drive`) then
						pcall(Remotes.Event.ItemPackageEvent, "Purchase", { Category = "Bundle", Type = bundle_name, Amount = 1 })
						task.wait(0.35)
						return true
					end
				end
			end
		end
	end
	return false
end

const function ApplyRoundBoosts(cache: any, round: number)
	if StateConfig["rbc_stacker"] == true then
		const min_r = if type(StateConfig["rbc_stacker_round"]) == "number" then StateConfig["rbc_stacker_round"] else 20
		if round >= min_r then
			Stickers.TryStickerStack(cache, true)
		end
	end
	if StateConfig["rbc_boosters"] == true then
		const min_r = if type(StateConfig["rbc_boosters_round"]) == "number" then StateConfig["rbc_boosters_round"] else 20
		if round >= min_r and type(cache.Eggs) == "table" then
			if (cache.Eggs.LoadedDice or 0) > 0 then
				pcall(Remotes.Event.PlayerActivesCommand, { Name = "Loaded Dice" })
			elseif (cache.Eggs.SmoothDice or 0) > 0 then
				pcall(Remotes.Event.PlayerActivesCommand, { Name = "Smooth Dice" })
			elseif (cache.Eggs.FieldDice or 0) > 0 then
				pcall(Remotes.Event.PlayerActivesCommand, { Name = "Field Dice" })
			end
		end
	end
	if StateConfig["rbc_materials"] == true then
		const mats = StateConfig["rbc_materials_list"]
		const eggs = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else nil
		if type(mats) == "table" then
			for mat_name, on in mats do
				if on ~= true then
					continue
				end
				const egg_key = mat_name:gsub("%s+", "")
				if eggs and (eggs[egg_key] or 0) <= 0 then
					continue
				end
				const buff_name = MATERIAL_BUFF_MAP[mat_name] or mat_name
				if not Remotes.GetBuffInfo(buff_name) then
					pcall(Remotes.Event.PlayerActivesCommand, { Name = mat_name })
				end
			end
		end
	end
end

const function ShouldSuppressOutsideRBC(kind: "boosters" | "stacker", in_rbc: boolean): boolean
	if in_rbc then
		return false
	end
	if kind == "boosters" then
		return StateConfig["rbc_booster_srbc"] == true
	end
	return StateConfig["rbc_stacker_rbc"] == true
end

const function CheckHomepageReady(cache: any, round: number): boolean
	if StateConfig["rbc_homepage"] ~= true then
		return false
	end
	const min_lvl = if type(StateConfig["rbc_homepage_min"]) == "number" then StateConfig["rbc_homepage_min"] else 1
	return round >= min_lvl and type(cache) == "table"
end

return {
	LiveState = LiveState,
	ResetLiveState = ResetLiveState,
	CogUpgrades = COG_UPGRADES,
	ApplyPreset = ApplyPreset,
	GetActiveChallenge = GetActiveChallenge,
	GetPlayerCogs = GetPlayerCogs,
	PickBestBeeIndex = PickBestBeeIndex,
	PickBestQuestIndex = PickBestQuestIndex,
	PickUpgradeIndex = PickUpgradeIndex,
	ResolveRBCField = ResolveRBCField,
	ApplyRoundEquipment = ApplyRoundEquipment,
	TryBuyDrivesAndPass = TryBuyDrivesAndPass,
	ApplyRoundBoosts = ApplyRoundBoosts,
	ShouldSuppressOutsideRBC = ShouldSuppressOutsideRBC,
	CheckHomepageReady = CheckHomepageReady,
}