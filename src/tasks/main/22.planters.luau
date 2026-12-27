const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Services = require("@s/services")
const HttpService = Services.HttpService
const Field = require("@s/movement/field")
const FindField = Field.Find
const Move = require("@s/movement").Move
const Quests = require("@s/features/quests")

const MAX_ACTIVE_PLANTERS = 3
const NECTAR_MAX_DUR = 86400
const REWARD_COOLDOWN_SEC = 36 * 86400
const REWARD_LOG_PATH = "atlas/_planter_rewards.json"
const DEGRADATION_WINDOW_SEC = 24 * 3600

-- Verified against BSS ReplicatedStorage/PlanterTypes.luau & EggTypes/init.luau
const PLANTER_DISPLAY_TO_KEY: { [string]: string } = {
	["Paper Planter"] = "Paper",
	["Ticket Planter"] = "Ticket",
	["Sticker Planter"] = "Sticker",
	["Festive Planter"] = "Festive",
	["Plastic Planter"] = "Plastic",
	["Candy Planter"] = "Candy",
	["Red Clay Planter"] = "Red Clay",
	["Blue Clay Planter"] = "Blue Clay",
	["Tacky Planter"] = "Tacky",
	["Pesticide Planter"] = "Pesticide",
	["Petal Planter"] = "Petal",
	["Heat-Treated Planter"] = "Heat-Treated",
	["Hydroponic Planter"] = "Hydroponic",
	["The Planter Of Plenty"] = "Plenty",
}

const KEY_TO_DISPLAY: { [string]: string } = {}
const KEY_TO_EGG_KEY: { [string]: string } = {}
for disp, key in PLANTER_DISPLAY_TO_KEY do
	KEY_TO_DISPLAY[key] = disp
	KEY_TO_EGG_KEY[key] = key .. "Planter"
end

const NECTAR_FIELDS: { [string]: { string } } = {
	comforting = { "Dandelion Field", "Bamboo Field", "Pine Tree Forest" },
	motivating = { "Mushroom Field", "Blue Flower Field", "Spider Field", "Stump Field", "Rose Field" },
	satisfying = { "Sunflower Field", "Pineapple Patch", "Pumpkin Patch" },
	refreshing = { "Blue Flower Field", "Strawberry Field", "Coconut Field" },
	invigorating = { "Clover Field", "Cactus Field", "Mountain Top Field", "Pepper Patch" },
}

const NECTAR_KEYS = { "comforting", "motivating", "satisfying", "refreshing", "invigorating" }

const NECTAR_BUFF_NAMES: { [string]: string } = {
	comforting = "Comforting Nectar",
	motivating = "Motivating Nectar",
	satisfying = "Satisfying Nectar",
	refreshing = "Refreshing Nectar",
	invigorating = "Invigorating Nectar",
}

type MonthlyRewardSpec = {
	read Id: string,
	read Wax: "Swirled" | "Caustic",
	read Planter: string,
	read Field: string,
}

