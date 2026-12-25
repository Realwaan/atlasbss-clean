const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Player = Services.LocalPlayer
const Lighting = Services.Lighting
const Move = require("@s/movement").Move
const DoMemoryMatch = require("@s/features/memory_match")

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

const function is_toy_ready(toy: ToyEntry, toy_times: { [string]: number }, now: number): boolean
	if StateConfig[toy.ConfigKey] ~= true then
		return false
	end
	if toy.ConfigKey == "boosters_enabled" and not is_booster_allowed(toy.ToyName) then
		return false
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

	const toys_folder = workspace:FindFirstChild("Toys")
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

	for _, toy in TOY_LIST do
		if Context.Cancelled or not State.Active or StateConfig["toys_enabled"] ~= true then
			return false
		end

		if not is_toy_ready(toy, toy_times, now) then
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

		if not Move(platform.Position + Vector3.new(0, 3, 0), toy.ToyName) then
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
}
