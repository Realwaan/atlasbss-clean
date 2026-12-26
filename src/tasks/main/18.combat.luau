const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Player = Services.LocalPlayer
const Items = require("@s/listeners/state").Items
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
	"snowbear",
	"roboparty",
	"roboparty_spawn",
}

const TUNNEL_START = Vector3.new(507, 5, -45)
const TUNNEL_MID = Vector3.new(470, 5, -45)
const TUNNEL_END = Vector3.new(410, 5, -45)
const TUNNEL_WAYPOINTS = { TUNNEL_MID, TUNNEL_END }
const KING_BEETLE_ARENA = Vector3.new(187, 4, 140)
const UP_3 = Vector3.new(0, 3, 0)
const BUFF_WL_KEYS: { read [string]: string } = {
	stingers = "stingers_wl",
	starsaw = "starsaw_wl",
}

local last_stinger = 0
local last_starsaw = 0
local last_oil = 0
local mondo_was_alive = false
local mondo_loot_until = 0

const function can_use_combat_buff(kind: "stingers" | "starsaw", boss_label: string): boolean
	if StateConfig[kind] ~= true then
		return false
	end
	const wl = StateConfig[BUFF_WL_KEYS[kind] or `{kind}_wl`]
	if type(wl) == "table" and next(wl) ~= nil then
		return wl[boss_label] == true
	end
	return true
end

const function ensure_baby_love(): boolean
	if StateConfig["baby_love"] ~= true then
		return true
	end
	if Remotes.GetBuffInfo("Baby Love") then
		return true
	end
	const deadline = os.clock() + 18
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if Remotes.GetBuffInfo("Baby Love") then
			return true
		end
		if StateConfig["baby_love_farm"] == true then
			const fname = State.FieldName
			const bucket = if fname and Items.Field then Items.Field[fname] else nil
			const buff_tokens = if bucket then bucket.BuffToken else nil
			if type(buff_tokens) == "table" then
				for _, data in buff_tokens do
					if data.Name == "Baby Love" and data.Pos then
						WalkTo(State.Humanoid, State.Root, data.Pos, 4)
						break
					end
				end
			end
		end
		task.wait(0.3)
	end
	return true
end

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
	if can_use_combat_buff("stingers", boss_label) and (now - last_stinger) >= 28 then
		if not Remotes.GetBuffInfo("Stinger") then
			last_stinger = now
			pcall(Remotes.Event.PlayerActivesCommand, { Name = "Stinger" })
		end
	end
	if can_use_combat_buff("starsaw", boss_label) and (now - last_starsaw) >= 28 then
		if not Remotes.GetBuffInfo("Star Saw") then
			last_starsaw = now
			pcall(Remotes.Event.PlayerActivesCommand, { Name = "Stinger" })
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
	const cx, cy, cz = center.X, center.Y, center.Z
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
		const target = Vector3.new(cx + math.cos(angle) * radius, cy, cz + math.sin(angle) * radius)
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
	ensure_baby_love()
	if not Move(TUNNEL_START, "Tunnel Bear") then
		return false
	end

	const deadline = os.clock() + 35
	local wp_idx = 1
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Remotes.IsMobReady("TunnelBear") then
			task.wait(1.2)
			return true
		end
		maybe_use_combat_buffs("Tunnel Bear")
		WalkTo(State.Humanoid, State.Root, TUNNEL_WAYPOINTS[wp_idx], 4)
		if wp_idx < #TUNNEL_WAYPOINTS then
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
	ensure_baby_love()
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
	ensure_baby_love()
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

	local mondo_alive = Items.Mondo ~= nil and Items.Mondo.Parent ~= nil
	if not mondo_alive then
		const monsters_folder = if workspace then workspace:FindFirstChild("Monsters") else nil
		if monsters_folder then
			for _, m in monsters_folder:GetChildren() do
				if string.find(m.Name, "Mondo Chick", 1, true) then
					mondo_alive = true
					break
				end
			end
		end
	end
	if mondo_alive then
		mondo_was_alive = true
	elseif mondo_was_alive then
		mondo_was_alive = false
		if StateConfig["mondo_loot"] == true then
			mondo_loot_until = os.clock() + 14
		end
	end

	if not mondo_alive and os.clock() < mondo_loot_until and StateConfig["mondo_loot"] == true then
		if State.FieldName ~= "Mountain Top Field" then
			Field.Set("Mountain Top Field", true, true)
		end
		if State.Console then
			State.Console.Status(true, "Collecting Mondo Chick Loot")
		end
		return true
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
	ensure_baby_love()
	if not Move(zone.Position + Vector3.new(0, 3, 0), "Mountain Top Field") then
		return false
	end

	maybe_use_combat_buffs("Mondo Chick")
	task.wait(1)
	return true