const MONTHLY_REWARDS: { MonthlyRewardSpec } = {
	{ Id = "Swirled Wax (Red Clay - Rose)", Wax = "Swirled", Planter = "Red Clay Planter", Field = "Rose Field" },
	{ Id = "Swirled Wax (Blue Clay - Pine Tree)", Wax = "Swirled", Planter = "Blue Clay Planter", Field = "Pine Tree Forest" },
	{ Id = "Swirled Wax (Candy - Strawberry)", Wax = "Swirled", Planter = "Candy Planter", Field = "Strawberry Field" },
	{ Id = "Swirled Wax (Pesticide - Spider)", Wax = "Swirled", Planter = "Pesticide Planter", Field = "Spider Field" },
	{ Id = "Swirled Wax (Tacky - Sunflower)", Wax = "Swirled", Planter = "Tacky Planter", Field = "Sunflower Field" },
	{ Id = "Swirled Wax (Petal - Pumpkin)", Wax = "Swirled", Planter = "Petal Planter", Field = "Pumpkin Patch" },
	{ Id = "Swirled Wax (Heat-Treated - Pepper)", Wax = "Swirled", Planter = "Heat-Treated Planter", Field = "Pepper Patch" },
	{ Id = "Swirled Wax (Hydroponic - Pine Tree)", Wax = "Swirled", Planter = "Hydroponic Planter", Field = "Pine Tree Forest" },
	{ Id = "Swirled Wax (Plastic - Mountain Top)", Wax = "Swirled", Planter = "Plastic Planter", Field = "Mountain Top Field" },
	{ Id = "Caustic Wax (Red Clay - Pepper)", Wax = "Caustic", Planter = "Red Clay Planter", Field = "Pepper Patch" },
	{ Id = "Caustic Wax (Blue Clay - Blue Flower)", Wax = "Caustic", Planter = "Blue Clay Planter", Field = "Blue Flower Field" },
	{ Id = "Caustic Wax (Candy - Coconut)", Wax = "Caustic", Planter = "Candy Planter", Field = "Coconut Field" },
	{ Id = "Caustic Wax (Pesticide - Bamboo)", Wax = "Caustic", Planter = "Pesticide Planter", Field = "Bamboo Field" },
	{ Id = "Caustic Wax (Tacky - Dandelion)", Wax = "Caustic", Planter = "Tacky Planter", Field = "Dandelion Field" },
	{ Id = "Caustic Wax (Petal - Pineapple)", Wax = "Caustic", Planter = "Petal Planter", Field = "Pineapple Patch" },
	{ Id = "Caustic Wax (Heat-Treated - Rose)", Wax = "Caustic", Planter = "Heat-Treated Planter", Field = "Rose Field" },
	{ Id = "Caustic Wax (Hydroponic - Stump)", Wax = "Caustic", Planter = "Hydroponic Planter", Field = "Stump Field" },
	{ Id = "Caustic Wax (Plastic - Clover)", Wax = "Caustic", Planter = "Plastic Planter", Field = "Clover Field" },
}

const PLANTER_POLL_INTERVAL = 3

const planted_seen_at: { [number]: number } = {}
const field_harvest_times: { [string]: { number } } = {}
local reward_timestamps: { [string]: number } = {}
local reward_timestamps_version = 0
local cached_summary_str: string? = nil
local cached_summary_ver = -1
local cached_summary_at = 0
local cached_summary_valid_until = 0
local rewards_loaded = false
local active_cycle_idx = 1
local finishing_cycle = false
local last_idle_log = 0
local last_planter_poll = -math.huge
local last_poll_method = ""
local active_farm_field: string? = nil

const function load_reward_timestamps()
	if rewards_loaded then
		return
	end
	rewards_loaded = true
	if type(isfile) == "function" and type(readfile) == "function" and isfile(REWARD_LOG_PATH) then
		const ok, raw = pcall(readfile, REWARD_LOG_PATH)
		if ok and type(raw) == "string" then
			const dok, parsed = pcall(HttpService.JSONDecode, HttpService, raw)
			if dok and type(parsed) == "table" then
				reward_timestamps = parsed
				reward_timestamps_version += 1
			end
		end
	end
end

const function save_reward_timestamps()
	if type(writefile) ~= "function" then
		return
	end
	const ok, encoded = pcall(HttpService.JSONEncode, HttpService, reward_timestamps)
	if ok and type(encoded) == "string" then
		pcall(writefile, REWARD_LOG_PATH, encoded)
	end
end

const function is_field_degraded(cache: any, field_name: string): boolean
	if StateConfig["planters_nectar_ignore_field_degradation"] == true then
		return false
	end
	if type(cache) == "table" and type(cache.FieldDeg) == "table" then
		const deg = cache.FieldDeg[field_name]
		if type(deg) == "number" and deg >= 2 then
			return true
		end
	end
	const log = field_harvest_times[field_name]
	if type(log) ~= "table" then
		return false
	end
	const cutoff = workspace:GetServerTimeNow() - DEGRADATION_WINDOW_SEC
	local recent = 0
	for _, ts in log do
		if ts >= cutoff then
			recent += 1
		end
	end
	return recent >= 3
end

