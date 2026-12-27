const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Player = Services.LocalPlayer
const Lighting = Services.Lighting
const Field = require("@s/movement/field")
const Move = require("@s/movement").Move
const Tween = require("@s/movement/tween")
const GlideTo = Tween.GlideTo
const HoldAt = Tween.HoldAt
const WalkTo = require("@s/movement/walk").WalkTo
const DoMemoryMatch = require("@s/features/memory_match")
const WindShrine = require("@s/features/wind_shrine")
const Stickers = require("@s/features/stickers")
const Beequips = require("@s/features/beequips")
const RBC = require("@s/features/rbc")

const LOOT_DROP_TOYS: { [string]: boolean } = {
	["Honeystorm"] = true,
	["Mythic Meteor Shower"] = true,
	["Snow Machine"] = true,
	["Samovar"] = true,
	["Stockings"] = true,
	["Onett's Lid Art"] = true,
	["Beesmas Feast"] = true,
	["Honeyday Candles"] = true,
	["Gingerbread House"] = true,
}

const UP_3 = Vector3.new(0, 3, 0)
const SWEEP_RANGE_SQ = 42 * 42

const EXTRA_BOOST_ITEMS = {
	{ Name = "Loaded Dice", Key = "LoadedDice" },
	{ Name = "Smooth Dice", Key = "SmoothDice" },
	{ Name = "Field Dice", Key = "FieldDice" },
	{ Name = "Glitter", Key = "Glitter" },
}

type FieldBoostKeys = {
	read Full: string,
	read Short: string,
}

const FIELD_BOOST_KEYS: { [string]: FieldBoostKeys } = {}

const function sweep_nearby_toy_loot(origin: Vector3, duration_sec: number)
	const collectibles = if workspace then workspace:FindFirstChild("Collectibles") else nil
	if not collectibles then
		return
	end
	const ox, oy, oz = origin.X, origin.Y, origin.Z
	const deadline = os.clock() + duration_sec
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		local best_tok: BasePart? = nil
		local best_pos: Vector3? = nil
		local best_dist_sq = SWEEP_RANGE_SQ
		for _, tok in collectibles:GetChildren() do
			if tok:IsA("BasePart") and tok.Transparency < 0.9 then
				const pos = tok.Position
				const dy = pos.Y - oy
				if dy >= -10 and dy <= 10 then
					const dx = pos.X - ox
					const dz = pos.Z - oz
					const d_sq = dx * dx + dy * dy + dz * dz
					if d_sq < best_dist_sq then
						best_dist_sq = d_sq
						best_tok = tok
						best_pos = pos
					end
				end
			end
		end
		if best_pos and best_tok then
			if StateConfig["tween_enabled"] == true and StateConfig["tween_farm"] == true then
				const target_tok = best_tok
				const tok_done = function(): boolean
					return Context.Cancelled == true or target_tok.Parent == nil or target_tok.Transparency >= 0.9
				end
				if GlideTo(best_pos, StateConfig["tween_speed"], tok_done, nil, false) then
					HoldAt(best_pos, 0.25, tok_done, true)
				end
			else
				WalkTo(State.Humanoid, State.Root, best_pos, 4)
				task.wait(0.2)
			end
		else
			task.wait(0.35)
		end
	end
end

type ToyEntry = {
	read ConfigKey: string,
	read ToyName: string,
	read Cooldown: number, -- seconds
	read MemoryMatch: boolean?,
	read RequiresCannon: boolean?,
	read RequiresNight: boolean?,
}

