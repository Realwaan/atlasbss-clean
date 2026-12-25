const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Field = require("@s/movement/field")
const Move = require("@s/movement").Move
const WalkTo = require("@s/movement/walk").WalkTo

type BugEntry = {
	read ConfigKey: string,
	read Label: string,
	read Spawner: string,
	read Field: string,
}

-- Verified verbatim against BSS workspace.MonsterSpawners (23 spawners)
const BUG_RUN_LIST: { BugEntry } = {
	{ ConfigKey = "ladybug", Label = "Ladybug", Spawner = "Ladybug Bush", Field = "Clover Field" },
	{ ConfigKey = "ladybug", Label = "Ladybug", Spawner = "Ladybug Bush 2", Field = "Strawberry Field" },
	{ ConfigKey = "ladybug", Label = "Ladybug", Spawner = "Ladybug Bush 3", Field = "Strawberry Field" },
	{ ConfigKey = "ladybug", Label = "Ladybug", Spawner = "MushroomBush", Field = "Mushroom Field" },

	{ ConfigKey = "beetle", Label = "Rhino Beetle", Spawner = "Rhino Bush", Field = "Clover Field" },
	{ ConfigKey = "beetle", Label = "Rhino Beetle", Spawner = "Rhino Cave 1", Field = "Blue Flower Field" },
	{ ConfigKey = "beetle", Label = "Rhino Beetle", Spawner = "Rhino Cave 2", Field = "Bamboo Field" },
	{ ConfigKey = "beetle", Label = "Rhino Beetle", Spawner = "Rhino Cave 3", Field = "Bamboo Field" },
	{ ConfigKey = "beetle", Label = "Rhino Beetle", Spawner = "PineappleBeetle", Field = "Pineapple Patch" },

	{ ConfigKey = "spider", Label = "Spider", Spawner = "Spider Cave", Field = "Spider Field" },

	{ ConfigKey = "mantis", Label = "Mantis", Spawner = "ForestMantis1", Field = "Pine Tree Forest" },
	{ ConfigKey = "mantis", Label = "Mantis", Spawner = "ForestMantis2", Field = "Pine Tree Forest" },
	{ ConfigKey = "mantis", Label = "Mantis", Spawner = "PineappleMantis1", Field = "Pineapple Patch" },

	{ ConfigKey = "scorpion", Label = "Scorpion", Spawner = "RoseBush", Field = "Rose Field" },
	{ ConfigKey = "scorpion", Label = "Scorpion", Spawner = "RoseBush2", Field = "Rose Field" },

	{ ConfigKey = "werewolf", Label = "Werewolf", Spawner = "WerewolfCave", Field = "Cactus Field" },
}

const COMBAT_KEYS = {
	"ladybug",
	"beetle",
	"spider",
	"mantis",
	"scorpion",
	"werewolf",
	"tunnel_bear",
	"king_beetle",
	"crab",
	"snail",
	"mondo",
}

const TUNNEL_START = Vector3.new(507, 5, -45)
const TUNNEL_MID = Vector3.new(470, 5, -45)
const TUNNEL_END = Vector3.new(410, 5, -45)
const KING_BEETLE_ARENA = Vector3.new(187, 4, 140)

local last_stinger = 0
local last_oil = 0

const function any_combat_enabled(): boolean
	for _, k in COMBAT_KEYS do
		if StateConfig[k] == true then
			return true
		end
	end
	return false
end

const function maybe_use_combat_buffs(boss_label: string)
	const now = os.clock()
	if StateConfig["stingers"] == true and (now - last_stinger) >= 28 then
		const wl = StateConfig["stingers_wl"]
		if type(wl) ~= "table" or not next(wl) or wl[boss_label] == true then
			if not Remotes.GetBuffInfo("Stinger") then
				last_stinger = now
				pcall(Remotes.Event.PlayerActivesCommand, { Name = "Stinger" })
			end
		end
	end
	if boss_label == "Coconut Crab" and StateConfig["crab_oil"] == true and (now - last_oil) >= 30 then
		if not Remotes.GetBuffInfo("Oil") then
			last_oil = now
			pcall(Remotes.Event.PlayerActivesCommand, { Name = "Oil" })
		end
	end
end

const function find_field_part(field_name: string): BasePart?
	const zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
	const zone = if zones then zones:FindFirstChild(field_name) else nil
	if zone and zone:IsA("BasePart") then
		return zone
	end
	return nil
end

const function circle_fight(spawner: string, center: Vector3, radius: number, max_sec: number, boss_label: string?): boolean
	const deadline = os.clock() + max_sec
	local angle = 0
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Remotes.IsMobReady(spawner) then
			task.wait(0.8)
			return true
		end
		if boss_label then
			maybe_use_combat_buffs(boss_label)
		end
		angle += 0.9
		const target = center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		WalkTo(State.Humanoid, State.Root, target, 4)
		task.wait(0.25)
	end
	return not Remotes.IsMobReady(spawner)
end