const function record_harvest_telemetry(planter: any)
	const field_name = if planter.Pos then FindField(planter.Pos) else nil
	const now = workspace:GetServerTimeNow()
	if field_name then
		const log = field_harvest_times[field_name] or {}
		const cutoff = now - DEGRADATION_WINDOW_SEC
		local write_idx = 1
		for i = 1, #log do
			if log[i] >= cutoff then
				log[write_idx] = log[i]
				write_idx += 1
			end
		end
		for i = write_idx, #log do
			log[i] = nil
		end
		log[write_idx] = now
		field_harvest_times[field_name] = log
	end

	const disp = KEY_TO_DISPLAY[tostring(planter.Type)]
	if disp and field_name and type(planter.GrowthPercent) == "number" and planter.GrowthPercent >= 0.99 then
		load_reward_timestamps()
		local updated = false
		for _, spec in MONTHLY_REWARDS do
			if spec.Planter == disp and spec.Field == field_name then
				reward_timestamps[spec.Id] = now
				updated = true
			end
		end
		if updated then
			reward_timestamps_version += 1
			save_reward_timestamps()
		end
	end
end

const function has_planter_in_inventory(cache: any, planter_key: string): boolean
	if type(cache) ~= "table" or type(cache.Eggs) ~= "table" then
		return false
	end
	const egg_key = KEY_TO_EGG_KEY[planter_key] or (planter_key .. "Planter")
	const count = cache.Eggs[egg_key]
	return type(count) == "number" and count > 0
end

const function reward_selected(spec: any): boolean
	const targets = StateConfig["planters_rewards_targets"]
	const do_swirled = StateConfig["planters_rewards_swirled"] == true
	const do_caustic = StateConfig["planters_rewards_caustic"] == true
	const swirled_p = StateConfig["planters_rewards_swirled_p"]
	const caustic_p = StateConfig["planters_rewards_caustic_p"]

	if type(targets) == "table" and next(targets) and targets[spec.Id] ~= true then
		return false
	end
	if spec.Wax == "Swirled" then
		if not do_swirled then
			return false
		end
		if type(swirled_p) == "table" and next(swirled_p) and swirled_p[spec.Planter] ~= true then
			return false
		end
	else
		if not do_caustic then
			return false
		end
		if type(caustic_p) == "table" and next(caustic_p) and caustic_p[spec.Planter] ~= true then
			return false
		end
	end

	return true
end

const function pick_monthly_reward_plan(cache: any, deployed: { [string]: boolean }, occupied_fields: { [string]: boolean }): (string?, string?)
	if StateConfig["planters_rewards_enabled"] ~= true then
		return nil, nil
	end
	load_reward_timestamps()
	const now = workspace:GetServerTimeNow()
	for _, spec in MONTHLY_REWARDS do
		if not reward_selected(spec) then continue end
		const last = reward_timestamps[spec.Id]
		if type(last) == "number" and (now - last) < REWARD_COOLDOWN_SEC then
			continue
		end

		const pkey = PLANTER_DISPLAY_TO_KEY[spec.Planter]
		if
			pkey
			and not deployed[pkey]
			and not occupied_fields[spec.Field]
			and Field.FieldNames[spec.Field]
			and has_planter_in_inventory(cache, pkey)
		then
			return spec.Planter, spec.Field
		end
	end
	return nil, nil
end

const function pick_quest_planter_plan(cache: any, deployed: { [string]: boolean }, occupied_fields: { [string]: boolean }): (string?, string?)
	if StateConfig["quest_enabled"] ~= true or StateConfig["quest_planters"] ~= true then
		return nil, nil
	end
	const qlist = Quests.State.Planters
	if type(qlist) ~= "table" or #qlist == 0 then
		return nil, nil
	end

	const allowed = StateConfig["quest_allowed_planters"]
	const function pick_allowed_planter(specific: string?): string?
		if type(specific) == "string" and PLANTER_DISPLAY_TO_KEY[specific] then
			const pk = PLANTER_DISPLAY_TO_KEY[specific]
			if not deployed[pk] and has_planter_in_inventory(cache, pk) then
				return specific
			end
			return nil
		end
		for disp, pk in PLANTER_DISPLAY_TO_KEY do
			if deployed[pk] or not has_planter_in_inventory(cache, pk) then
				continue
			end
			if type(allowed) == "table" and next(allowed) and allowed[disp] ~= true then
				continue
			end
			return disp
		end
		return nil
	end

	for _, q in qlist do
		if type(q.Field) == "string" and not occupied_fields[q.Field] and Field.FieldNames[q.Field] then
			const disp = pick_allowed_planter(q.Planter)
			if disp then
				return disp, q.Field
			end
		elseif type(q.NectarType) == "string" then
			const nkey = string.lower(q.NectarType)
			const fields = NECTAR_FIELDS[nkey]
			const disp = pick_allowed_planter(q.Planter)
			if fields and disp then
				for _, fname in fields do
					if not occupied_fields[fname] and Field.FieldNames[fname] then
						return disp, fname
					end
				end
			end
		elseif type(q.Planter) == "string" then
			const disp = pick_allowed_planter(q.Planter)
			if disp then
				for _, fname in Field.AllFields do
					if not occupied_fields[fname] and Field.FieldNames[fname] then
						return disp, fname
					end
				end
			end
		end
	end
	return nil, nil