const TOY_LIST: { ToyEntry } = {
	-- Miscellaneous
	{ ConfigKey = "wealth_clock", ToyName = "Wealth Clock", Cooldown = 3600 },
	{ ConfigKey = "honeystorm", ToyName = "Honeystorm", Cooldown = 14400 },
	{ ConfigKey = "sprout_summoner", ToyName = "Sprout Summoner", Cooldown = 57600 },
	{ ConfigKey = "meteor", ToyName = "Mythic Meteor Shower", Cooldown = 79200, RequiresCannon = true },

	-- Field Boosters
	{ ConfigKey = "boosters_enabled", ToyName = "Field Booster", Cooldown = 2700 },
	{ ConfigKey = "boosters_enabled", ToyName = "Blue Field Booster", Cooldown = 2700 },
	{ ConfigKey = "boosters_enabled", ToyName = "Red Field Booster", Cooldown = 2700 },

	-- Dispensers
	{ ConfigKey = "dispenser_blueberry", ToyName = "Blueberry Dispenser", Cooldown = 14400 },
	{ ConfigKey = "dispenser_honey", ToyName = "Honey Dispenser", Cooldown = 3600 },
	{ ConfigKey = "dispenser_strawberry", ToyName = "Strawberry Dispenser", Cooldown = 14400 },
	{ ConfigKey = "dispenser_treat", ToyName = "Treat Dispenser", Cooldown = 3600 },
	{ ConfigKey = "dispenser_coconut", ToyName = "Coconut Dispenser", Cooldown = 14400 },
	{ ConfigKey = "dispenser_antpass", ToyName = "Free Ant Pass Dispenser", Cooldown = 7200 },
	{ ConfigKey = "dispenser_robopass", ToyName = "Free Robo Pass Dispenser", Cooldown = 79200 },
	{ ConfigKey = "dispenser_royaljelly", ToyName = "Free Royal Jelly Dispenser", Cooldown = 79200, RequiresCannon = true },
	{ ConfigKey = "dispenser_glue", ToyName = "Glue Dispenser", Cooldown = 79200 },

	-- Beesmas
	{ ConfigKey = "beesmas_feast", ToyName = "Beesmas Feast", Cooldown = 5400 },
	{ ConfigKey = "candles", ToyName = "Honeyday Candles", Cooldown = 14400 },
	{ ConfigKey = "gingerbread_house", ToyName = "Gingerbread House", Cooldown = 7200 },
	{ ConfigKey = "onett_lid_art", ToyName = "Onett's Lid Art", Cooldown = 28800 },
	{ ConfigKey = "samovar", ToyName = "Samovar", Cooldown = 21600 },
	{ ConfigKey = "stockings", ToyName = "Stockings", Cooldown = 3600 },
	{ ConfigKey = "snow_machine", ToyName = "Snow Machine", Cooldown = 7200 },

	-- Memory Match
	{ ConfigKey = "memorymatch_basic", ToyName = "Memory Match", Cooldown = 7200, MemoryMatch = true },
	{ ConfigKey = "memorymatch_mega", ToyName = "Mega Memory Match", Cooldown = 14400, MemoryMatch = true },
	{ ConfigKey = "memorymatch_night", ToyName = "Night Memory Match", Cooldown = 28800, MemoryMatch = true, RequiresNight = true },
	{ ConfigKey = "memorymatch_extreme", ToyName = "Extreme Memory Match", Cooldown = 28800, MemoryMatch = true },
	{ ConfigKey = "memorymatch_winter", ToyName = "Winter Memory Match", Cooldown = 14400, MemoryMatch = true },
}

-- Authoritative BSS night check:
-- 1. Primary: workspace.Platforms.NightPlatforms (BSS LocalPartTools.UpdateNightPlatforms sets CanCollide=true on moon steps at night)
-- 2. Fallback: Lighting.ClockTime (>= 18.5 or <= 5.5)
const function is_night_active(): boolean
	const platforms = if workspace then workspace:FindFirstChild("Platforms") else nil
	const night_platforms = if platforms then platforms:FindFirstChild("NightPlatforms") else nil
	if night_platforms then
		local checked_moon_step = false
		for _, child in night_platforms:GetChildren() do
			if child:IsA("BasePart") and not child:FindFirstChild("OwnToReveal") then
				checked_moon_step = true
				if child.CanCollide then
					return true
				end
			end
		end
		if checked_moon_step then
			return false
		end
	end

	const ok, clock_time = pcall(function()
		return Lighting.ClockTime
	end)
	if ok and type(clock_time) == "number" then
		return clock_time >= 18.5 or clock_time <= 5.5
	end
	return false
end

const function is_booster_allowed(toy_name: string): boolean
	const allowed = StateConfig["boosters_allowed"]
	if type(allowed) ~= "table" or not next(allowed) then
		return true
	end
	return allowed[toy_name] == true
end

const function is_gather_interrupt_allowed(category: string): boolean
	if StateConfig["toys_interrupt"] ~= true then
		return false
	end
	const wl = StateConfig["toys_int_wl"]
	if type(wl) ~= "table" or not next(wl) then
		return true
	end
	return wl[category] == true
end