const function run_tunnel_bear(): boolean
	if StateConfig["tunnel_bear"] ~= true or not Remotes.IsMobReady("TunnelBear") then
		return false
	end
	if State.Console then
		State.Console.Status(true, "Fighting Tunnel Bear")
	end
	if not Move(TUNNEL_START, "Tunnel Bear") then
		return false
	end

	const deadline = os.clock() + 35
	const waypoints = { TUNNEL_MID, TUNNEL_END }
	local wp_idx = 1
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Remotes.IsMobReady("TunnelBear") then
			task.wait(1.2)
			return true
		end
		maybe_use_combat_buffs("Tunnel Bear")
		WalkTo(State.Humanoid, State.Root, waypoints[wp_idx], 4)
		if wp_idx < #waypoints then
			wp_idx += 1
		end
		task.wait(0.6)
	end
	return true
end

const function run_king_beetle(): boolean
	if StateConfig["king_beetle"] ~= true or not Remotes.IsMobReady("King Beetle Cave") then
		return false
	end
	if State.Console then
		State.Console.Status(true, "Fighting King Beetle")
	end
	if not Move(KING_BEETLE_ARENA, "King Beetle") then
		return false
	end
	return circle_fight("King Beetle Cave", KING_BEETLE_ARENA, 16, 45, "King Beetle")
end

const function run_coconut_crab(): boolean
	if StateConfig["crab"] ~= true or not Remotes.IsMobReady("CoconutCrab") then
		return false
	end
	const zone = find_field_part("Coconut Field")
	if not zone then
		return false
	end
	if State.Console then
		State.Console.Status(true, "Fighting Coconut Crab")
	end
	if not Move(zone.Position + Vector3.new(0, 3, 18), "Coconut Crab") then
		return false
	end
	return circle_fight("CoconutCrab", zone.Position + Vector3.new(0, 3, 12), 14, 180, "Coconut Crab")
end

const function run_mondo_chick(): boolean
	if StateConfig["mondo"] ~= true then
		return false
	end
	const now_t = os.date("!*t") :: { min: number, sec: number }
	const max_min = if type(StateConfig["mondo_time"]) == "number" then StateConfig["mondo_time"] else 15
	const prep = StateConfig["mondo_prep"] == true
	const prep_sec = if type(StateConfig["mondo_prep_time"]) == "number" then StateConfig["mondo_prep_time"] else 20

	const in_window = now_t.min < max_min or (prep and now_t.min == 59 and (60 - now_t.sec) <= prep_sec)
	if not in_window then
		return false
	end

	const monsters_folder = if workspace then workspace:FindFirstChild("Monsters") else nil
	local mondo_alive = false
	if monsters_folder then
		for _, m in monsters_folder:GetChildren() do
			if string.find(m.Name, "Mondo Chick", 1, true) then
				mondo_alive = true
				break
			end
		end
	end
	if not mondo_alive and not (prep and now_t.min == 59) then
		return false
	end

	const zone = find_field_part("Mountain Top Field")
	if not zone then
		return false
	end
	if State.Console then
		State.Console.Status(true, "Fighting Mondo Chick")
	end
	if not Move(zone.Position + Vector3.new(0, 3, 0), "Mountain Top Field") then
		return false
	end

	maybe_use_combat_buffs("Mondo Chick")
	task.wait(1)
	return true
end

const function run_bug_run(): boolean
	for _, bug in BUG_RUN_LIST do
		if Context.Cancelled or not State.Active then
			return false
		end
		if StateConfig[bug.ConfigKey] ~= true then
			continue
		end
		if not Remotes.IsMobReady(bug.Spawner) then
			continue
		end
		const zone = find_field_part(bug.Field)
		if not zone then
			continue
		end

		if State.Console then
			State.Console.Status(true, `Killing {bug.Label} ({bug.Field})`)
		end
		if not Move(zone.Position + Vector3.new(0, 3, 0), bug.Field) then
			continue
		end

		circle_fight(bug.Spawner, zone.Position + Vector3.new(0, 3, 0), 12, 18, nil)
		return true
	end
	return false
end

Manager.Add("combat", function()
	if not any_combat_enabled() then
		Manager.EnabledTasks.combat = nil
		return true
	end

	if run_mondo_chick() then
		return true
	end
	if run_tunnel_bear() then
		return true
	end
	if run_king_beetle() then
		return true
	end
	if run_coconut_crab() then
		return true
	end
	if run_bug_run() then
		return true
	end

	-- Stump Snail AFK training delegates to field farming inside Stump Field
	if StateConfig["snail"] == true and Remotes.IsMobReady("StumpSnail") then
		if State.FieldName ~= "Stump Field" then
			Field.Set("Stump Field", true, true)
		end
		if State.Console then
			State.Console.Status(true, "Training Stump Snail")
		end
		return "farm"
	end

	return true
end)

if any_combat_enabled() then
	Manager.EnabledTasks.combat = true
end

return {
	BugRunList = BUG_RUN_LIST,
	AnyCombatEnabled = any_combat_enabled,
}