end

const function get_active_planters(): { any }?
	const out = {}
	if type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
		return nil
	end
	const ok, list = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
	if not ok or type(list) ~= "table" then
		return nil
	end
	const now = workspace:GetServerTimeNow()
	for _, p in list do
		if type(p) == "table" and p.Type and p.Active ~= false and not p.Collected then
			if type(p.ActorID) == "number" and not planted_seen_at[p.ActorID] then
				planted_seen_at[p.ActorID] = now
			end
			table.insert(out, p)
		end
	end
	return out
end

const function is_smoking(planter: any): boolean
	if type(planter) ~= "table" or not planter.PotModel then
		return false
	end
	const ok, found = pcall(function()
		for _, desc in planter.PotModel:GetDescendants() do
			if desc:IsA("ParticleEmitter") and desc.Enabled then
				const n = desc.Name:lower()
				if n:find("smoke", 1, true) or n:find("puff", 1, true) then
					return true
				end
			end
		end
		return false
	end)
	return ok and found == true
end

const function find_field_part(field_name: string): BasePart?
	const zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
	const zone = if zones then zones:FindFirstChild(field_name) else nil
	if zone and zone:IsA("BasePart") then
		return zone
	end
	return nil
end

-- List order changes when a planter is collected. Only use a slot matching
-- both the configured planter type and one of its selected fields.
const function manual_slot(planter: any): number?
	const field = if planter.Pos then FindField(planter.Pos) else nil
	if not field then return nil end
	for i = 1, 3 do
		const prefix = `planters_manual_planter{i}_`
		const display = StateConfig[prefix .. "planter"]
		if type(display) == "string" and PLANTER_DISPLAY_TO_KEY[display] == planter.Type then
			for j = 1, 4 do
				if StateConfig[prefix .. "field" .. tostring(j)] == field then
					return i
				end
			end
		end
	end
	return nil
end

const function cycle_matches(planter: any, index: number): boolean
	const field = if planter.Pos then FindField(planter.Pos) else nil
	if not field then return false end
	const prefix = `planters_cycles_cycle{index}_`
	for i = 1, 3 do
		const display = StateConfig[prefix .. "planter" .. tostring(i)]
		if type(display) == "string" and PLANTER_DISPLAY_TO_KEY[display] == planter.Type
			and StateConfig[prefix .. "field" .. tostring(i)] == field then
			return true
		end
	end
	return false
end

const function select_cycle(start: number): boolean
	for offset = 0, 4 do
		const index = (start - 1 + offset) % 5 + 1
		const prefix = `planters_cycles_cycle{index}_`
		for i = 1, 3 do
			const display = StateConfig[prefix .. "planter" .. tostring(i)]
			if type(display) == "string" and PLANTER_DISPLAY_TO_KEY[display] then
				active_cycle_idx = index
				return true
			end
		end
	end
	return false
end