const function get_field_boost_info(field_name: string, now_override: number?): (number, number)
	const now = if now_override
		then now_override
		elseif workspace and type(workspace.GetServerTimeNow) == "function" then workspace:GetServerTimeNow()
		else os.time()
	local keys = FIELD_BOOST_KEYS[field_name]
	if not keys then
		const short = field_name:gsub(" Field$", ""):gsub(" Patch$", ""):gsub(" Forest$", "")
		keys = {
			Full = `{field_name} Boost`,
			Short = `{short} Boost`,
		}
		FIELD_BOOST_KEYS[field_name] = keys
	end
	const tile = Remotes.GetBuffTile(keys.Full) or Remotes.GetBuffTile(keys.Short)
	if type(tile) ~= "table" then
		return 0, 0
	end
	const combo = if type(tile.Combo) == "number" then tile.Combo else 0
	const rem = if type(tile.TimerStart) == "number" and type(tile.TimerDur) == "number"
		then math.max(0, (tile.TimerStart + tile.TimerDur) - now)
		else 0
	return combo, rem
end

const function try_field_boosters(cache: any): string?
	if StateConfig["boosters_enabled"] ~= true then
		return nil
	end
	const in_rbc = RBC.GetActiveChallenge(cache) ~= nil
	if RBC.ShouldSuppressOutsideRBC("boosters", in_rbc) then
		return nil
	end
	const bl = StateConfig["boosters_fields_bl"]
	const min_boost = if type(StateConfig["boosters_min"]) == "number" then StateConfig["boosters_min"] else 1
	const wanted_boost = if type(StateConfig["boosters_wanted"]) == "number" then StateConfig["boosters_wanted"] else 1
	const min_dice_time = if type(StateConfig["boosters_dice_time"]) == "number" then StateConfig["boosters_dice_time"] else 90
	const require_fb = StateConfig["boosters_required"] == true
	const now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()

	local best_field: string? = nil
	local best_stack = 0
	local best_rem = 0
	for _, fname in Field.AllFields do
		if not Field.FieldNames[fname] or (type(bl) == "table" and bl[fname] == true) then
			continue
		end
		const stack, rem = get_field_boost_info(fname, now)
		if stack > best_stack then
			best_stack = stack
			best_rem = rem
			best_field = fname
		end
	end

	-- Use Dice / Glitter boosters when allowed and below wanted boost
	const allowed = StateConfig["boosters_allowed"]
	const can_use_extra = not require_fb or best_stack > 0
	if can_use_extra and best_stack < wanted_boost and (best_stack == 0 or best_rem >= min_dice_time) and type(cache.Eggs) == "table" and type(allowed) == "table" then
		for _, item in EXTRA_BOOST_ITEMS do
			if allowed[item.Name] == true and (cache.Eggs[item.Key] or 0) > 0 then
				pcall(Remotes.Event.PlayerActivesCommand, { Name = item.Name })
				task.wait(0.4)
				break
			end
		end
	end

	if best_field and best_stack >= min_boost then
		return best_field
	end
	return nil
end

const function try_gummy_beacon(): string?
	if StateConfig["gummy_beacon"] ~= true then
		return nil
	end
	const toys_folder = if workspace then workspace:FindFirstChild("Toys") else nil
	const beacon = if toys_folder then toys_folder:FindFirstChild("Gummy Beacon") else nil
	if beacon and StateConfig["gummy_beacon_activate"] == true then
		const platform = beacon:FindFirstChild("Platform")
		if platform and platform:IsA("BasePart") then
			const ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, beacon)
			if ok_t and color ~= "Red" and disabled ~= true and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true)) then
				if Move(platform.Position + UP_3, "Gummy Beacon") then
					task.wait(0.25)
					pcall(Remotes.Button, "Toys", false, Player, beacon)
					task.wait(0.5)
				end
			end
		end
	end

	if not Remotes.GetBuffInfo("Gummy Beacon") then
		return nil
	end

	const bl = StateConfig["gummy_beacon_fields_bl"]
	for _, fname in Field.AllFields do
		if Field.FieldNames[fname] and not (type(bl) == "table" and bl[fname] == true) then
			return fname
		end
	end
	return nil
end