end

const function run_snowbear(): boolean
	if StateConfig["snowbear"] ~= true or not Remotes.IsBeesmas then
		return false
	end
	const zone = find_field_part("Spider Field")
	if not zone then
		return false
	end
	local active_bear: Instance? = nil
	if type(Items.Snowbear) == "table" then
		for m in Items.Snowbear do
			if m and m.Parent then
				active_bear = m
				break
			end
		end
	end
	if not active_bear then
		const toys = if workspace then workspace:FindFirstChild("Toys") else nil
		const toy = if toys then toys:FindFirstChild("Snowbear") else nil
		const platform = if toy then toy:FindFirstChild("Platform") else nil
		if toy and platform and platform:IsA("BasePart") then
			const ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, toy)
			if ok_t and color ~= "Red" and disabled ~= true and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true)) then
				if Move(platform.Position + Vector3.new(0, 3, 0), "Snowbear") then
					task.wait(0.25)
					pcall(Remotes.Button, "Toys", false, Player, toy)
					task.wait(0.8)
					return true
				end
			end
		end
		return false
	end

	if State.Console then
		State.Console.Status(true, "Fighting Snowbear")
	end
	if not Move(zone.Position + Vector3.new(0, 3, 0), "Spider Field (Snowbear)") then
		return false
	end
	maybe_use_combat_buffs("Snowbear")
	const root = active_bear:FindFirstChild("HumanoidRootPart") or active_bear:FindFirstChildWhichIsA("BasePart")
	const center = if root and root:IsA("BasePart") then root.Position else zone.Position
	WalkTo(State.Humanoid, State.Root, center + Vector3.new(16, 0, 0), 4)
	task.wait(0.35)
	return true
end

const PARTY_BUCKETS = {
	{ Name = "Party Cogmower", Key = "PartyCog" },
	{ Name = "Party Cogturret", Key = "PartyCogTurret" },
	{ Name = "Party Mechsquito", Key = "PartyMech" },
	{ Name = "Party Mega Mechsquito", Key = "PartyMegaMech" },
}

const function run_robo_party(): boolean
	if StateConfig["roboparty"] ~= true and StateConfig["roboparty_spawn"] ~= true then
		return false
	end
	if not Remotes.IsBeesmas then
		return false
	end

	if StateConfig["roboparty_spawn"] == true then
		const toys = if workspace then workspace:FindFirstChild("Toys") else nil
		const cake = if toys then toys:FindFirstChild("Robo Party Cake") else nil
		const platform = if cake then cake:FindFirstChild("Platform") else nil
		if cake and platform and platform:IsA("BasePart") then
			const ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, cake)
			if ok_t and color ~= "Red" and disabled ~= true and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true)) then
				if Move(platform.Position + Vector3.new(0, 3, 0), "Robo Party Cake") then
					task.wait(0.25)
					pcall(Remotes.Button, "Toys", false, Player, cake)
					task.wait(0.8)
					return true
				end
			end
		end
	end

	if StateConfig["roboparty"] ~= true then
		return false
	end
	const bl = StateConfig["roboparty_mobs_bl"]
	for _, spec in PARTY_BUCKETS do
		if type(bl) == "table" and bl[spec.Name] == true then
			continue
		end
		const bucket = (Items :: any)[spec.Key]
		if type(bucket) == "table" then
			for _, ent in bucket do
				const pos = if type(ent) == "table" and ent.Model and ent.Model.PrimaryPart
					then ent.Model.PrimaryPart.Position
					elseif type(ent) == "table" and ent.Position then ent.Position
					else nil
				if pos then
					if State.Console then
						State.Console.Status(true, `Robo Party: {spec.Name}`)
					end
					Move(pos + Vector3.new(0, 3, 0), spec.Name)
					maybe_use_combat_buffs("Robo Party")
					task.wait(0.4)
					return true
				end
			end
		end
	end
	return false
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
		if not Move(zone.Position + UP_3, bug.Field) then
			continue
		end

		circle_fight(bug.Spawner, zone.Position + UP_3, 12, 18, nil)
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
	if run_snowbear() then
		return true
	end
	if run_robo_party() then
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
		maybe_use_combat_buffs("Stump Snail")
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
	CanUseCombatBuff = can_use_combat_buff,
}