-- A quest can finish before its planter matures. Remember the exact type and field
-- we planted, and recognize still-selected objectives after a restart.
const special_fields: { [string]: string } = {}
const function matches_objective(planter: any): boolean
	const field = if planter.Pos then FindField(planter.Pos) else nil
	const display = KEY_TO_DISPLAY[planter.Type]
	if not field or not display then return false end
	if special_fields[planter.Type] == field then return true end
	if StateConfig["planters_rewards_enabled"] then
		for _, spec in MONTHLY_REWARDS do
			if spec.Field == field and spec.Planter == display and reward_selected(spec) then return true end
		end
	end
	if StateConfig["quest_enabled"] and StateConfig["quest_planters"] then
		const allowed = StateConfig["quest_allowed_planters"]
		for _, q in Quests.State.Planters or {} do
			if q.Planter and q.Planter ~= display then continue end
			if not q.Planter and type(allowed) == "table" and next(allowed) and not allowed[display] then continue end
			if q.Field == field then return true end
			const fields = if type(q.NectarType) == "string" then NECTAR_FIELDS[q.NectarType:lower()] else nil
			if fields and table.find(fields, field) then return true end
		end
	end
	return false
end

const function should_harvest(planter: any, method: string): boolean
	const growth = if type(planter.GrowthPercent) == "number" then planter.GrowthPercent * 100 else 0
	const now = workspace:GetServerTimeNow()
	const seen = if type(planter.ActorID) == "number" then planted_seen_at[planter.ActorID] or now else now
	const elapsed_hours = (now - seen) / 3600

	local ignore_smoking = false
	local use_pct = true
	local target_pct = 100
	local use_time = false
	local target_hours = 4

	if method == "Manual" then
		const slot_idx = manual_slot(planter)
		if not slot_idx then return growth >= 100 and matches_objective(planter) end
		const prefix = `planters_manual_planter{slot_idx}_`
		if StateConfig[prefix .. "harvest"] ~= true then
			return false
		end
		ignore_smoking = StateConfig[prefix .. "ignore_smoking"] == true
		use_pct = StateConfig[prefix .. "harvest_at_percentage"] == true
		target_pct = if type(StateConfig[prefix .. "harvest_at"]) == "number" then StateConfig[prefix .. "harvest_at"] else 100
		use_time = StateConfig[prefix .. "harvest_after_time"] == true
		target_hours = if type(StateConfig[prefix .. "time_to_harvest"]) == "number" then StateConfig[prefix .. "time_to_harvest"] else 4
	elseif method == "Nectar" then
		ignore_smoking = StateConfig["planters_nectar_ignore_smoking"] == true
		use_pct = StateConfig["planters_nectar_harvest_atpercentage"] == true
		target_pct = if type(StateConfig["planters_nectar_harvest_at"]) == "number" then StateConfig["planters_nectar_harvest_at"] else 100
		use_time = StateConfig["planters_nectar_harvest_after_time"] == true
		target_hours = if type(StateConfig["planters_nectar_time_to_harvest"]) == "number" then StateConfig["planters_nectar_time_to_harvest"] else 2
	elseif method == "Cycles" then
		if not cycle_matches(planter, active_cycle_idx) then return growth >= 100 and matches_objective(planter) end
		const prefix = `planters_cycles_cycle{active_cycle_idx}_`
		ignore_smoking = StateConfig[prefix .. "ignore_smoking"] == true
		use_pct = StateConfig[prefix .. "harvest_at_percentage"] == true
		target_pct = if type(StateConfig[prefix .. "harvest_at"]) == "number" then StateConfig[prefix .. "harvest_at"] else 100
		use_time = StateConfig[prefix .. "harvest_after_time"] == true
		target_hours = if type(StateConfig[prefix .. "time_to_harvest"]) == "number" then StateConfig[prefix .. "time_to_harvest"] else 2
	else
		return false
	end

	-- Check growth/time thresholds before scanning PotModel:GetDescendants() for smoke
	const ready = (use_pct and growth >= target_pct) or (use_time and elapsed_hours >= target_hours)
	if not ready then
		return false
	end
	if ignore_smoking and is_smoking(planter) then
		return false
	end
	return true
end

const function harvest_planter(planter: any): boolean
	if not planter.Pos or type(planter.ActorID) ~= "number" then
		return false
	end
	if State.Console then
		State.Console.Status(true, `Harvesting {tostring(planter.Type)} Planter`)
	end
	if not Move(planter.Pos, `Planter {tostring(planter.Type)}`) then
		return false
	end
	if Context.Cancelled or not State.Active then
		return false
	end

	task.wait(0.25)
	const ok = pcall(Remotes.Event.PlanterModelCollect, planter.ActorID)
	if ok then
		record_harvest_telemetry(planter)
		planted_seen_at[planter.ActorID] = nil
		special_fields[planter.Type] = nil
		task.wait(0.8)
	end
	return ok
