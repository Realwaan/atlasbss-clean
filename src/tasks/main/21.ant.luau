const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Player = Services.LocalPlayer
const Move = require("@s/movement").Move
const WalkTo = require("@s/movement/walk").WalkTo
const Quests = require("@s/features/quests")

const ANT_ARENA_CENTER = Vector3.new(96, 33, 495)
const ANT_X, ANT_Y, ANT_Z = ANT_ARENA_CENTER.X, ANT_ARENA_CENTER.Y, ANT_ARENA_CENTER.Z
const UP_3 = Vector3.new(0, 3, 0)
local last_stinger = 0
local last_starsaw = 0

const function wants_ant_challenge(): boolean
	if StateConfig["ant"] == true then
		return true
	end
	if StateConfig["quest_enabled"] == true and StateConfig["quest_ants"] == true then
		for _, q in Quests.State.Priority do
			if q.Type == "Ant" then
				return true
			end
		end
	end
	return false
end

const function has_ant_pass(cache: any): boolean
	return type(cache) == "table" and type(cache.Eggs) == "table" and (cache.Eggs["AntPass"] or 0) > 0
end

const function maybe_use_ant_combat_buffs()
	const now = os.clock()
	if StateConfig["stingers"] == true and (now - last_stinger) >= 28 then
		const wl = StateConfig["stingers_wl"]
		if type(wl) ~= "table" or not next(wl) or wl["Ant Challenge"] == true then
			if not Remotes.GetBuffInfo("Stinger") then
				last_stinger = now
				pcall(Remotes.Event.PlayerActivesCommand, { Name = "Stinger" })
			end
		end
	end
	if StateConfig["starsaw"] == true and (now - last_starsaw) >= 28 then
		const wl = StateConfig["starsaw_wl"]
		if type(wl) ~= "table" or not next(wl) or wl["Ant Challenge"] == true then
			if not Remotes.GetBuffInfo("Star Saw") then
				last_starsaw = now
				pcall(Remotes.Event.PlayerActivesCommand, { Name = "Stinger" })
			end
		end
	end
end

const function try_buy_ant_pass(): boolean
	if StateConfig["ant_buy_pass"] ~= true then
		return false
	end
	const toys = if workspace then workspace:FindFirstChild("Toys") else nil
	const dispenser = if toys then (toys:FindFirstChild("Ant Pass Dispenser") or toys:FindFirstChild("Free Ant Pass Dispenser")) else nil
	const platform = if dispenser then dispenser:FindFirstChild("Platform") else nil
	if platform and platform:IsA("BasePart") then
		if Move(platform.Position + Vector3.new(0, 3, 0), "Buy Ant Pass") then
			task.wait(0.25)
			pcall(Remotes.Button, "Toys", false, Player, dispenser)
			task.wait(0.5)
			return true
		end
	end
	const ok = pcall(Remotes.Event.ItemPackageEvent, "Purchase", { Category = "Eggs", Type = "AntPass", Amount = 1 })
	return ok
end

Manager.Add("antchallenge", function()
	if not wants_ant_challenge() then
		Manager.EnabledTasks.antchallenge = nil
		return true
	end

	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		return true
	end

	if not has_ant_pass(cache) then
		if not try_buy_ant_pass() then
			return true
		end
	end

	const toys = if workspace then workspace:FindFirstChild("Toys") else nil
	const gate = if toys then toys:FindFirstChild("Ant Challenge") else nil
	const platform = if gate then gate:FindFirstChild("Platform") else nil
	if not gate or not platform or not platform:IsA("BasePart") then
		return true
	end

	if State.Console then
		State.Console.Status(true, "Starting Ant Challenge")
	end
	if not Move(platform.Position + UP_3, "Ant Challenge") then
		return false
	end
	if Context.Cancelled or not State.Active then
		return false
	end

	task.wait(0.25)
	pcall(Remotes.Button, "Toys", false, Player, gate)
	task.wait(1.0)

	const deadline = os.clock() + 135
	const grace_end = deadline - 125
	local angle = 0
	while State.Active and not Context.Cancelled do
		const now = os.clock()
		if now >= deadline then
			break
		end
		if now > grace_end and not Remotes.GetBuffInfo("Ant Challenge") then
			break
		end
		maybe_use_ant_combat_buffs()
		angle += 0.85
		const target = Vector3.new(ANT_X + math.cos(angle) * 26, ANT_Y, ANT_Z + math.sin(angle) * 14)
		WalkTo(State.Humanoid, State.Root, target, 4)
		task.wait(0.2)
	end

	return true
end)

if StateConfig["ant"] == true or (StateConfig["quest_enabled"] == true and StateConfig["quest_ants"] == true) then
	Manager.EnabledTasks.antchallenge = true
end

return {
	WantsAntChallenge = wants_ant_challenge,
	HasAntPass = has_ant_pass,
	TryBuyAntPass = try_buy_ant_pass,
}