const function is_toy_ready(
	toy: ToyEntry,
	toy_times: { [string]: number },
	now: number,
	toys_folder_override: Instance?,
	in_rbc_override: boolean?
): boolean
	if StateConfig[toy.ConfigKey] ~= true then
		return false
	end
	if toy.ConfigKey == "boosters_enabled" then
		if not is_booster_allowed(toy.ToyName) then
			return false
		end
		if StateConfig["rbc_booster_srbc"] == true then
			if in_rbc_override ~= nil then
				if not in_rbc_override then
					return false
				end
			else
				const ok_c, cache = pcall(Remotes.Cache)
				if not (ok_c and RBC.GetActiveChallenge(cache) ~= nil) then
					return false
				end
			end
		end
	end
	if toy.RequiresCannon and StateConfig["cannon"] ~= true and StateConfig["tween_enabled"] ~= true then
		return false
	end
	if toy.RequiresNight and not is_night_active() then
		return false
	end

	const last = toy_times[toy.ToyName]
	if type(last) == "number" and (now - last) < toy.Cooldown then
		return false
	end

	const toys_folder = toys_folder_override or workspace:FindFirstChild("Toys")
	const obj = if toys_folder then toys_folder:FindFirstChild(toy.ToyName) else nil
	if not obj then
		return false
	end

	const ok, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, obj)
	if not ok then
		return false
	end
	if color == "Red" or disabled == true then
		return false
	end
	if type(text) == "string" then
		const lower = text:lower()
		if lower:find("cooldown", 1, true) or lower:find("wait", 1, true) or lower:find("requires", 1, true) then
			return false
		end
	end

	return true
end

Manager.Add("toys", function(_context)
	if StateConfig["toys_enabled"] ~= true then
		Manager.EnabledTasks.toys = nil
		return true
	end

	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" or type(cache.ToyTimes) ~= "table" then
		return true
	end

	const now = workspace:GetServerTimeNow()
	const toy_times = cache.ToyTimes
	const toys_folder = workspace:FindFirstChild("Toys")
	if not toys_folder then
		return true
	end
	const in_rbc = RBC.GetActiveChallenge(cache) ~= nil

	for _, toy in TOY_LIST do
		if Context.Cancelled or not State.Active or StateConfig["toys_enabled"] ~= true then
			return false
		end

		if not is_toy_ready(toy, toy_times, now, toys_folder, in_rbc) then
			continue
		end

		const obj = toys_folder:FindFirstChild(toy.ToyName)
		const platform = if obj then obj:FindFirstChild("Platform") else nil
		if not platform or not platform:IsA("BasePart") then
			continue
		end

		if State.Console then
			State.Console.Status(true, `Using toy: {toy.ToyName}`)
		end

		if not Move(platform.Position + UP_3, toy.ToyName) then
			continue
		end

		if Context.Cancelled or not State.Active then
			return false
		end

		task.wait(0.25)
		pcall(Remotes.Button, "Toys", false, Player, obj)
		task.wait(0.5)

		if toy.MemoryMatch then
			task.wait(0.5)
			DoMemoryMatch()
		elseif LOOT_DROP_TOYS[toy.ToyName] then
			task.wait(0.8)
			sweep_nearby_toy_loot(platform.Position, 3.5)
		end
	end

	-- Extended toy-tab automation (Wind Shrine, Stickers, Condenser, Dapper Shop / Beequips)
	if WindShrine.TryDonate(cache) then
		return true
	end
	if not RBC.ShouldSuppressOutsideRBC("stacker", in_rbc) and Stickers.TryStickerStack(cache) then
		return true
	end
	if Stickers.TryDiscardStickers(cache) > 0 then
		return true
	end
	if Stickers.TryStickerPrinter(cache) then
		return true
	end
	if Stickers.TryNectarCondenser(cache) then
		return true
	end
	if Beequips.TryBuyDapperBeequips() then
		return true
	end
	if Beequips.TryDeleteBeequips(cache) > 0 then
		return true
	end

	-- Optional boosted / Winds / Gummy Beacon field focus
	if not (Context :: any).FarmClaimed then
		const boost_field = try_field_boosters(cache) or WindShrine.FindBestWindsField() or try_gummy_beacon()
		if boost_field then
			if boost_field ~= State.FieldName then
				Field.Set(boost_field, true, true)
			end
			return "farm"
		end
	end

	return true
end)

if StateConfig["toys_enabled"] == true then
	Manager.EnabledTasks.toys = true
end

return {
	ToyList = TOY_LIST,
	IsNightActive = is_night_active,
	IsToyReady = is_toy_ready,
	IsGatherInterruptAllowed = is_gather_interrupt_allowed,
	TryFieldBoosters = try_field_boosters,
}