end

const function plant_in_field(display_name: string, field_name: string): boolean
	const zone = find_field_part(field_name)
	if not zone then
		return false
	end
	if State.Console then
		State.Console.Status(true, `Planting {display_name} in {field_name}`)
	end
	if not Move(zone.Position + Vector3.new(0, 3, 0), field_name) then
		return false
	end
	if Context.Cancelled or not State.Active then
		return false
	end

	task.wait(0.25)
	const ok = pcall(Remotes.Event.PlayerActivesCommand, { Name = display_name })
	task.wait(0.6)
	return ok
end

const function get_nectar_remaining_hours(key: string, now: number): number
	const buff_name = NECTAR_BUFF_NAMES[key]
	if not buff_name then
		return 0
	end
	const ok, tile = pcall(Remotes.GetBuffTile, buff_name)
	if not ok or type(tile) ~= "table" then
		return 0
	end
	if type(tile.TimerStart) == "number" and type(tile.TimerDur) == "number" then
		const rem = math.clamp((tile.TimerStart + tile.TimerDur) - now, 0, NECTAR_MAX_DUR)
		return rem / 3600
	end
	return 0
end

const function compare_nectar_candidates(a: any, b: any): boolean
	if a.Prio == b.Prio then
		return a.Remaining < b.Remaining
	end
	return a.Prio < b.Prio
end

const function build_occupied(active: { any }): ({ [string]: boolean }, { [string]: boolean })
	const deployed_types: { [string]: boolean } = {}
	const occupied_fields: { [string]: boolean } = {}
	for _, p in active do
		deployed_types[tostring(p.Type)] = true
		if p.Pos then
			const fname = FindField(p.Pos)
			if fname then
				occupied_fields[fname] = true
			end
		end
	end
	return deployed_types, occupied_fields
end

const function pick_manual_plan(cache: any, deployed: { [string]: boolean }, occupied_fields: { [string]: boolean }): (string?, string?)
	for i = 1, 3 do
		const prefix = `planters_manual_planter{i}_`
		if StateConfig[prefix .. "plant"] ~= true then
			continue
		end
		const disp = StateConfig[prefix .. "planter"]
		if type(disp) ~= "string" then
			continue
		end
		const pkey = PLANTER_DISPLAY_TO_KEY[disp]
		if not pkey or deployed[pkey] or not has_planter_in_inventory(cache, pkey) then
			continue
		end
		for f = 1, 4 do
			const fname = StateConfig[prefix .. "field" .. tostring(f)]
			if type(fname) == "string" and fname ~= "None" and Field.FieldNames[fname] and not occupied_fields[fname] then
				return disp, fname
			end
		end
	end
	return nil, nil
end

const function pick_nectar_plan(cache: any, deployed: { [string]: boolean }, occupied_fields: { [string]: boolean }): (string?, string?)
	const allowed_planters = StateConfig["planters_nectar_allowed_planters"]
	local chosen_disp: string? = nil
	for disp, pkey in PLANTER_DISPLAY_TO_KEY do
		if deployed[pkey] or not has_planter_in_inventory(cache, pkey) then
			continue
		end
		if type(allowed_planters) == "table" and next(allowed_planters) and allowed_planters[disp] ~= true then
			continue
		end
		chosen_disp = disp
		break
	end
	if not chosen_disp then
		return nil, nil
	end

	const now = workspace:GetServerTimeNow()

	const candidates = {}
	for _, key in NECTAR_KEYS do
		if StateConfig[`planters_nectar_{key}`] ~= true then
			continue
		end
		const min_hrs = if type(StateConfig[`planters_nectar_{key}_min`]) == "number" then StateConfig[`planters_nectar_{key}_min`] else 16
		const rem_hrs = get_nectar_remaining_hours(key, now)
		if rem_hrs < min_hrs then
			const prio = if type(StateConfig[`planters_nectar_{key}_p`]) == "number" then StateConfig[`planters_nectar_{key}_p`] else 5
			table.insert(candidates, { Key = key, Prio = prio, Remaining = rem_hrs })
		end
	end
	if #candidates == 0 then
		return nil, nil
	end
	if #candidates > 1 then
		table.sort(candidates, compare_nectar_candidates)
	end

	const fields_bl = StateConfig["planters_nectar_fields_bl"]
	const has_bl = type(fields_bl) == "table"
	for _, c in candidates do
		const field_list = NECTAR_FIELDS[c.Key]
		if field_list then
			-- Prefer non-degraded fields first
			for _, fname in field_list do
				if
					not occupied_fields[fname]
					and not (has_bl and fields_bl[fname] == true)
					and not is_field_degraded(cache, fname)
				then
					return chosen_disp, fname
				end
			end
			-- Fallback if every valid field is degraded
			for _, fname in field_list do
				if not occupied_fields[fname] and not (has_bl and fields_bl[fname] == true) then
					return chosen_disp, fname
				end
			end
		end
	end
	return nil, nil
end

const function pick_cycle_plan(cache: any, deployed: { [string]: boolean }, occupied_fields: { [string]: boolean }): (string?, string?)
	const prefix = `planters_cycles_cycle{active_cycle_idx}_`
	for i = 1, 3 do
		const disp = StateConfig[prefix .. "planter" .. tostring(i)]
		const fname = StateConfig[prefix .. "field" .. tostring(i)]
		if type(disp) == "string" and disp ~= "None" and type(fname) == "string" and fname ~= "None" and Field.FieldNames[fname] then
			const pkey = PLANTER_DISPLAY_TO_KEY[disp]
			if pkey and not deployed[pkey] and not occupied_fields[fname] and has_planter_in_inventory(cache, pkey) then
				return disp, fname
			end
		end
	end
	return nil, nil
end

Manager.Add("planters", function(_context)
	if StateConfig["planters_enabled"] ~= true then
		Manager.EnabledTasks.planters = nil
		active_farm_field = nil
		last_planter_poll = -math.huge
		return true
	end

	const method = if type(StateConfig["planters_method"]) == "string" then StateConfig["planters_method"] else "Manual"
	const want_farm_field = (method == "Manual" and StateConfig["planters_manual_farm_field"] == true)
		or (method == "Nectar" and StateConfig["planters_nectar_farm_field"] == true)

	const now_clk = os.clock()
	if last_poll_method == method and (now_clk - last_planter_poll) < PLANTER_POLL_INTERVAL then
		if want_farm_field and active_farm_field and not (Context :: any).FarmClaimed then
			if active_farm_field ~= State.FieldName then
				Field.Set(active_farm_field, true, true)
			end
			return "farm"
		end
		return true
	end
	last_planter_poll = now_clk
	last_poll_method = method

	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		return true
	end

	const active = get_active_planters()
	if not active then return true end
	if method ~= "Cycles" then
		finishing_cycle = false
	elseif not finishing_cycle then
		select_cycle(active_cycle_idx)
	end

	-- 1. Harvest any planter meeting threshold
	local harvested_any = false
	for _, planter in active do
		if Context.Cancelled or not State.Active or StateConfig["planters_enabled"] ~= true then
			last_planter_poll = -math.huge
			return false
		end
		if should_harvest(planter, method) then
			if harvest_planter(planter) then
				harvested_any = true
				if method == "Cycles" and cycle_matches(planter, active_cycle_idx) then finishing_cycle = true end
				last_planter_poll = -math.huge
			end
		end
	end

	-- 2. Plant if below 3 active planters
	const refreshed = if harvested_any then get_active_planters() else active
	if not refreshed or Context.Cancelled or not State.Active or StateConfig["planters_enabled"] ~= true
		or (if type(StateConfig["planters_method"]) == "string" then StateConfig["planters_method"] else "Manual") ~= method then
		return true
	end
	-- Do not refill a harvested slot or switch thresholds while a sibling is still growing.
	if finishing_cycle then
		for _, planter in refreshed do
			if cycle_matches(planter, active_cycle_idx) then return true end
		end
		finishing_cycle = false
		if not select_cycle(active_cycle_idx + 1) then return true end
	end
	if #refreshed < MAX_ACTIVE_PLANTERS then
		const deployed, occupied_fields = build_occupied(refreshed)
		local disp: string?, fname: string?
		disp, fname = pick_quest_planter_plan(cache, deployed, occupied_fields)
		if not disp or not fname then
			disp, fname = pick_monthly_reward_plan(cache, deployed, occupied_fields)
		end
		const special = disp ~= nil and fname ~= nil
		if not special then
			if method == "Manual" then
				disp, fname = pick_manual_plan(cache, deployed, occupied_fields)
			elseif method == "Nectar" then
				disp, fname = pick_nectar_plan(cache, deployed, occupied_fields)
			elseif method == "Cycles" then
				disp, fname = pick_cycle_plan(cache, deployed, occupied_fields)
			end
		end

		if disp and fname then
			if plant_in_field(disp, fname) then
				const key = PLANTER_DISPLAY_TO_KEY[disp]
				if key then special_fields[key] = if special then fname else nil end
				last_planter_poll = -math.huge
			end
		else
			if State.Console and (now_clk - last_idle_log) >= 120 then
				last_idle_log = now_clk
				State.Console.Log(
					`Planters idle ({#refreshed}/{MAX_ACTIVE_PLANTERS} active, method={method}): no owned/allowed planter + available field matched`
				)
			end
		end
	end

	-- Optional: actively farm inside a growing planter's field to speed up growth
	if want_farm_field and not (Context :: any).FarmClaimed then
		for _, planter in refreshed do
			if planter.Pos and (type(planter.GrowthPercent) ~= "number" or planter.GrowthPercent < 1) then
				const fname = FindField(planter.Pos)
				if fname and Field.FieldNames[fname] then
					active_farm_field = fname
					if fname ~= State.FieldName then
						Field.Set(fname, true, true)
					end
					if State.Console then
						State.Console.Status(true, `Growing {tostring(planter.Type)} Planter ({fname})`)
					end
					return "farm"
				end
			end
		end
	end
	active_farm_field = nil

	return true
end)

if StateConfig["planters_enabled"] == true then
	Manager.EnabledTasks.planters = true
end

const function GetMonthlyRewardSummary(): string
	load_reward_timestamps()
	const now = workspace:GetServerTimeNow()
	if
		cached_summary_str ~= nil
		and cached_summary_ver == reward_timestamps_version
		and now >= cached_summary_at
		and now < cached_summary_valid_until
	then
		return cached_summary_str
	end

	local ready_swirled, ready_caustic = 0, 0
	local soonest_sec: number? = nil
	for _, spec in MONTHLY_REWARDS do
		const last = reward_timestamps[spec.Id]
		if type(last) ~= "number" or (now - last) >= REWARD_COOLDOWN_SEC then
			if spec.Wax == "Swirled" then
				ready_swirled += 1
			else
				ready_caustic += 1
			end
		else
			const rem = REWARD_COOLDOWN_SEC - (now - last)
			if not soonest_sec or rem < soonest_sec then
				soonest_sec = rem
			end
		end
	end
	const next_txt = if soonest_sec
		then ` | Next cooldown: {math.floor(soonest_sec / 86400)}d {math.floor((soonest_sec % 86400) / 3600)}h`
		else ""
	const summary = `Wax Ready — Swirled: {ready_swirled}/9, Caustic: {ready_caustic}/9{next_txt}`

	cached_summary_str = summary
	cached_summary_ver = reward_timestamps_version
	cached_summary_at = now
	if soonest_sec then
		const ttl = if soonest_sec < 3600 then soonest_sec else (soonest_sec % 3600) + 1
		cached_summary_valid_until = now + math.max(1, ttl)
	else
		cached_summary_valid_until = math.huge
	end
	return summary
end

return {
	PlanterDisplayToKey = PLANTER_DISPLAY_TO_KEY,
	ShouldHarvest = should_harvest,
	PickManualPlan = pick_manual_plan,
	PickNectarPlan = pick_nectar_plan,
	PickMonthlyRewardPlan = pick_monthly_reward_plan,
	PickQuestPlanterPlan = pick_quest_planter_plan,
	GetMonthlyRewardSummary = GetMonthlyRewardSummary,
}
