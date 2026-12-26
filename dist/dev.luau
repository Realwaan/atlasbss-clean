-- Copyright (C) 2026 Chris12089
-- SPDX-License-Identifier: AGPL-3.0-only
-- Licensed strictly under GNU AGPL version 3 (no later version).
-- Provided without warranty; see LICENSE.
-- Bundled from auditable src/ via scripts/bundle.py (hardened atlasbss-clean, type & const stripped)

local __ATLAS_NIL = newproxy and newproxy(false) or {}
local __ATLAS_CACHE = {}
local __ATLAS_MODS = {}

local function __ATLAS_NOOP()
	return nil
end

local function __ATLAS_REQUIRE(id)
	local cached = __ATLAS_CACHE[id]
	if cached ~= nil then
		return if cached == __ATLAS_NIL then nil else cached
	end
	local loader = __ATLAS_MODS[id]
	if not loader then
		error(`Atlas bundle missing module: {id}`, 2)
	end
	local result = loader()
	__ATLAS_CACHE[id] = if result == nil then __ATLAS_NIL else result
	return result
end

__ATLAS_MODS["@s/types"] = function()
	return true
end

_G.dev = true

__ATLAS_MODS["@s/build_title"] = function()
return "Atlas Clean v1.14.1"
end

__ATLAS_MODS["@s/checks/executor_support"] = function()
local StarterGui = __ATLAS_REQUIRE("@s/services").StarterGui

local function safe_notify(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Atlas Clean — Executor Check",
			Text = text,
			Duration = 10,
		})
	end)
end

local function has_identity_api()
	local get_id = getthreadidentity or getidentity or (type(syn) == "table" and syn.get_thread_identity)
	local set_id = setthreadidentity or setidentity or (type(syn) == "table" and syn.set_thread_identity)
	return type(get_id) == "function" and type(set_id) == "function"
end

return function()
	local missing = {}

	if type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
		table.insert(missing, "debug.getupvalue")
	end
	if type(debug) ~= "table" or type(debug.getupvalues) ~= "function" or type(debug.setupvalue) ~= "function" then
		table.insert(missing, "debug.getupvalues/setupvalue")
	end
	if type(getconnections) ~= "function" then
		table.insert(missing, "getconnections")
	end
	if type(hookfunction) ~= "function" then
		table.insert(missing, "hookfunction")
	end
	if type(getrenv) ~= "function" then
		table.insert(missing, "getrenv")
	end
	if not has_identity_api() then
		table.insert(missing, "getthreadidentity/setthreadidentity")
	end

	if #missing == 0 then
		local rem_ok, Remotes = pcall(function()
			return __ATLAS_REQUIRE("@s/remotes")
		end)
		if not rem_ok or type(Remotes) ~= "table" then
			table.insert(missing, `Remotes init ({tostring(Remotes)})`)
		else
			local cache_ok, cache_val = pcall(Remotes.Cache)
			if not cache_ok or type(cache_val) ~= "table" then
				table.insert(missing, "Remotes.Cache")
			else
				local upv_ok, upv = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
				if not upv_ok or type(upv) ~= "table" then
					table.insert(missing, "LocalPlanters upvalue")
				end
			end
		end

		local menu_ok, Menus = pcall(function()
			return __ATLAS_REQUIRE("@s/tasks/main/2.menus")
		end)
		if not menu_ok or type(Menus) ~= "table" or not Menus.Dialog then
			table.insert(missing, "Dialog UI")
		else
			local conn_ok, conns = pcall(getconnections, Menus.Dialog.ButtonOverlay.MouseButton1Click)
			if not conn_ok or type(conns) ~= "table" or not conns[1] or type(conns[1].Function) ~= "function" then
				table.insert(missing, "Dialog MouseButton1Click connection")
			end
		end
	end

	if #missing > 0 then
		local msg = `Executor missing required APIs: {table.concat(missing, ", ")}`
		warn(`[Atlas Clean] {msg}`)
		safe_notify(msg)
		return false
	end

	return true
end
end

__ATLAS_MODS["@s/checks/hive"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Services = __ATLAS_REQUIRE("@s/services")

local RunService = Services.RunService
local Player = Services.LocalPlayer

local WaitWhile = Services.WaitWhile
local Button = __ATLAS_REQUIRE("@s/remotes").Button
local Move = __ATLAS_REQUIRE("@s/movement").Move



local function claimhive(i)
	local hive = workspace.Honeycombs:FindFirstChild(`Hive{i}`)

	if hive and not hive.Owner.Value then
		for _ = 1, 4 do
			if Player:FindFirstChild("Honeycomb") then
				return true
			end
			if hive.Owner.Value then
				break
			end

			if State.Humanoid.Health == 0 then
				Player.CharacterAdded:Wait()
				task.wait(1)
			end

			table.clear(State.Context)
			local platform = hive.Platform.Value

			if platform and Move(hive.patharrow.Base.Position, `Hive{i}`) then
				local text, color = Button("Hives", true, Player, platform)

				if text == "Claim Hive" and color ~= "Red" then
					Button("Hives", nil, Player, platform)

					WaitWhile(function()
						return not Player:FindFirstChild("Honeycomb")
					end, 4)

					if Player:FindFirstChild("Honeycomb") then
						return true
					end
				end
			end
		end
	end
	return false
end

return function()
	if _G.disable_hive then
		return
	end

	local hive_num = _G.hive
	local start, finish, step = 6, 1, -1

	if hive_num then
		start, finish, step = 1, 6, 1
	end

	while not Player:FindFirstChild("Honeycomb") and RunService.Heartbeat:Wait() do
		if hive_num and claimhive(hive_num) then
			break
		end

		for i = start, finish, step do
			if Player:FindFirstChild("Honeycomb") or claimhive(i) then
				break
			end
		end

		if Player:FindFirstChild("Honeycomb") then
			break
		end
	end

	WaitWhile(function()
		return Player.SpawnPos.Value.Position.Y < 0
	end, 4)
end
end

__ATLAS_MODS["@s/core/config"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local HttpService = __ATLAS_REQUIRE("@s/services").HttpService










local StateConfig = {}
local Defaults = {}
local Sliders = {}
local Actions = {}
local Events = {}

--- Keys excluded from config export/import and stored separately in `atlas/_secrets.json`
--- so sharing exported JSON or config files never exposes credentials or discard lists.
local EXCLUDED_FROM_EXPORT = {
	webhook_url = true,
	webhook_graph_url = true,
	webhook_disconnect_id = true,
	dashboard_key = true,
	discard_stickers = true,
	discard_beequips = true,
}

local SECRETS_PATH = "atlas/_secrets.json"
local secrets_load_failed = false

local function values_equal(a, b)
	if a == b then
		return true
	end

	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end

	for key, value in a do
		if b[key] ~= value then
			return false
		end
	end

	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function GetSliderValue(value, min, max, step)
	local clamped = math.clamp(value, min, max)
	local rounded = if step then math.floor(clamped / step + 0.5) * step else math.floor(clamped)
	return math.clamp(rounded, min, max)
end

local function GenerateDefaults(schema)
	for _, tab in schema do
		local folders = {}

		for _, child in tab.Children do
			if child.Kind == "navbar" then
				for _, folder in child.Children do
					table.insert(folders, folder)
				end
			else
				table.insert(folders, child)
			end
		end

		for _, folder in folders do
			if not folder.Children then
				continue
			end

			for _, item in folder.Children do
				local id
				local default

				if item.Kind == "slider" then
					id = item.ID
					Sliders[id] = item

					local val = item.Default or item.Min
					local step = if item.Options then item.Options.Step else nil
					default = GetSliderValue(val, item.Min, item.Max, step)
				elseif item.Kind == "dropdown" then
					id = item.ID
					default = item.Default

					if default == nil and item.Options and (item.Options.Multiple or item.Options.Blacklist) then
						default = {}
					end
				elseif item.Kind == "switch" or item.Kind == "textbox" or item.Kind == "colorpicker" then
					id = item.ID
					default = item.Default
				else
					continue
				end

				if default ~= nil then
					assert(Defaults[id] == nil, `Duplicate ID: {id}`)
					StateConfig[id] = default
					Defaults[id] = default
				end
			end
		end
	end
end

local function Export(include_excluded)
	local config = {}

	for id, default in Defaults do
		if not include_excluded and EXCLUDED_FROM_EXPORT[id] then
			continue
		end

		local current = StateConfig[id]

		if not values_equal(current, default) then
			config[id] = current
		end
	end

	-- Empty Luau tables may encode as arrays. Config imports expect objects.
	return if next(config) == nil then "{}" else HttpService:JSONEncode(config)
end

local function SaveSecrets()
	if secrets_load_failed then
		return false, "Private settings could not be loaded. Repair the file and reload before saving."
	end
	local secrets = {}
	for id in EXCLUDED_FROM_EXPORT do
		local default = Defaults[id]
		local current = StateConfig[id]
		if default ~= nil and not values_equal(current, default) then
			secrets[id] = current
		end
	end

	local ok, err = pcall(function()
		-- stylua: ignore
		if not isfolder("atlas") then makefolder("atlas") end
		writefile(SECRETS_PATH, HttpService:JSONEncode(secrets))
	end)

	return ok, if ok then nil else tostring(err)
end

local function LoadSecrets()
	local ok, decoded = pcall(function()
		if not isfile(SECRETS_PATH) then return {} end
		local raw = readfile(SECRETS_PATH)
		if not raw:match("^%s*{") and not raw:match("^%s*%[%s*%]%s*$") then return nil end
		return HttpService:JSONDecode(raw)
	end)
	secrets_load_failed = not ok or type(decoded) ~= "table"
	if not secrets_load_failed then
		for id in EXCLUDED_FROM_EXPORT do
			if Defaults[id] ~= nil and decoded[id] ~= nil and type(Defaults[id]) ~= type(decoded[id]) then
				secrets_load_failed = true
				break
			end
		end
	end
	-- Clear stale credentials even if loading failed. Never log raw JSON or decoder errors.
	for id in EXCLUDED_FROM_EXPORT do
		local default = Defaults[id]
		if default ~= nil then
			local value = if not secrets_load_failed and decoded[id] ~= nil then decoded[id] else default
			StateConfig[id] = value
			local events_map = Events[id]
			if events_map and events_map.Update then
				events_map.Update(value)
			end
		end
	end
	if secrets_load_failed then return false, "Failed to load private settings. The original file was preserved." end
	return true, nil
end

local function ValidateName(name)
	if type(name) ~= "string" or not name:find("%S") then
		return false, "Config name cannot be empty"
	elseif #name > 64 then
		return false, "Config name cannot exceed 64 characters"
	elseif name:sub(1, 1) == "_" then
		return false, "Config name cannot start with an underscore"
	elseif name:match("[/\\]") or name:match("%.%.") then
		return false, "Config name cannot contain slashes or '..'"
	elseif name:match('[<>:"|?*]') or name:match("[. ]$") then
		return false, "Invalid config filename"
	elseif name:match("[%c]") then
		return false, "Config name cannot contain control characters"
	elseif name:lower():match("%.json$") then
		return false, "Config name cannot end with .json"
	end

	return true, nil
end

local function WriteConfig(name, contents)
	local valid, reason = ValidateName(name)
	if not valid then
		return false, reason
	end

	local ok, err = pcall(function()
		-- stylua: ignore
		if not isfolder("atlas") then makefolder("atlas") end
		writefile(`atlas/{name}.json`, contents or Export(false))
	end)

	return ok, if ok then nil else tostring(err)
end

local pending_save
local changed = false

local function SaveConfig(now, force)
	if pending_save then
		task.cancel(pending_save)
		pending_save = nil
	end

	if now then
		-- stylua: ignore start
		changed = changed or force == true
		if not changed then return true, nil end

		local ok, err = WriteConfig(State.ActiveConfig)
		if not ok then return false, err end
		-- Keep ordinary profiles usable while a damaged private file is protected.
		if not secrets_load_failed then
			local ok_s, err_s = SaveSecrets()
			if not ok_s then return false, err_s end
		end
		changed = false
	else
		changed = true
		pending_save = task.delay(1, function()
			pending_save = nil
			local ok, err = SaveConfig(true)

			if not ok and err then
				local notify = State.Notify
				if notify then
					notify("Failed to save config", err, { Type = "error" })
				else
					warn(`Failed to save config: {err}`)
				end
			end
		end)
	end

	return true, nil
end

local function RunAction(id, value, old)
	-- stylua: ignore start
	local action = Actions[id]
	if not action then
		if value == nil and old == nil and State.Notify then
			State.Notify("Action unavailable", `No action is registered for {id} in this build.`, { Type = "warning" })
		end
		return
	end
	-- stylua: ignore end

	local ok, err = pcall(action, value, old)

	if not ok then
		local notify = State.Notify
		if notify then
			notify(`Action Failed: {id}`, tostring(err), { Type = "error" })
		else
			warn(`Config action failed for {id}: {err}`)
		end
	end
end

--- `silent = true` skips calling the action and automatic save but still updates the UI.
local function Set(id, value, silent)
	local old = StateConfig[id]
	if secrets_load_failed and EXCLUDED_FROM_EXPORT[id] then
		local events = Events[id]
		if events and events.Update and old ~= nil then events.Update(old) end
		if State.Notify then
			State.Notify("Private settings unavailable", "Repair the private settings file and reload the profile before editing.", { Type = "error" })
		end
		return false
	end
	if values_equal(old, value) then
		return false
	end

	StateConfig[id] = value
	local events_map = Events[id]

	if events_map then
		-- stylua: ignore start
		local update = events_map.Update
		if update then update(value) end
		-- stylua: ignore end

		-- A listener can remove itself or open a replacement widget during an update.
		if #events_map.Listeners > 0 then
			for _, listener in table.clone(events_map.Listeners) do
				listener(value)
			end
		end
	end

	if not silent then
		RunAction(id, value, old)

		if Defaults[id] ~= nil then
			SaveConfig()
		end
	end
	return true
end

local function GetUpdateEvent(id)
	local events_map = Events[id]
	return events_map and events_map.Update
end

local function GetEvents(id)
	local events_map = Events[id]
	if events_map then
		return events_map
	else
		local new = { Listeners = {} }
		Events[id] = new
		return new
	end
end

local function BindUpdate(instance, id, update)
	local events = GetEvents(id)
	events.Update = update

	instance.Destroying:Once(function()
		if events.Update == update then
			events.Update = nil
		end
	end)
end

local function OnChange(id, fn)
	Actions[id] = fn
end

local function Subscribe(id, fn)
	local listeners = GetEvents(id).Listeners
	table.insert(listeners, fn)

	return function()
		local index = table.find(listeners, fn)
		if index then
			table.remove(listeners, index)
		end
	end
end

return {
	State = StateConfig,
	Values = StateConfig,
	Defaults = Defaults,
	Sliders = Sliders,
	Events = Events,

	GenerateDefaults = GenerateDefaults,
	GetSliderValue = GetSliderValue,
	SaveConfig = SaveConfig,
	ValidateName = ValidateName,
	WriteConfig = WriteConfig,
	Export = Export,
	SaveSecrets = SaveSecrets,
	LoadSecrets = LoadSecrets,
	ExcludedFromExport = EXCLUDED_FROM_EXPORT,

	RunAction = RunAction,
	Set = Set,

	GetUpdateEvent = GetUpdateEvent,
	GetEvents = GetEvents,
	BindUpdate = BindUpdate,
	OnChange = OnChange,
	Subscribe = Subscribe,
}
end

__ATLAS_MODS["@s/core/listeners"] = function()
local list = {}

local function Add(name, listener)
	local old = list[name]
	list[name] = listener

	if old then
		pcall(old.Disconnect, old)
	end
end

local function Get(name)
	return list[name]
end

local function Disconnect(name)
	local listener = list[name]
	if listener then
		pcall(listener.Disconnect, listener)
		list[name] = nil
	end
end

local function DisconnectAll()
	for name in list do
		Disconnect(name)
	end
end

return {
	Add = Add,
	Get = Get,
	Disconnect = Disconnect,
	DisconnectAll = DisconnectAll,
}
end

__ATLAS_MODS["@s/core/manager"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local ConfigValues = __ATLAS_REQUIRE("@s/core/config").Values

local TASK_INTERRUPT_CATEGORY = {
	combat = "Combat",
	vicious = "Combat",
	windy = "Combat",
	antchallenge = "Combat",
	planters = "Planters",
	quests = "Quests",
	toys = "Toys",
	star_amulet = "Toys",
	hive = "Toys",
	progression = "Toys",
}

local function CanInterruptGather(task_name)
	local category = TASK_INTERRUPT_CATEGORY[task_name]
	if not category then
		return true
	end
	if ConfigValues["toys_interrupt"] == false then
		return false
	end
	local wl = ConfigValues["toys_int_wl"]
	if type(wl) == "table" and next(wl) ~= nil then
		return wl[category] == true
	end
	return true
end








local Queue = {}
local Fallback = {}
local EnabledTasks = {}

local Priorities = {}
local last_priority = 0

local function find_priority_index(list, target_prio, high, inclusive)
	local low = 1

	while low <= high do
		local mid = bit32.rshift(low + high, 1)
		local mid_prio = list[mid].Priority

		if mid_prio < target_prio or (inclusive and mid_prio == target_prio) then
			low = mid + 1
		else
			high = mid - 1
		end
	end

	return low
end

local function Add(
	name,
	fn,
	fallback,
	skip_conditions,
	priority
)
	local target_queue = if fallback then Fallback else Queue
	local next_prio = priority or (last_priority + 2)

	Priorities[name] = next_prio
	last_priority = next_prio

	local entry = {
		Name = name,
		SkipConditions = skip_conditions,
		Priority = next_prio,
		FN = fn,
	}

	local count = #target_queue
	if count == 0 or target_queue[count].Priority <= next_prio then
		target_queue[count + 1] = entry
		return
	end

	local index = find_priority_index(target_queue, next_prio, count - 1, true)
	table.insert(target_queue, index, entry)
end

local function Remove(name, fallback)
	-- stylua: ignore start
	local prio = Priorities[name]
	if not prio then return end
	-- stylua: ignore end

	Priorities[name] = nil
	local target_queue = if fallback then Fallback else Queue
	local start_index = find_priority_index(target_queue, prio, #target_queue, false)

	for i = start_index, #target_queue do
		local entry = target_queue[i]
		if entry.Priority ~= prio then
			break
		end

		if entry.Name == name then
			table.remove(target_queue, i)
			break
		end
	end
end

local function Cancel(name, bool, task, cancel_key, set_value)
	if set_value then
		EnabledTasks[name] = bool or nil
	end

	if not task or Context[cancel_key] then
		return
	end

	local cancel
	if bool then
		if cancel_key == "Cancelled" and State.Status == "farm" and not CanInterruptGather(name) then
			return
		end
		local prio = Priorities[name]
		cancel = if prio then prio <= task.Priority else nil
	else
		cancel = task.Name == name and Priorities[name] == task.Priority
	end

	if cancel then
		Context[cancel_key] = true
	end
end

local function CancelTask1(name)
	if State.Status == "farm" and not CanInterruptGather(name) then
		return
	end
	local t1 = State.Task1
	local prio = Priorities[name]

	if t1 and prio and prio < t1.Priority then
		Context.Cancelled = true
	end
end

local function CancelTask2(name)
	local t2 = State.Task2
	local prio = Priorities[name]

	if t2 and prio and not Context.Avoid and prio < (Context.Priority or t2.Priority) then
		Context.Cancelled2 = true
	end
end

return {
	Queue = Queue,
	Fallback = Fallback,
	EnabledTasks = EnabledTasks,
	Priorities = Priorities,

	Add = Add,
	Remove = Remove,
	Cancel = Cancel,
	CancelTask1 = CancelTask1,
	CancelTask2 = CancelTask2,
	CanInterruptGather = CanInterruptGather,
}
end

__ATLAS_MODS["@s/core/tasks"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local list = {}

local function Cancel(name)
	local t = list[name]
	if t then
		pcall(task.cancel, t)
		list[name] = nil
	end
end

local function Add(name, fn)
	Cancel(name)

	local t = coroutine.create(function()
		local ok, err = pcall(function()
			fn()
			return nil
		end)

		if list[name] == coroutine.running() then
			list[name] = nil
		end

		if not ok then
			local notify = assert(State.Notify)
			notify(`Task Failed`, `{name}: {err}`, { Type = "error" })
		end
	end)

	list[name] = t
	task.spawn(t)
end

local function Get(name)
	return list[name]
end

local function CancelAll()
	for name in list do
		Cancel(name)
	end
end

return {
	Add = Add,
	Get = Get,
	Cancel = Cancel,
	CancelAll = CancelAll,
}
end

__ATLAS_MODS["@s/features/amulets"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.Values
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local State = __ATLAS_REQUIRE("@s/state")
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")











local KIND_CONFIG = {
	kb = { EnabledKey = "amulet_kb", OldKey = "amulet_kb_old", GroupName = "King Beetle", MatchPrefix = "King Beetle" },
	snail = { EnabledKey = "amulet_snail", OldKey = "amulet_snail_old", GroupName = "Shell", MatchPrefix = "Shell" },
	ant = { EnabledKey = "amulet_ant", OldKey = "amulet_ant_old", GroupName = "Ant", MatchPrefix = "Ant" },
	star = { EnabledKey = "star_amulet", OldKey = nil, GroupName = "Star", MatchPrefix = "Star" },
	cog = { EnabledKey = "amulet_cog", OldKey = "amulet_cog_old", GroupName = "Cog", MatchPrefix = "Cog" },
}

local KIND_CFG_KEYS = {
	kb = { Stats = "amulet_cfg_kb_stats", Passives = "amulet_cfg_kb_passives", MinStats = "amulet_cfg_kb_min_stats" },
	snail = { Stats = "amulet_cfg_snail_stats", Passives = "amulet_cfg_snail_passives", MinStats = "amulet_cfg_snail_min_stats" },
	ant = { Stats = "amulet_cfg_ant_stats", Passives = "amulet_cfg_ant_passives", MinStats = "amulet_cfg_ant_min_stats" },
	star = { Stats = "amulet_cfg_star_stats", Passives = "amulet_cfg_star_passives", MinStats = "amulet_cfg_star_min_stats" },
	cog = { Stats = "amulet_cfg_cog_stats", Passives = "amulet_cfg_cog_passives", MinStats = "amulet_cfg_cog_min_stats" },
}

local EMPTY_TABLE = {}

local function detect_kind(amulet_type, group)
	local hay = (tostring(amulet_type) .. " " .. tostring(group or "")):lower()
	if hay:find("king beetle", 1, true) then
		return "kb"
	elseif hay:find("shell", 1, true) then
		return "snail"
	elseif hay:find("ant", 1, true) then
		return "ant"
	elseif hay:find("star", 1, true) then
		return "star"
	elseif hay:find("cog", 1, true) then
		return "cog"
	end
	return nil
end

local function is_keep_old(kind)
	if kind == "kb" then
		return StateConfig["amulet_kb_old"] == true
	elseif kind == "snail" then
		return StateConfig["amulet_snail_old"] == true
	elseif kind == "ant" then
		return StateConfig["amulet_ant_old"] == true
	elseif kind == "cog" then
		return StateConfig["amulet_cog_old"] == true
	end
	return false
end

local function EvaluateOffer(kind, offer)
	local meta = KIND_CONFIG[kind]
	if not meta then
		return false, "Unknown amulet kind"
	end
	if is_keep_old(kind) then
		return false, "Auto Keep Old enabled"
	end

	local cfg_keys = KIND_CFG_KEYS[kind]
	local req_stats = StateConfig[cfg_keys.Stats]
	local req_passives = StateConfig[cfg_keys.Passives]
	local min_matches = StateConfig[cfg_keys.MinStats]
	local min_needed = if type(min_matches) == "number" then min_matches else 0

	local offer_stats = if type(offer.Stats) == "table" then offer.Stats else EMPTY_TABLE
	local offer_passives = if type(offer.Passives) == "table" then offer.Passives else EMPTY_TABLE

	-- Check required passives (for Star / Supreme Amulets)
	if type(req_passives) == "table" and next(req_passives) then
		local wanted_count = 0
		local matched_passives = 0
		for pname, wanted in req_passives do
			if wanted == true then
				wanted_count += 1
				if table.find(offer_passives, pname) ~= nil then
					matched_passives += 1
				end
			end
		end
		local need_double = kind == "star" and StateConfig["star_amulet_double"] == true
		local required_passives = if need_double then math.min(2, wanted_count) else math.min(1, wanted_count)
		if matched_passives < required_passives then
			return false, `Passives {matched_passives}/{required_passives}`
		end
	end

	-- Check desired stats match count
	if type(req_stats) == "table" and next(req_stats) then
		local matched = 0
		for sname, wanted in req_stats do
			if wanted == true and offer_stats[sname] ~= nil and offer_stats[sname] > 0 then
				matched += 1
			end
		end
		if matched < min_needed then
			return false, `Stats {matched}/{min_needed}`
		end
		return true, `Matched {matched} stat(s)`
	end

	return true, "No filter restrictions"
end

local function close_rewards_popup()
	local rs = Services.ReplicatedStorage
	local gui = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("Gui") else nil
	local popup_mod = if gui and type(gui.FindFirstChild) == "function" then gui:FindFirstChild("RewardsPopUp") else nil
	if popup_mod then
		local ok, popup = pcall(require, popup_mod)
		if ok and type(popup) == "table" and type(popup.Close) == "function" then
			pcall(popup.Close)
		end
	end
end

local function HandleOffer(offer)
	local kind = detect_kind(offer.Type, offer.Group)
	if not kind then
		return false, "Unrecognized amulet type"
	end
	local meta = KIND_CONFIG[kind]
	if StateConfig[meta.EnabledKey] ~= true then
		return false, `Auto {meta.GroupName} Amulet disabled`
	end

	local accept, reason = EvaluateOffer(kind, offer)
	local group = offer.Group or meta.GroupName
	if accept then
		pcall(Remotes.Event.ClientAcceptAmulet, group, offer.Type, offer.ModsDescription or "")
		close_rewards_popup()
		if State.Console then
			State.Console.Log(`Accepted {offer.Type}: {reason}`)
		end
		if kind == "star" then
			-- Auto Star Amulet stops immediately on finding a match
			Config.Set("star_amulet", false)
			if State.Notify then
				State.Notify("Star Amulet Found", `Accepted {offer.Type} ({reason})`, { Type = "success" })
			end
		end
		return true, reason
	else
		pcall(Remotes.Event.ClientRejectAmulet, group, offer.Type)
		close_rewards_popup()
		if State.Console then
			State.Console.Log(`Rejected {offer.Type}: {reason}`)
		end
		return false, reason
	end
end

local function get_amulets_module()
	local rs = Services.ReplicatedStorage
	local mod = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("Amulets") else nil
	if mod then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			return res
		end
	end
	return nil
end

local function ExtractAmuletFromRewards(payload)
	if type(payload) ~= "table" then
		return nil
	end
	if payload.Category == "Amulet" and type(payload.Type) == "string" then
		return payload
	end
	for _, entry in ipairs(payload) do
		if type(entry) == "table" and entry.Category == "Amulet" and type(entry.Type) == "string" then
			return entry
		end
	end
	if type(payload.Type) == "string" then
		return payload
	end
	return nil
end

local STAT_TYPE_TO_LABEL = {
	BaseProductionRate = "Convert Rate",
	BaseConversionRate = "Convert Rate",
	BeeAbilityRate = "Bee Ability Rate",
	CriticalChance = "Critical Chance",
	CriticalPower = "Critical Power",
	PollenConversion = "Instant Conversion",
	InstantConversion = "Instant Conversion",
	GooAmount = "Goo",
	GooConversion = "Goo Conversion",
	AttackPower = "Bee Attack",
	MovementCollection = "Movement Collection",
}

local function ParseBSSMods(amulet_data, mods_desc)
	local stats = {}
	local passives = {}
	local seen_passive = {}

	local function add_passive(name)
		if name ~= "" and not seen_passive[name] then
			seen_passive[name] = true
			table.insert(passives, name)
		end
	end

	-- 1. Real BSS StatModifier objects from Amulets/init.luau:
	--    { Type = "PollenBonus"|"PlayerAbility"|..., Op = "Add"|"Mul", Value = number, Params = { Color?, Zone?, Tag?, Ability? } }
	if type(amulet_data) == "table" and type(amulet_data.Mods) == "table" then
		for _, m in ipairs(amulet_data.Mods) do
			if type(m) ~= "table" then
				continue
			end
			if type(m.Type) == "string" then
				local params = if type(m.Params) == "table" then m.Params else nil
				if m.Type == "PlayerAbility" and params and type(params.Ability) == "string" then
					add_passive(params.Ability)
				elseif m.Type == "PollenBonus" then
					local val = if type(m.Value) == "number" then m.Value else 1
					if params and type(params.Zone) == "string" then
						stats[`{params.Zone} Pollen`] = val
					elseif params and type(params.Color) == "string" then
						stats[`{params.Color} Pollen`] = val
					elseif params and params.Tag == "Bee Gather" then
						stats["Pollen From Bees"] = val
					else
						stats["Pollen"] = val
					end
				else
					local label = STAT_TYPE_TO_LABEL[m.Type] or m.Type
					local val = if type(m.Value) == "number" then m.Value else 1
					stats[label] = val
				end
			elseif type(m[1]) == "string" and type(m[2]) == "number" then
				-- Legacy / test tuple fallback
				stats[m[1]] = m[2]
			end
		end
	end

	-- 2. Direct Passives array fallback (for unit tests)
	if type(amulet_data) == "table" and type(amulet_data.Passives) == "table" then
		for _, p in ipairs(amulet_data.Passives) do
			if type(p) == "string" then
				add_passive(p)
			end
		end
	end

	-- 3. ModsDescription text fallback (catches any future BSS modifier types automatically)
	if type(mods_desc) == "string" and mods_desc ~= "" then
		for line in mods_desc:gmatch("[^\r\n]+") do
			local clean = line:gsub("^%s+", ""):gsub("%s+$", "")
			local num_s, name_s = clean:match("^%+([%d%.]+)%%?%s+(.+)$")
			if num_s and name_s then
				local n = tonumber(num_s)
				if n and stats[name_s] == nil then
					stats[name_s] = n
				end
			else
				local passive_name = clean:match("^%+Passive:%s*(.+)$")
				if passive_name then
					add_passive(passive_name)
				end
			end
		end
	end

	return stats, passives
end

local function StartListener()
	if Listeners.Get("amulet_prompt") then
		return
	end
	local events = Remotes.Events
	-- Verified against BSS ClientScripts/Listeners/ItemListener.luau: ServerOfferReward(rewardsList, amuletsTable, title)
	local reward_ev = if events and type(events.FindFirstChild) == "function"
		then events:FindFirstChild("ServerOfferReward")
		elseif type(events) == "table" then events.ServerOfferReward
		else nil
	local sig = if reward_ev then (reward_ev).OnClientEvent else nil
	if not sig then
		return
	end

	Listeners.Add(
		"amulet_prompt",
		sig:Connect(function(rewards_payload)
			local amulet_data = ExtractAmuletFromRewards(rewards_payload)
			if not amulet_data then
				return
			end
			local amod = get_amulets_module()
			local group = if amod and type(amod.GetGroup) == "function"
				then amod.GetGroup(amulet_data.Type)
				else nil
			local desc = if amod and type(amod.ModsDescription) == "function"
				then amod.ModsDescription(amulet_data)
				else ""
			local stats, passives = ParseBSSMods(amulet_data, desc)
			task.delay(0.75, function()
				HandleOffer({
					Type = amulet_data.Type,
					Group = group,
					Stats = stats,
					Passives = passives,
					ModsDescription = desc,
				})
			end)
		end)
	)
end

return {
	KindConfig = KIND_CONFIG,
	DetectKind = detect_kind,
	ExtractAmuletFromRewards = ExtractAmuletFromRewards,
	ParseBSSMods = ParseBSSMods,
	EvaluateOffer = EvaluateOffer,
	HandleOffer = HandleOffer,
	StartListener = StartListener,
}
end

__ATLAS_MODS["@s/features/beequips"] = function()
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values
local State = __ATLAS_REQUIRE("@s/state")
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local Shops = __ATLAS_REQUIRE("@s/movement/shops")
local Move = __ATLAS_REQUIRE("@s/movement").Move

-- Verified against ReplicatedStorage/WaxTypes.luau
local WAX_ODDS = {
	Soft = { Upgrades = 1, SuccessRate = 1.0, DestroyOnFail = false },
	Hard = { Upgrades = 2, SuccessRate = 0.6, DestroyOnFail = false },
	Caustic = { Upgrades = 4, SuccessRate = 0.25, DestroyOnFail = true },
	Swirled = { Upgrades = 0, SuccessRate = 1.0, RerollStats = true },
}

local function ComputeRealPotential(quality)
	local q = if type(quality) == "number" then math.clamp(quality, 0, 1) else 0.5
	return math.floor((q * 5) * 100 + 0.5) / 100
end

local function PredictWaxSummary(waxes_used, max_waxes)
	local remaining = math.max(0, (max_waxes or 5) - waxes_used)
	if remaining <= 0 then
		return "0 waxes left (Swirled reroll only)"
	end
	local soft_gain = remaining * WAX_ODDS.Soft.Upgrades
	local hard_exp = math.floor(remaining * WAX_ODDS.Hard.Upgrades * WAX_ODDS.Hard.SuccessRate * 10 + 0.5) / 10
	local caustic_survive = math.floor((WAX_ODDS.Caustic.SuccessRate ^ remaining) * 1000 + 0.5) / 10
	return `{remaining} left | Soft +{soft_gain} | Hard E[+{hard_exp}] | Caustic x{remaining} survive {caustic_survive}%`
end

local BEEQUIP_BUCKETS = { "Storage", "Inbox" }

local function has_any_true(tbl)
	if type(tbl) ~= "table" then
		return false
	end
	for _, v in tbl do
		if v == true then
			return true
		end
	end
	return false
end

local function get_cycling_shop_cache()
	local rs = Services.ReplicatedStorage
	local tools = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("ShopTools") else nil
	local mod = if tools then tools:FindFirstChild("CyclingShopTools") else nil
	if mod then
		local ok, m = pcall(require, mod)
		if ok and type(m) == "table" and type(m.GetCache) == "function" then
			local cok, cache = pcall(m.GetCache)
			if cok and type(cache) == "table" then
				return cache
			end
		end
	end
	return nil
end

local function TryBuyDapperBeequips()
	if StateConfig["dapper"] ~= true then
		return false
	end
	local buy_map = StateConfig["beequips_to_buy"]
	if not has_any_true(buy_map) then
		return false
	end

	local max_slot = if type(StateConfig["dapper_slots"]) == "number" then StateConfig["dapper_slots"] else 5
	local offers = get_cycling_shop_cache()
	if not offers then
		pcall(Remotes.Event.CyclingShopEvent)
		return false
	end

	local slot_idx = 0
	for bundle_id, info in offers do
		slot_idx += 1
		if slot_idx > max_slot then
			break
		end
		local bq_name = if type(info) == "table" then (info.Name or info.Type or bundle_id) else bundle_id
		if type(bq_name) == "string" and buy_map[bq_name] == true then
			if State.Console then
				State.Console.Status(true, `Dapper Shop: Buying {bq_name}`)
			end
			if Move(Shops.DapperBeequipShop, "Dapper Bear Shop") then
				task.wait(0.25)
				pcall(Remotes.Event.ItemPackageEvent, "Purchase", {
					Category = "Bundle",
					Type = bundle_id,
					Amount = 1,
				})
				task.wait(0.6)
				return true
			end
		end
	end
	return false
end

local function get_beequip_types_module()
	local rs = Services.ReplicatedStorage
	local bqs = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("Beequips") else nil
	local mod = if bqs and type(bqs.FindFirstChild) == "function" then bqs:FindFirstChild("BeequipTypes") else nil
	if mod then
		local ok, m = pcall(require, mod)
		if ok and type(m) == "table" then
			return m
		end
	end
	return nil
end

local function is_permanent_beequip_with(btypes, name)
	if btypes and type(btypes.Get) == "function" then
		local ok, def = pcall(btypes.Get, name)
		if ok and type(def) == "table" and def.Permanent == true then
			return true
		end
	end
	return false
end

local function TryDeleteBeequips(cache)
	if StateConfig["bq_del"] ~= true then
		return 0
	end
	local del_map = StateConfig["discard_beequips"]
	if not has_any_true(del_map) then
		return 0
	end
	local max_pot = if type(StateConfig["bq_del_max_pot"]) == "number" then StateConfig["bq_del_max_pot"] else 3
	if type(cache) ~= "table" or type(cache.Beequips) ~= "table" then
		return 0
	end

	-- Verified against Beequips/BeequipFile.luau & BeequipInspector/init.luau:268:
	-- Real fields: bq.T (type), bq.Q (quality 0..1), bq.IDs (4-int tuple)
	-- Exact remote payload: BeequipEvent("Discard", { BeequipIDs = bq.IDs })
	local deleted = 0
	local btypes_checked = false
	local btypes = nil
	for _, bucket_name in BEEQUIP_BUCKETS do
		local list = cache.Beequips[bucket_name]
		if type(list) ~= "table" then
			continue
		end
		for _, bq in list do
			if type(bq) ~= "table" then
				continue
			end
			local btype = if type(bq.T) == "string" then bq.T elseif type(bq.Type) == "string" then bq.Type else nil
			if btype and del_map[btype] == true then
				local ids = if type(bq.IDs) == "table" then bq.IDs elseif bq.ID ~= nil then { bq.ID } else nil
				if not ids then
					continue
				end
				local quality = if type(bq.Q) == "number" then bq.Q else bq.Quality
				local pot = ComputeRealPotential(quality)
				if pot <= max_pot then
					if not btypes_checked then
						btypes_checked = true
						btypes = get_beequip_types_module()
					end
					if not is_permanent_beequip_with(btypes, btype) then
						local ok = pcall(Remotes.Event.BeequipEvent, "Discard", { BeequipIDs = ids })
						if ok then
							deleted += 1
							task.wait(0.2)
						end
					end
				end
			end
		end
	end
	return deleted
end

local inspector_hooked = false
local function SyncInspectorOverlays()
	local want_pot = StateConfig["bq_real_pot"] == true
	local want_wax = StateConfig["bq_wax_predictor"] == true
	if (not want_pot and not want_wax) or inspector_hooked then
		return
	end
	local rs = Services.ReplicatedStorage
	local gui = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("Gui") else nil
	local bq_menus = if gui then gui:FindFirstChild("BeequipMenus") else nil
	local insp_mod = if bq_menus then bq_menus:FindFirstChild("BeequipInspector") else nil
	if not insp_mod then
		return
	end
	local ok, insp = pcall(require, insp_mod)
	if not ok or type(insp) ~= "table" or type(insp.SetBeequipFile) ~= "function" then
		return
	end

	inspector_hooked = true
	local orig = insp.SetBeequipFile
	insp.SetBeequipFile = function(self, file)
		local ret = orig(self, file)
		pcall(function()
			if not file or not self or not self.GeneralInfoGuiBox then
				return
			end
			if StateConfig["bq_real_pot"] == true then
				local raw_q = if type(file.GetQuality) == "function" then file:GetQuality() else file.Q
				local q = ComputeRealPotential(raw_q)
				local box_q = self.GeneralInfoGuiBox:FindFirstChild("BoxQuality")
				local lbl = if box_q then box_q:FindFirstChild("TextLabel") else nil
				if lbl and lbl:IsA("TextLabel") then
					lbl.Text = `{lbl.Text} ({string.format("%.2f", q)})`
				end
			end
			if StateConfig["bq_wax_predictor"] == true and State.Console then
				local used = if type(file.W) == "table"
					then #file.W
					elseif type(file.Waxes) == "table" then #file.Waxes
					else 0
				State.Console.Log(`Wax Predictor: {PredictWaxSummary(used, 5)}`)
			end
		end)
		return ret
	end
end

return {
	WaxOdds = WAX_ODDS,
	ComputeRealPotential = ComputeRealPotential,
	PredictWaxSummary = PredictWaxSummary,
	TryBuyDapperBeequips = TryBuyDapperBeequips,
	TryDeleteBeequips = TryDeleteBeequips,
	SyncInspectorOverlays = SyncInspectorOverlays,
}
end

__ATLAS_MODS["@s/features/boss_loot"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values
local Services = __ATLAS_REQUIRE("@s/services")
local Tween = __ATLAS_REQUIRE("@s/movement/tween")
local TweenTo = Tween.TweenTo
local HoldAt = Tween.HoldAt
local WalkTo = __ATLAS_REQUIRE("@s/movement/walk").WalkTo










local MAX_TOKEN_ATTEMPTS = 2
local CONFIRM_TIMEOUT = 0.32
local QUIET_EXIT_SEC = 2.0
local DEFAULT_MAX_DY = 12

local function in_bounds(pos, center, radius_sq, bounds)
	if bounds then
		if
			pos.X < bounds.MinX
			or pos.X > bounds.MaxX
			or pos.Z < bounds.MinZ
			or pos.Z > bounds.MaxZ
			or pos.Y < bounds.MinY
			or pos.Y > bounds.MaxY
		then
			return false
		end
	elseif math.abs(pos.Y - center.Y) > DEFAULT_MAX_DY then
		return false
	end

	local dx = pos.X - center.X
	local dz = pos.Z - center.Z
	return (dx * dx + dz * dz) <= radius_sq
end

local function resolve_stand_y(tok_y, center_y, bounds)
	local floor_y = if bounds then bounds.MinY + 2 else (center_y - 3)
	if math.abs(tok_y - center_y) <= 10 then
		return math.min(math.max(tok_y, floor_y + 2.5), tok_y + 2.5)
	end
	return center_y
end

local function wait_for_pickup(is_done, timeout_sec)
	local rs = Services.RunService
	local hb = if rs then rs.Heartbeat else nil
	local deadline = os.clock() + timeout_sec
	while os.clock() < deadline and not is_done() do
		if hb then
			hb:Wait()
		else
			task.wait(0.05)
		end
	end
end

local function Sweep(
	center,
	radius,
	max_sec,
	settle_sec,
	bounds,
	label
)
	local collectibles = if workspace then workspace:FindFirstChild("Collectibles") else nil
	if not collectibles or not State.Root or not State.Humanoid then
		return 0
	end

	if label and State.Console then
		State.Console.Status(true, `Collecting {label} Loot`)
	end

	-- Allow server LootCondensed / Line / FieldScatter waves to spawn before sweeping
	local settle_end = os.clock() + (settle_sec or 1.2)
	while os.clock() < settle_end and State.Active and not Context.Cancelled do
		task.wait(0.1)
	end

	local radius_sq = radius * radius
	local deadline = os.clock() + math.max(max_sec, 1)
	local attempts = {}
	local collected = 0
	local empty_since = nil

	while os.clock() < deadline and State.Active and not Context.Cancelled do
		local root = State.Root
		local humanoid = State.Humanoid
		if not root or not humanoid or humanoid.Health <= 0 then
			break
		end

		local rpos = root.Position
		local rx, rz = rpos.X, rpos.Z
		local best_tok = nil
		local best_pos = nil
		local best_dist_sq = math.huge

		for _, tok in collectibles:GetChildren() do
			if tok:IsA("BasePart") and tok.Transparency < 0.9 then
				if (attempts[tok] or 0) >= MAX_TOKEN_ATTEMPTS then
					continue
				end
				local pos = tok.Position
				if not in_bounds(pos, center, radius_sq, bounds) then
					continue
				end
				local dx = pos.X - rx
				local dz = pos.Z - rz
				local d_sq = dx * dx + dz * dz
				if d_sq < best_dist_sq then
					best_dist_sq = d_sq
					best_tok = tok
					best_pos = pos
				end
			end
		end

		if not best_tok or not best_pos then
			local now = os.clock()
			if not empty_since then
				empty_since = now
			elseif (now - empty_since) >= QUIET_EXIT_SEC then
				break
			end
			task.wait(0.15)
			continue
		end

		empty_since = nil
		local target_tok = best_tok
		local target_pos = best_pos
		attempts[target_tok] = (attempts[target_tok] or 0) + 1

		local target_y = resolve_stand_y(target_pos.Y, center.Y, bounds)
		local goal = Vector3.new(target_pos.X, target_y, target_pos.Z)
		local tok_done = function()
			return not State.Active
				or Context.Cancelled == true
				or target_tok.Parent == nil
				or target_tok.Transparency >= 0.9
		end

		if StateConfig["tween_enabled"] == true then
			if TweenTo(goal, StateConfig["tween_speed"], false, false, tok_done) then
				HoldAt(goal, CONFIRM_TIMEOUT, tok_done, false, target_pos)
			end
		else
			WalkTo(humanoid, root, goal, 2.5, false, nil, nil, false, true)
			if not tok_done() then
				wait_for_pickup(tok_done, CONFIRM_TIMEOUT)
			end
		end

		if target_tok.Parent == nil or target_tok.Transparency >= 0.9 then
			collected += 1
		end
	end

	return collected
end

return {
	Sweep = Sweep,
	ResolveStandY = resolve_stand_y,
	InBounds = in_bounds,
}
end

__ATLAS_MODS["@s/features/equipment"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local _StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Shops = __ATLAS_REQUIRE("@s/movement/shops")
local Move = __ATLAS_REQUIRE("@s/movement").Move

local ShopMap = {
	["Gummy Mask"] = Shops.GummyBearShop,
	["Gummyballer"] = Shops.GummyBearShop,
	["Bubble Mask"] = Shops.BlueHQ,
	["Tide Popper"] = Shops.BlueHQ,
	["Fire Mask"] = Shops.RedHQ,
	["Dark Scythe"] = Shops.RedHQ,
	["Diamond Mask"] = Shops.DiamondMaskShop,
	["Demon Mask"] = Shops.LavaShop,
	["Honey Mask"] = Shops.MasterRoomShop,
	["Petal Wand"] = Shops["Petal Shop"],
}

local failed_end_time
--- Returns false if context is cancelled. Retries are already handled
local function Equip(item, silent)
	if failed_end_time then
		if os.clock() < failed_end_time then
			return true
		end

		failed_end_time = nil
	end

	local shop = ShopMap[item]
	local owned

	if not shop then
		return true
	end

	local cache = Remotes.Cache()
	local mask = string.find(item, "Mask") ~= nil
	local items = if mask then cache.Accessories else cache.Collectors

	for _, v in items do
		if v == item then
			owned = true
			break
		end
	end

	if not owned then
		return true
	end

	if not silent then
		local console = assert(State.Console)
		console.Status(nil, "Equiping", item)
	end

	for i = 1, 4 do
		if Move(ShopMap[item], item) then
			task.wait(0.25)
			break
		end

		if Context.Cancelled or Context.Cancelled2 then
			return false
		end

		if i == 4 then
			failed_end_time = os.clock() + 60
			return true
		end
	end

	local data = {
		Type = item,
		Category = if mask then "Accessory" else "Collector",
	}

	if Remotes.Event.ItemPackageEvent("Equip", data) then
		task.wait(0.25)
		return true
	else
		local console = assert(State.Console)
		console.Error("Failed to equip", item)

		failed_end_time = os.clock() + 60
		return true
	end
end

--- Returns false if context is cancelled. Retries are already handled
--[[ local function DemonMask(task: string): boolean
	return StateConfig.demon_mask
		and StateConfig.demon_mask_wl[task] == true
		and not State.Character:FindFirstChild("Demon Mask")
		and Equip("Demon Mask", true)
end ]]

return {
	Equip = Equip,
	--DemonMask = DemonMask,
}
end

__ATLAS_MODS["@s/features/face"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local Tasks = __ATLAS_REQUIRE("@s/core/tasks")
local RunService = __ATLAS_REQUIRE("@s/services").RunService

local ShiftLock = __ATLAS_REQUIRE("@s/movement/face").ShiftLock
local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo
local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Bubbles = Items.Bubble
local Balloons = Items.Balloon
local Blooms = Items.Bloom
local Flames = Items.Flame

local function face()
	while RunService.Heartbeat:Wait() do
		if State.Status == "farm" then
			local field = State.FieldName
			local field_pos = State.FieldPosition

			if not field or not field_pos then
				continue
			end

			local root = State.Root
			local start_pos = root.Position
			local nearest, nearestd

			local bubbles = StateConfig.face_bubbles
			local gbubbles = StateConfig.face_gbubbles

			if bubbles or gbubbles then
				for i, data in Bubbles do
					if not bubbles and not data.Gold then
						continue
					end

					local pos = data.Position

					if GetField(pos, data, Bubbles, i) ~= field then
						continue
					end

					local dx = pos.X - start_pos.X
					local dz = pos.Z - start_pos.Z
					local distance = dx * dx + dz * dz

					if distance > 36 and not (nearestd and distance <= nearestd) then
						nearest = pos
						nearestd = distance
					end
				end
			end

			local balloons = StateConfig.face_balloons
			local gballoons = StateConfig.face_gballoons

			if (balloons or gballoons) and GetBuffInfo("Tidal Surge") then
				for i, data in Balloons do
					if not balloons and data.Body.BrickColor.Name ~= "Gold" then
						continue
					end

					local pos = data.Body.Position

					if GetField(pos, data, Balloons, i) ~= field then
						continue
					end

					local dx = pos.X - start_pos.X
					local dz = pos.Z - start_pos.Z
					local distance = dx * dx + dz * dz

					if distance > 25 and not (nearestd and distance <= nearestd) then
						nearest = pos
						nearestd = distance
					end
				end
			end

			if StateConfig.face_blooms then
				for i, data in pairs(Blooms) do
					if typeof(i) == "Instance" and (i).Parent == nil then
						Blooms[i] = nil
						continue
					end

					local pos = if data then data.Position else nil
					if not pos then
						Blooms[i] = nil
						continue
					end

					if GetField(pos, data, Blooms, i) ~= field then
						continue
					end

					local dx = pos.X - start_pos.X
					local dz = pos.Z - start_pos.Z
					local distance = dx * dx + dz * dz

					if distance > 36 and not (nearestd and distance <= nearestd) then
						nearest = pos
						nearestd = distance
					end
				end
			end

			if StateConfig.face_fires then
				if StateConfig.face_refresh then
					local dont_refresh = false
					local flame

					for pos, data in Flames do
						if not data.Active or data.Dark or GetField(pos, data, Flames, pos) ~= field then
							continue
						end

						local timeleft = data.End - os.clock()
						local dx = pos.X - start_pos.X
						local dz = pos.Z - start_pos.Z
						local distance = dx * dx + dz * dz

						if timeleft > 3 and distance < 30 * 30 then
							dont_refresh = true
						end

						if distance > 25 then
							if
								timeleft < 3
								and distance < 30 * 30
								and (not nearestd or not flame or distance < nearestd)
							then
								flame = true
								nearest = pos
								nearestd = distance
							elseif not nearestd or not flame and distance < nearestd then
								flame = nil
								nearest = pos
								nearestd = distance
							end
						end
					end

					if nearest and flame then
						State.StopDig = nil
					else
						State.StopDig = dont_refresh
					end
				else
					for pos, data in Flames do
						if not data.Active or data.Dark or GetField(pos, data, Flames, pos) ~= field then
							continue
						end

						local dx = pos.X - start_pos.X
						local dz = pos.Z - start_pos.Z
						local distance = dx * dx + dz * dz

						if distance > 25 and not (nearestd and distance <= nearestd) then
							nearest = pos
							nearestd = distance
						end
					end
				end
			end

			if not nearest and StateConfig.face_center then
				local dx = field_pos.X - start_pos.X
				local dz = field_pos.Z - start_pos.Z
				local distance = dx * dx + dz * dz

				if distance > 36 then
					nearest = field_pos
				end
			end

			if StateConfig.face_method == "BodyGyro" then
				local gyro = State.Gyro
				if not gyro or not gyro.Parent then
					gyro = Instance.new("BodyGyro")
					State.Gyro = gyro

					gyro.D = 0
					gyro.P = 5000
					gyro.Parent = root
				end
				assert(gyro)

				if nearest then
					gyro.MaxTorque = Vector3.new(0, math.huge, 0)
					gyro.CFrame = CFrame.new(start_pos, nearest)
				else
					gyro.MaxTorque = Vector3.new(0, 0, 0)
				end
			elseif nearest then
				ShiftLock(true)
				local camera = workspace.CurrentCamera

				camera.CFrame = CFrame.lookAt(
					camera.CFrame.Position,
					Vector3.new(nearest.X, camera.CFrame.Position.Y - 30, nearest.Z)
				)
			end
		else
			local gyro = State.Gyro

			if gyro then
				gyro:Destroy()
				State.Gyro = nil
			else
				State.StopDig = nil
				ShiftLock(false)
			end
		end
	end
end

return function(enabled)
	if enabled and not Tasks.Get("face") then
		Tasks.Add("face", face)
	elseif
		not enabled
		and not StateConfig.face_balloons
		and not StateConfig.face_blooms
		and not StateConfig.face_bubbles
		and not StateConfig.face_center
		and not StateConfig.face_fires
		and not StateConfig.face_gballoons
		and not StateConfig.face_gbubbles
	then
		Tasks.Cancel("face")
		ShiftLock(false)

		State.StopDig = false
		local gyro = State.Gyro

		if gyro then
			gyro:Destroy()
			State.Gyro = nil
		end
	end
end
end

__ATLAS_MODS["@s/features/hive"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.Values
local State = __ATLAS_REQUIRE("@s/state")
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer
local Shops = __ATLAS_REQUIRE("@s/movement/shops")
local Move = __ATLAS_REQUIRE("@s/movement").Move
local Bees = __ATLAS_REQUIRE("@s/utils/constants/bees")
local HiveCells = __ATLAS_REQUIRE("@s/utils/hive_cells")

local RARITY_TO_LABEL = {
	Common = "Any Common",
	Rare = "Any Rare",
	Epic = "Any Epic",
	Legendary = "Any Legendary",
	Mythic = "Any Mythic",
}

local EMPTY_TABLE = {}

local function GetSelectedSlot()
	local col = if type(StateConfig["hive_slot_col"]) == "number" then math.clamp(math.floor(StateConfig["hive_slot_col"]), 1, 5) else 1
	local row = if type(StateConfig["hive_slot_row"]) == "number" then math.clamp(math.floor(StateConfig["hive_slot_row"]), 1, 10) else 1
	return col, row
end

local function GetCell(cache, col, row)
	return HiveCells.GetCell(cache, col, row)
end

local function MatchesRJTarget(cell)
	local bee_type = HiveCells.GetBeeType(cell)
	if not bee_type then
		return false
	end
	if StateConfig["hive_rj_stop_gifted"] == true and HiveCells.HasTrait(cell, "Gifted") then
		return true
	end
	local wanted_bees = StateConfig["hive_rj_bee_types"]
	if type(wanted_bees) == "table" and wanted_bees[bee_type] == true then
		return true
	end
	local wanted_rarities = StateConfig["hive_rj_rarity"]
	if type(wanted_rarities) == "table" then
		local r = Bees.RarityByName[bee_type]
		local label = if r then RARITY_TO_LABEL[r] else nil
		if label and wanted_rarities[label] == true then
			return true
		end
	end
	return false
end

local function MatchesMutationTarget(cell)
	local muts = HiveCells.GetMutations(cell)
	if not muts then
		return false
	end
	local allowed = StateConfig["hive_mutations_types"]
	local min_val = if type(StateConfig["hive_mutations_min_val"]) == "number" then StateConfig["hive_mutations_min_val"] else 0
	for mut_type, raw_val in muts do
		if type(mut_type) ~= "string" then
			continue
		end
		if type(allowed) == "table" and next(allowed) and allowed[mut_type] ~= true then
			continue
		end
		-- BSS stores multiplicative mutations as 1.xx (e.g. 1.15 -> 15%) and additive/percentage as 0.08 or integer
		local pct_val = if type(raw_val) == "number" then raw_val else 0
		if mut_type:sub(-3) == "Mul" and pct_val >= 1 and pct_val < 5 then
			pct_val = math.floor((pct_val - 1) * 100 + 0.5)
		elseif pct_val > 0 and pct_val < 1 then
			pct_val = math.floor(pct_val * 100 + 0.5)
		end
		if pct_val >= min_val then
			return true
		end
	end
	return false
end

local function buy_shop_item(shop_pos, item_type, amount, buy_all)
	if not Move(shop_pos, `Buy {item_type}`) then
		return false
	end
	task.wait(0.25)
	if buy_all then
		pcall(Remotes.Event.ItemPackageEvent, "Purchase", {
			Category = "Eggs",
			Type = item_type,
			Amount = math.max(1, math.floor(amount)),
		})
	else
		local chunk = if item_type == "Basic" then 1 else math.min(amount, 10)
		local left = math.max(1, math.floor(amount))
		while left > 0 and State.Active do
			local n = math.min(chunk, left)
			pcall(Remotes.Event.ItemPackageEvent, "Purchase", {
				Category = "Eggs",
				Type = item_type,
				Amount = n,
			})
			left -= n
			task.wait(0.15)
		end
	end
	return true
end

local function move_to_hive()
	local spawn_pos = if Player and Player.SpawnPos and Player.SpawnPos.Value
		then Player.SpawnPos.Value.Position
		else nil
	if not spawn_pos then
		return false
	end
	return Move(spawn_pos, "Hive")
end

local function StepGiftedBasic(cache)
	if StateConfig["hive_gifted_basic"] ~= true then
		return false
	end
	local col, row = GetSelectedSlot()
	local cell = GetCell(cache, col, row)
	local bee_type = HiveCells.GetBeeType(cell)
	if bee_type == "Basic" and HiveCells.HasTrait(cell, "Gifted") then
		Config.Set("hive_gifted_basic", false)
		if State.Notify then
			State.Notify("Hive", `Gifted Basic Bee hatched at ({col}, {row})!`, { Type = "success" })
		end
		return false
	end

	local eggs = if type(cache.Eggs) == "table" then cache.Eggs else EMPTY_TABLE
	local need_egg = bee_type ~= "Basic"
	if need_egg then
		if (eggs.Basic or 0) <= 0 then
			if StateConfig["hive_buy_eggs"] == true then
				local amt = if type(StateConfig["hive_eggs_amount"]) == "number" then StateConfig["hive_eggs_amount"] else 10
				return buy_shop_item(Shops.BasicEggShop, "Basic", amt, StateConfig["hive_buy_all"] == true)
			end
			return false
		end
		if move_to_hive() then
			pcall(Remotes.Event.ConstructHiveCellFromEgg, col, row, "Basic", 1)
			task.wait(0.35)
			return true
		end
	else
		if (eggs.RoyalJelly or 0) <= 0 then
			if StateConfig["hive_buy_rj"] == true then
				local amt = if type(StateConfig["hive_rj_amount"]) == "number" then StateConfig["hive_rj_amount"] else 100
				return buy_shop_item(Shops.RoyalJellyShop, "RoyalJelly", amt, StateConfig["hive_buy_all"] == true)
			end
			return false
		end
		if move_to_hive() then
			pcall(Remotes.Event.ConstructHiveCellFromEgg, col, row, "RoyalJelly", 1)
			task.wait(0.35)
			return true
		end
	end
	return false
end

local function StepAutoRJ(cache)
	if StateConfig["hive_rj"] ~= true then
		return false
	end
	local col, row = GetSelectedSlot()
	local cell = GetCell(cache, col, row)
	if cell and MatchesRJTarget(cell) then
		pcall(Remotes.Event.AutoJellyCancel)
		Config.Set("hive_rj", false)
		if State.Notify then
			State.Notify("Hive", `Auto RJ matched {tostring(HiveCells.GetBeeType(cell))} at ({col}, {row})`, { Type = "success" })
		end
		return false
	end

	local eggs = if type(cache.Eggs) == "table" then cache.Eggs else EMPTY_TABLE
	if (eggs.RoyalJelly or 0) <= 0 then
		if StateConfig["hive_buy_rj"] == true then
			local amt = if type(StateConfig["hive_rj_amount"]) == "number" then StateConfig["hive_rj_amount"] else 100
			return buy_shop_item(Shops.RoyalJellyShop, "RoyalJelly", amt, StateConfig["hive_buy_all"] == true)
		end
		return false
	end
	if move_to_hive() then
		pcall(Remotes.Event.ConstructHiveCellFromEgg, col, row, "RoyalJelly", 1)
		task.wait(0.3)
		return true
	end
	return false
end

local function StepMutations(cache)
	if StateConfig["hive_mutations"] ~= true then
		return false
	end
	local allowed_bees = StateConfig["hive_mutations_bee_types"]
	local eggs = if type(cache.Eggs) == "table" then cache.Eggs else EMPTY_TABLE
	local feed_type = if StateConfig["hive_feed_type"] == "Royal Jelly" then "RoyalJelly" else "Bitterberry"
	local feed_amt = if type(StateConfig["hive_feed_amount"]) == "number" then math.floor(StateConfig["hive_feed_amount"]) else 50

	if (eggs[feed_type] or 0) <= 0 then
		return false
	end

	-- Target either selected slot or any matching bee type in hive
	local target_c, target_r, target_cell = nil, nil, nil
	local matched_unmutated = false
	if type(allowed_bees) == "table" and next(allowed_bees) then
		HiveCells.ForEachCell(cache, function(c, r, cell)
			local bt = HiveCells.GetBeeType(cell)
			if bt and allowed_bees[bt] == true and not MatchesMutationTarget(cell) then
				target_c, target_r, target_cell = c, r, cell
				matched_unmutated = true
				return true
			end
			return false
		end)
	else
		local col, row = GetSelectedSlot()
		target_c, target_r, target_cell = col, row, GetCell(cache, col, row)
	end

	if not target_c or not target_r or not target_cell or (not matched_unmutated and MatchesMutationTarget(target_cell)) then
		Config.Set("hive_mutations", false)
		return false
	end

	if not move_to_hive() then
		return false
	end
	if StateConfig["hive_neonberry"] == true and (eggs.Neonberry or 0) > 0 and not HiveCells.HasTrait(target_cell, "Radioactive") then
		pcall(Remotes.Event.ConstructHiveCellFromEgg, target_c, target_r, "Neonberry", 1)
		task.wait(0.25)
	end
	local qty = math.min(eggs[feed_type] or 0, if feed_type == "RoyalJelly" then 1 else feed_amt)
	pcall(Remotes.Event.ConstructHiveCellFromEgg, target_c, target_r, feed_type, qty)
	task.wait(0.4)
	return true
end

local function StepLevelUpHive(cache)
	if StateConfig["hive_lvl_up"] ~= true then
		return false
	end
	if type(cache.Honeycomb) ~= "table" then
		return false
	end

	local target_lvl = if type(StateConfig["hive_target_lvl"]) == "number"
		then math.clamp(math.floor(StateConfig["hive_target_lvl"]), 2, 25)
		else 10

	local best_c, best_r, lowest_lvl = nil, nil, target_lvl
	HiveCells.ForEachCell(cache, function(c, r, cell)
		if HiveCells.GetBeeType(cell) and type(cell.Lvl) == "number" and cell.Lvl < lowest_lvl then
			lowest_lvl = cell.Lvl
			best_c = c
			best_r = r
		end
		return false
	end)

	if not best_c or not best_r then
		Config.Set("hive_lvl_up", false)
		if State.Notify then
			State.Notify("Hive", `All bees reached Level {target_lvl}!`, { Type = "success" })
		end
		return false
	end

	local eggs = if type(cache.Eggs) == "table" then cache.Eggs else EMPTY_TABLE
	local treats = eggs.Treat or 0
	if treats <= 0 and StateConfig["hive_buy_treats"] ~= true then
		return false
	end
	local ok_b, bond_needed = pcall(Remotes.Event.GetBondToLevel, best_c, best_r, "Treat")
	local treats_needed = if ok_b and type(bond_needed) == "number" and bond_needed > 0
		then math.max(1, math.ceil(bond_needed / 10))
		else 100

	if treats < math.min(treats_needed, 100) then
		if StateConfig["hive_buy_treats"] == true then
			return buy_shop_item(Shops.TreatShop, "Treat", treats_needed, StateConfig["hive_lvl_up_buy_all"] == true)
		end
		return false
	end

	if move_to_hive() then
		local feed = math.min(treats, treats_needed)
		pcall(Remotes.Event.ConstructHiveCellFromEgg, best_c, best_r, "Treat", feed)
		task.wait(0.4)
		return true
	end
	return false
end

return {
	GetSelectedSlot = GetSelectedSlot,
	GetCell = GetCell,
	MatchesRJTarget = MatchesRJTarget,
	MatchesMutationTarget = MatchesMutationTarget,
	StepGiftedBasic = StepGiftedBasic,
	StepAutoRJ = StepAutoRJ,
	StepMutations = StepMutations,
	StepLevelUpHive = StepLevelUpHive,
}
end

__ATLAS_MODS["@s/features/materials"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local GetBuffInfo = Remotes.GetBuffInfo






















local List = {
	{ Name = "Gumdrops", DefaultInterval = 2, Seconds = 2 },
	{ Name = "Stinger", DefaultInterval = 30, Seconds = 10 },
	{ Name = "Enzymes", DefaultInterval = 10 },
	{ Name = "Glue", DefaultInterval = 10 },
	{ Name = "Oil", DefaultInterval = 10 },
	{ Name = "Snowflake", DefaultInterval = 3, Seconds = 3 },
	{ Name = "Blue Extract", DefaultInterval = 10 },
	{ Name = "Red Extract", DefaultInterval = 10 },
	{ Name = "Jelly Beans", DefaultInterval = 1 },
	{ Name = "Cloud Vial", DefaultInterval = 3 },
	{ Name = "Tropical Drink", DefaultInterval = 10 },
	{ Name = "Purple Potion", DefaultInterval = 15 },
	{ Name = "Super Smoothie", DefaultInterval = 20 },
}

local function EggType(name)
	return (string.gsub(name, " ", ""))
end

local function ConfigPrefix(name)
	return "materials_" .. string.lower(EggType(name))
end

local materials = {}
local gumdrop_only = {}
local option_materials = {}
for i, material in List do
	local prefix = ConfigPrefix(material.Name)

	local entry = {
		Name = material.Name,
		EggType = EggType(material.Name),
		Seconds = if material.Seconds then 1 else 60,
		DefaultInterval = material.DefaultInterval,

		Enabled = prefix,
		Interval = prefix .. "_interval",
		UseAfterInterval = prefix .. "_after_interval",

		StarSaw = prefix .. "_star_saw",
		Pop = prefix .. "_pop",
		Scorch = prefix .. "_scorch",
		Gummy = prefix .. "_gummy",
	}
	materials[i] = entry
	if material.Name == "Gumdrops" then
		table.insert(gumdrop_only, entry)
		table.insert(option_materials, entry)
	elseif material.Name == "Stinger" or material.Name == "Enzymes" or material.Name == "Oil" then
		table.insert(option_materials, entry)
	end
end

local function has_item_buff(name)
	if name == "Cloud Vial" then
		return GetBuffInfo("Cloud Boost") ~= nil or GetBuffInfo("Cloud Boost+") ~= nil
	elseif name == "Snowflake" then
		return GetBuffInfo("Cool Breeze") ~= nil
	end

	return GetBuffInfo(name) ~= nil
end










local function Run(
	_context,
	options,
	cache,
	digital
)
	local data = cache or Remotes.Cache()
	local eggs = data.Eggs
	if not eggs then
		return true
	end
	local times = data.PlayerActiveTimes

	local use_config = StateConfig.materials and not (options and options.Skip)
	local active_list = if use_config then materials elseif options then option_materials else gumdrop_only
	local has_star_saw = data.Abilities and data.Abilities["Star Saw"] ~= nil

	local now = workspace:GetServerTimeNow()
	local pop, scorch, gummy

	for _, material in active_list do
		if (eggs[material.EggType] or 0) <= 0 then
			continue
		end

		local name = material.Name
		local last = times[name]

		local elapsed = if last then now - last else math.huge
		local use = false

		if name == "Gumdrops" and elapsed > 2.5 then
			use = (options and options.Gumdrops) or GetBuffInfo("Unlimited Gumdrops") ~= nil
		elseif name == "Stinger" and options then
			use = (options.Stingers and elapsed > 29) or (options.StarSaw and has_star_saw and elapsed > 10)
		elseif name == "Enzymes" and options then
			use = options.Enzymes and elapsed > 600
		elseif name == "Oil" and options then
			use = options.Oil and elapsed > 600
		end

		if not use and use_config and StateConfig[material.Enabled] then
			local saved = StateConfig[material.Interval]
			local interval = if type(saved) == "number" then saved else material.DefaultInterval

			local interval_seconds = interval * material.Seconds
			use = if StateConfig[material.UseAfterInterval] then elapsed >= interval_seconds else nil

			if not use then
				-- stylua: ignore
				local star_saw = name == "Stinger" and has_star_saw
					and StateConfig[material.StarSaw] == true

				local when_pop = StateConfig[material.Pop] == true
				local when_scorch = StateConfig[material.Scorch] == true
				local when_gummy = StateConfig[material.Gummy] == true

				if
					elapsed >= (if star_saw then 10 else interval_seconds)
					and (star_saw or when_pop or when_scorch or when_gummy)
				then
					if pop == nil then
						pop = GetBuffInfo("Pop Star Aura") ~= nil
						scorch = GetBuffInfo("Scorching Star Aura") ~= nil
						gummy = GetBuffInfo("Gummy Star Aura") ~= nil
					end

					if star_saw then
						use = pop or scorch or gummy
					elseif (when_pop and pop) or (when_scorch and scorch) or (when_gummy and gummy) then
						use = not has_item_buff(name)
					end
				end
			end
		end

		if use then
			local console = assert(State.Console)
			console.Log("Using material:", name)

			Remotes.Event.PlayerActivesCommand({ Name = name })
			times[name] = now
		end
	end

	return true
end

return {
	List = List,
	EggType = EggType,
	ConfigPrefix = ConfigPrefix,
	Run = Run,
}
end

__ATLAS_MODS["@s/features/memory_match"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Services = __ATLAS_REQUIRE("@s/services")
local WaitWhile = Services.WaitWhile

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local SecureCall = __ATLAS_REQUIRE("@s/remotes/secure_call")
local Mask = Services.ReplicatedStorage.Gui.MemoryMatchGui.MemoryMatchGuiTile

local map = {
	Basic = "Memory Match",
	BadgeGuild = "Mega Memory Match",
	Night = "Night Memory Match",
	["35Zone"] = "Extreme Memory Match",
	Winter = "Winter Memory Match",
}





local function get_matches(active_game)
	local slots = active_game.Grid.SlotArray
	local matched = active_game.MatchedTiles
	local revealed = active_game.RevealedTiles
	local slot_count = #slots
	local config = nil

	for i = 1, slot_count do
		if matched[i] then
			continue
		end

		local reward1 = revealed[i]
		if not reward1 then
			continue
		end

		if config == nil then
			local raw_cfg = StateConfig[`memorymatch_bl_{active_game.GameType.Name}`]
			assert(type(raw_cfg) == "table")
			config = raw_cfg
		end

		if (config)[reward1] then
			continue
		end

		local slot1 = slots[i]
		for i2 = i + 1, slot_count do
			if matched[i2] then
				continue
			end

			local reward2 = revealed[i2]
			if not reward2 then
				continue
			end

			if reward1 == reward2 then
				local slot2 = slots[i2]
				local matches = table.create(2)

				if slot1.Tile.Flipped then
					table.insert(matches, slot1)
				end
				if slot2.Tile.Flipped then
					table.insert(matches, slot2)
				end

				if #matches > 0 then
					return matches
				end
			end
		end
	end

	return nil
end

return function()
	local console = assert(State.Console)
	local active_game = debug.getupvalue(Remotes.MemoryMatchManager, 2)
	local grid = if active_game then active_game.Grid else nil

	if not active_game or not grid then
		console.Error("No active memory match game found")
		return false
	end

	console.Status(true, `Doing {map[active_game.GameType.Name]}: {active_game.Chances} chances remaining`)

	WaitWhile(function()
		return not Context.Cancelled and not grid.InputActive
	end, 4)

	if Context.Cancelled then
		return false
	end

	local num_tiles = active_game.NumTiles
	local slots = grid.SlotArray

	while not Context.Cancelled and active_game.Chances > 0 and grid.Alive do
		console.Status(true, `Doing {map[active_game.GameType.Name]}: {active_game.Chances} chances remaining`)
		local matches = get_matches(active_game)

		if matches then
			for _, slot in matches do
				local button = slot.Tile.Button

				if not button:IsA("ImageButton") then
					console.Error("Invalid slot button")
					return false
				end

				local conns = getconnections(button.Activated)
				for _, conn in conns do
					local fn = conn.Function
					if fn then
						SecureCall(fn, Mask)
					end
				end

				WaitWhile(function()
					return not Context.Cancelled and not grid.InputActive and not active_game.Finished
				end, 4)

				if Context.Cancelled then
					return false
				end

				task.wait(0.15)
			end
		else
			local matched = active_game.MatchedTiles
			local revealed = active_game.RevealedTiles
			local candidates = {}

			for idx = 1, num_tiles do
				if not matched[idx] and not revealed[idx] then
					table.insert(candidates, idx)
				end
			end

			if #candidates == 0 then
				for idx = 1, num_tiles do
					local s = slots[idx]
					if not matched[idx] and s and s.Tile.Flipped then
						table.insert(candidates, idx)
					end
				end
			end

			if #candidates == 0 then
				break
			end

			local index = candidates[math.random(#candidates)]
			local slot = slots[index]
			local button = slot.Tile.Button

			if not button:IsA("ImageButton") then
				console.Error("Invalid slot button")
				return false
			end

			local conns = getconnections(button.Activated)
			for _, conn in conns do
				local fn = conn.Function
				if fn then
					SecureCall(fn, Mask)
				end
			end

			WaitWhile(function()
				return not Context.Cancelled and not grid.InputActive and not active_game.Finished
			end, 4)

			if Context.Cancelled then
				return false
			end

			task.wait(0.15)
		end
	end

	if Context.Cancelled then
		return false
	end

	local rewards = {}
	local rewards_list = table.create(#active_game.MatchedTiles / 2)

	for i in active_game.MatchedTiles do
		local reward = active_game.RevealedTiles[i]
		rewards[reward] = true
	end

	for reward in rewards do
		table.insert(rewards_list, reward)
	end

	console.Status(true, `{map[active_game.GameType.Name]} Rewards: {table.concat(rewards_list, ", ")}`)
	return true
end
end

__ATLAS_MODS["@s/features/progression"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.Values
local GetUpdateEvent = Config.GetUpdateEvent
local State = __ATLAS_REQUIRE("@s/state")
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local HttpService = Services.HttpService
local Player = Services.LocalPlayer
local Shops = __ATLAS_REQUIRE("@s/movement/shops")
local Move = __ATLAS_REQUIRE("@s/movement").Move
local FormatNum = __ATLAS_REQUIRE("@s/utils/format").FormatNum











-- Default Blue Hive progression milestones (Categories & Shops verified against live BSS ItemPackages + shops.luau)
local DEFAULT_BLUE_ROUTE = {
	{ Name = "Porcelain Dipper", Shop = "Mountaintop", Category = "Collector", Honey = 150_000_000 },
	{ Name = "Porcelain Port-O-Hive", Shop = "Mountaintop", Category = "Accessory", Honey = 250_000_000 },
	{ Name = "Honeycomb Belt", Shop = "BadgeBearersGuild", Category = "Accessory", Honey = 75_000_000, Materials = { Enzymes = 50, Glue = 50, Oil = 25 } },
	{ Name = "Cobalt Guard", Shop = "BlueHQ", Category = "Accessory", Honey = 200_000_000, Materials = { BlueExtract = 100, Stinger = 100, Enzymes = 50, Glitter = 25 } },
	{ Name = "Crimson Guard", Shop = "RedHQ", Category = "Accessory", Honey = 200_000_000, Materials = { RedExtract = 100, Stinger = 100, Oil = 50, Glitter = 25 } },
	{ Name = "Bubble Mask", Shop = "BlueHQ", Category = "Accessory", Honey = 100_000_000, Materials = { Blueberry = 500, BlueExtract = 25, Glitter = 15, Oil = 15 } },
	{ Name = "Petal Wand", Shop = "Petal Shop", Category = "Collector", Honey = 1_500_000_000, Materials = { SpiritPetal = 1, StarJelly = 10, Glitter = 25, Enzymes = 75 } },
	{ Name = "Diamond Mask", Shop = "DiamondMaskShop", Category = "Accessory", Honey = 5_000_000_000, Materials = { BlueExtract = 250, Oil = 150, Glitter = 100, Diamond = 5 } },
	{ Name = "Coconut Canister", Shop = "CoconutShop", Category = "Accessory", Honey = 25_000_000_000, Materials = { TropicalDrink = 150, Coconut = 250, RedExtract = 150, BlueExtract = 150, RefreshingVial = 2 } },
	{ Name = "Coconut Clogs", Shop = "CoconutShop", Category = "Accessory", Honey = 10_000_000_000, Materials = { Coconut = 150, TropicalDrink = 50, Glue = 100, Oil = 100 } },
	{ Name = "Gummy Boots", Shop = "GummyBearShop", Category = "Accessory", Honey = 100_000_000_000, Materials = { Glue = 999, Glitter = 250, RedExtract = 250, BlueExtract = 250 } },
	{ Name = "Tide Popper", Shop = "BlueHQ", Category = "Collector", Honey = 2_500_000_000_000, Materials = { BlueExtract = 1500, Stinger = 150, TropicalDrink = 150, SwirledWax = 75, SuperSmoothie = 50 } },
}

local SHOP_ALIASES = {
	AceShop = "BadgeBearersGuild",
	["Ace Shop"] = "BadgeBearersGuild",
	MountainTop = "Mountaintop",
	["Mountain Top"] = "Mountaintop",
	["Blue HQ"] = "BlueHQ",
	["Red HQ"] = "RedHQ",
}

local EQUIPPABLE_CATEGORIES = {
	Accessory = true,
	Backpack = true,
	Collector = true,
	Parachute = true,
}

local RETRY_BACKOFF = 60
local EMPTY_TABLE = {}
local active_route = table.clone(DEFAULT_BLUE_ROUTE)
local failed_until = {}

local function get_item_packages()
	local rs = Services.ReplicatedStorage
	if not rs then
		return nil
	end
	local obj = if type(rs.FindFirstChild) == "function"
		then rs:FindFirstChild("ItemPackages")
		else (rs).ItemPackages
	if not obj then
		return nil
	end
	if type(obj) == "table" and type(obj.PlayerHas) == "function" then
		return obj
	end
	local ok, mod = pcall(require, obj)
	return if ok and type(mod) == "table" then mod else nil
end

local function make_pack(step)
	local pack = {
		Category = step.Category,
		Type = step.Name,
	}
	if step.Category == "Eggs" or step.Category == "HiveSlot" then
		pack.Amount = step.Amount or 1
	end
	return pack
end

local function resolve_shop_pos(shop_name)
	if type(shop_name) == "string" then
		local direct = (Shops)[shop_name]
		if direct then
			return direct
		end
		local alias = SHOP_ALIASES[shop_name]
		if alias and (Shops)[alias] then
			return (Shops)[alias]
		end
	end
	return Shops.Mountaintop
end

local function count_hive_slots(cache)
	if type(cache) ~= "table" then
		return 25
	end
	if type(cache.UnlockedCells) == "number" and cache.UnlockedCells > 0 then
		return cache.UnlockedCells
	end
	if type(cache.Honeycomb) ~= "table" then
		return 25
	end
	local n = 0
	for _, col in cache.Honeycomb do
		if type(col) == "table" then
			for _ in col do
				n += 1
			end
		end
	end
	return if n > 0 then n else 25
end

local function list_contains(tbl, name)
	if type(tbl) ~= "table" then
		return false
	end
	if tbl[name] == true then
		return true
	end
	for _, v in ipairs(tbl) do
		if v == name then
			return true
		end
	end
	return false
end

local function has_owned(cache, step, ip_override)
	if type(cache) ~= "table" then
		return false
	end
	if step.Category == "HiveSlot" then
		local target_slots = step.TargetSlots or 50
		return count_hive_slots(cache) >= target_slots
	end

	local ip = if ip_override ~= nil then ip_override else get_item_packages()
	local pack = make_pack(step)
	if ip and type(ip.PlayerHas) == "function" then
		local ok, owned = pcall(ip.PlayerHas, pack, cache)
		if ok and owned == true then
			return true
		end
		if step.Category == "Accessory" and step.Name == "Porcelain Port-O-Hive" then
			local ok_b, owned_b = pcall(ip.PlayerHas, { Category = "Backpack", Type = step.Name }, cache)
			if ok_b and owned_b == true then
				return true
			end
		end
	end

	return list_contains(cache.Accessories, step.Name)
		or list_contains(cache.OwnedAccessories, step.Name)
		or list_contains(cache.Backpacks, step.Name)
		or list_contains(cache.Collectors, step.Name)
		or list_contains(cache.OwnedCollectors, step.Name)
end

local function append_cost_missing(cost, honey, eggs, missing)
	if type(cost) ~= "table" then
		return false
	end
	if type(cost.Category) == "string" then
		if cost.Category == "Honey" and type(cost.Amount) == "number" then
			if honey < cost.Amount then
				table.insert(missing, `Honey: {FormatNum(cost.Amount - honey)}`)
			end
			return true
		elseif cost.Category == "Eggs" and type(cost.Type) == "string" and type(cost.Amount) == "number" then
			local have = eggs[cost.Type] or 0
			if have < cost.Amount then
				table.insert(missing, `{cost.Type}: {have}/{cost.Amount}`)
			end
			return true
		end
		return false
	end

	local parsed_any = false
	for _, entry in ipairs(cost) do
		if append_cost_missing(entry, honey, eggs, missing) then
			parsed_any = true
		end
	end
	return parsed_any
end

local function check_prerequisites(cache, step, ip)
	if not ip then
		return nil
	end
	local pack = make_pack(step)
	if type(ip.CanPurchase) == "function" then
		local ok, can = pcall(ip.CanPurchase, pack, cache)
		if ok and can == false then
			return "Prerequisite unmet"
		end
	end
	if type(ip.CheckRequirements) == "function" then
		local ok, req_ok = pcall(ip.CheckRequirements, pack, cache)
		if ok and req_ok == false then
			return "Requirements unmet"
		end
	end
	if type(ip.PurchaseRequirements) == "function" then
		local ok, req_text = pcall(ip.PurchaseRequirements, pack, cache)
		if ok and type(req_text) == "string" and req_text ~= "" then
			return req_text
		end
	end
	return nil
end

local function EvaluateNextStep(cache)
	local slots = count_hive_slots(cache)
	local next_slot = math.min(50, slots + 1)
	local honey = if Player and Player.CoreStats and Player.CoreStats.Honey then Player.CoreStats.Honey.Value else 0
	local eggs = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else EMPTY_TABLE
	local ip = get_item_packages()

	for _, step in active_route do
		if has_owned(cache, step, ip) then
			continue
		end

		local missing = {}
		local used_live_cost = false
		if ip and type(ip.GetCost) == "function" then
			local ok, live_cost = pcall(ip.GetCost, make_pack(step), cache)
			if ok and live_cost ~= nil then
				used_live_cost = append_cost_missing(live_cost, honey, eggs, missing)
			end
		end

		if not used_live_cost then
			if honey < step.Honey then
				table.insert(missing, `Honey: {FormatNum(step.Honey - honey)}`)
			end
			if type(step.Materials) == "table" then
				for mat, need in step.Materials do
					local have = eggs[mat] or 0
					if have < need then
						table.insert(missing, `{mat}: {have}/{need}`)
					end
				end
			end
		end

		local prereq = check_prerequisites(cache, step, ip)
		if prereq then
			table.insert(missing, prereq)
		end

		return step, missing, next_slot
	end
	return nil, {}, next_slot
end

local function update_labels(step, missing, next_slot, extra_note)
	local upd_slot = GetUpdateEvent("prog_next_slot")
	local upd_item = GetUpdateEvent("prog_next_item")
	local upd_reqs = GetUpdateEvent("prog_reqs")
	if upd_slot then
		upd_slot(`Next hive slot: {next_slot}`)
	end
	if upd_item then
		upd_item(`Next item: {if step then step.Name else "Complete!"}`)
	end
	if upd_reqs then
		local req_txt = if extra_note
			then extra_note
			elseif not step then "All steps owned"
			elseif #missing == 0 then "Ready to purchase!"
			else table.concat(missing, ", ")
		upd_reqs(`Requirements: {req_txt}`)
	end
end

local function RefreshLabels(cache)
	local step, missing, next_slot = EvaluateNextStep(cache)
	update_labels(step, missing, next_slot)
end

local function ClearBackoff()
	table.clear(failed_until)
end

local function ImportRoute(raw)
	if type(raw) ~= "string" or raw == "" then
		return false, "Empty route JSON"
	end
	local ok, parsed = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(parsed) ~= "table" or #parsed == 0 then
		return false, "Invalid route JSON array"
	end
	local validated = {}
	for _, entry in parsed do
		if type(entry) ~= "table" or type(entry.Name) ~= "string" or type(entry.Honey) ~= "number" then
			return false, "Each route step needs string Name and number Honey"
		end
		table.insert(validated, {
			Name = entry.Name,
			Shop = if type(entry.Shop) == "string" then entry.Shop else "Mountaintop",
			Category = if type(entry.Category) == "string" then entry.Category else "Accessory",
			Honey = entry.Honey,
			Amount = if type(entry.Amount) == "number" then entry.Amount else nil,
			TargetSlots = if type(entry.TargetSlots) == "number" then entry.TargetSlots else nil,
			Materials = if type(entry.Materials) == "table" then entry.Materials else nil,
		})
	end
	active_route = validated
	ClearBackoff()
	return true, `Loaded {#validated} progression step(s)`
end

local function ExportRoute()
	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, active_route)
	return if ok and type(encoded) == "string" then encoded else "[]"
end

local function ResetRoute()
	active_route = table.clone(DEFAULT_BLUE_ROUTE)
	ClearBackoff()
end

local function TryStepProgression(cache)
	if StateConfig["prog"] ~= true then
		return false
	end
	local step, missing, next_slot = EvaluateNextStep(cache)
	if not step or #missing > 0 then
		update_labels(step, missing, next_slot)
		return false
	end

	local now = os.clock()
	local retry_at = failed_until[step.Name]
	if retry_at and retry_at > now then
		update_labels(step, missing, next_slot, `Purchase backoff ({math.ceil(retry_at - now)}s)`)
		return false
	end

	update_labels(step, missing, next_slot)
	local shop_pos = resolve_shop_pos(step.Shop)
	if State.Console then
		State.Console.Status(true, `Auto Progression: Buying {step.Name}`)
	end
	if not Move(shop_pos, step.Name) then
		failed_until[step.Name] = os.clock() + 15
		return false
	end

	task.wait(0.25)
	local pack = make_pack(step)
	local ok_buy, buy_res = pcall(Remotes.Event.ItemPackageEvent, "Purchase", pack)
	task.wait(0.6)

	local ok_ref, refreshed = pcall(Remotes.Cache)
	local post_cache = if ok_ref and type(refreshed) == "table" then refreshed else cache
	local confirmed = (ok_buy and buy_res == true) or has_owned(post_cache, step)

	if confirmed then
		failed_until[step.Name] = nil
		if EQUIPPABLE_CATEGORIES[step.Category] then
			pcall(Remotes.Event.ItemPackageEvent, "Equip", pack)
			task.wait(0.25)
		end
		if State.Console then
			State.Console.Log(`Auto Progression: Purchased {step.Name}`)
		end
		RefreshLabels(post_cache)
		return true
	end

	failed_until[step.Name] = os.clock() + RETRY_BACKOFF
	if State.Console then
		State.Console.Warn(`Auto Progression: Purchase rejected for {step.Name}; backing off {RETRY_BACKOFF}s`)
	end
	update_labels(step, missing, next_slot, `Purchase rejected (retry in {RETRY_BACKOFF}s)`)
	return false
end

return {
	DefaultBlueRoute = DEFAULT_BLUE_ROUTE,
	HasOwned = has_owned,
	ResolveShopPos = resolve_shop_pos,
	EvaluateNextStep = EvaluateNextStep,
	RefreshLabels = RefreshLabels,
	ClearBackoff = ClearBackoff,
	ImportRoute = ImportRoute,
	ExportRoute = ExportRoute,
	ResetRoute = ResetRoute,
	TryStepProgression = TryStepProgression,
}
end

__ATLAS_MODS["@s/features/quests"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local FieldNames = __ATLAS_REQUIRE("@s/movement/field").FieldNames
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items

local SecureCall = __ATLAS_REQUIRE("@s/remotes/secure_call")
local ReplicatedStorage = __ATLAS_REQUIRE("@s/services").ReplicatedStorage

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Cache = Remotes.Cache





























local StateQuests = {
	List = {},
	Priority = {},
	Planters = {},
	Puffshrooms = {},
}

local NPC_ENABLED_CHECKS = {
	["Mother Bear"] = function() return StateConfig.quest_motherbear end,
	["Panda Bear"] = function() return StateConfig.quest_pandabear end,
	["Science Bear"] = function() return StateConfig.quest_sciencebear end,
	["Dapper Bear"] = function() return StateConfig.quest_dapperbear end,
	["Onett"] = function() return StateConfig.quest_onett end,
	["Spirit Bear"] = function() return StateConfig.quest_spiritbear end,
	["Brown Bear"] = function() return StateConfig.quest_brownbear end,
	["Bucko Bee"] = function() return StateConfig.quest_buckobee end,
	["Riley Bee"] = function() return StateConfig.quest_rileybee end,
	["Honey Bee"] = function() return StateConfig.quest_honeybee end,
	["Polar Bear"] = function() return StateConfig.quest_polarbear end,
}

local function npc_enabled(npc, repeatable)
	if npc == "Black Bear" then
		return if repeatable then StateConfig.quest_blackbear2 else StateConfig.quest_blackbear
	end
	local check = NPC_ENABLED_CHECKS[npc]
	if check then
		return check()
	end
	return string.find(npc, "Gummy Bear", 1, true) and StateConfig.quest_gummybear
		or string.find(npc, "Bee Bear", 1, true) and StateConfig.quest_beebear
end

local function get_quest_type(task_info)
	if task_info.Type == "Collect Pollen" then
		if task_info.Zone == "Ant Field" then
			return StateConfig.quest_ants and "Ant" or nil
		else
			return if StateConfig.quest_pollen then "Farm" else nil
		end
	elseif task_info.Type == "Collect Goo" then
		if task_info.Zone == "Ant Field" then
			return StateConfig.quest_ants and "Ant" or nil
		else
			return if StateConfig.quest_goo then "Goo" else nil
		end
	elseif task_info.Type == "Defeat Monsters" then
		if string.find(task_info.MonsterType, "Ant", 1, true) then
			return StateConfig.quest_ants and "Ant" or nil
		else
			return if StateConfig.quest_mobs then "Mob" else nil
		end
	elseif task_info.Type == "Collect Tokens" then
		if StateConfig.quest_duped_tokens and task_info.Tag == "Duped Ability" then
			return "Duped"
		elseif StateConfig.quest_rage_tokens and task_info.Tag == "Rage" then
			return "Rage"
		elseif StateConfig.quest_planters and string.find(task_info.Tag, "Planter", 1, true) then
			return "Planter Tokens"
		end
	elseif task_info.Type == "Use Toy" then
		return if StateConfig.quest_toys then "Toy" else nil
	elseif task_info.Type == "Match Pairs" then
		return if StateConfig.quest_memory_match then "Match" else nil
	elseif task_info.Type == "Donate To Wind Shrine" then
		return if StateConfig.quest_windshrine then "Donate" else nil
	elseif task_info.Type == "Craft Ingredients" then
		return if StateConfig.quest_craft then "Craft" else nil
	elseif task_info.Type == "Share Jelly Beans" then
		return if StateConfig.quest_share_beans then "Share" else nil
	elseif task_info.Type == "Defeat Puffshrooms" then
		return if StateConfig.quest_puffs then "Puffshrooms" else nil
	elseif task_info.Type == "Have Total" then
		local tag = task_info.Tag
		if StateConfig.quest_near_blooms and type(tag) == "table" and tag[1] == "Petals" then
			return "Blooms"
		end
	elseif task_info.Type == "Use Items" then
		if task_info.Item == "RoyalJelly" then
			return if StateConfig.quest_rj then "RJ" else nil
		else
			return if (StateConfig.quest_items or StateConfig.quest_feed_bees) then "Items" else nil
		end
	elseif task_info.Type == "Have Bees" then
		return if StateConfig.quest_level_bees and task_info.Level then "Level" else nil
	elseif task_info.Type == "Collect Items" then
		return if StateConfig.quest_planters and task_info.Source == "Planter" then "Planter Items" else nil
	elseif task_info.Type == "Collect Nectar" then
		return if StateConfig.quest_planters and task_info.NectarType then "Planter Nectar" else nil
	end

	return nil
end

local function Refresh(cache, prefetched_progress)
	local data = cache or Cache()
	local list, priority = StateQuests.List, StateQuests.Priority
	local planters, puffshrooms = StateQuests.Planters, StateQuests.Puffshrooms

	table.clear(list)
	table.clear(priority)
	table.clear(planters)
	table.clear(puffshrooms)

	for _, v in data.Quests.Active do
		local quest_data = Remotes.QuestData[v.Name]

		if
			quest_data
			and quest_data.NPC
			and not quest_data.Hidden
			and (StateConfig.quest_xmas and quest_data.Theme == "Xmas" or quest_data.Theme ~= "Xmas")
			and npc_enabled(quest_data.NPC, quest_data.Repeatable)
		then
			local tasks = quest_data.Tasks
			local cached_prog = if prefetched_progress then prefetched_progress[v.Name] else nil
			local progress = if cached_prog ~= nil
				then cached_prog
				else Remotes.QuestProgress(tasks, data, v.StartValues, quest_data.Name)

			if type(tasks) == "function" then
				tasks = SecureCall(tasks, ReplicatedStorage.Quests, data)
			end

			if type(tasks) == "table" then
				local raw_display_name = quest_data.DisplayName
				local display_name_resolved = not raw_display_name or type(raw_display_name) == "string"
				local resolved_display_name = if type(raw_display_name) == "string" then raw_display_name else nil
				local display_name_invalid = false

				for i, task_prog in progress do
					if task_prog[1] >= 1 then
						continue
					end

					local task_info = tasks[i]
					local quest_type = get_quest_type(task_info)

					if not quest_type then
						continue
					end

					-- Cheap pre-checks before expensive SecureCall(Description/DisplayName) & table allocations
					local is_tool_task = false
					local farm_is_zone = false
					local farm_color = nil
					local farm_amount = nil
					local duped_field = nil
					local bloom_field = nil
					local bloom_color = nil

					if quest_type == "Farm" or quest_type == "Goo" then
						if StateConfig.quest_tools and task_info.Tag then
							local collector = Remotes.Collectors[task_info.Tag]
							if not collector or collector.Restricted then
								continue
							end
							is_tool_task = true
						else
							farm_is_zone = task_info.Zone ~= nil and FieldNames[task_info.Zone] ~= nil
							farm_color = task_info.Color
							if not farm_is_zone and not farm_color then
								continue
							end
							local amount = task_info.Amount
							if type(amount) == "function" then
								amount = SecureCall(amount, ReplicatedStorage.Quests, data)
							end
							if type(amount) ~= "number" then
								continue
							end
							farm_amount = amount
						end
					elseif quest_type == "Duped" then
						duped_field = Items.CorruptedField
						if not duped_field then
							continue
						end
					elseif quest_type == "Blooms" then
						local field = if (task_info.Tag[3] == "InByColor" or task_info.Tag[3] == "In")
							then task_info.Tag[4]
							else nil
						local color = if field then task_info.Tag[5] else task_info.Tag[3]
						if field and FieldNames[field] then
							bloom_field = field
						elseif not field and color then
							bloom_color = color
						else
							continue
						end
					elseif quest_type == "Items" and not StateConfig.quest_feed_bees then
						continue
					end

					local description = task_info.Description
					if type(description) ~= "string" then
						description = SecureCall(description, ReplicatedStorage.Gui.QuestMenu.QuestMenuData, data)
					end
					if type(description) ~= "string" then
						continue
					end

					if quest_type == "Items" and not string.find(description, "Feed", 1, true) then
						continue
					end

					if not display_name_resolved then
						display_name_resolved = true
						local dn = SecureCall(raw_display_name, ReplicatedStorage.Gui.QuestMenu.QuestMenuData, data)
						if type(dn) == "string" then
							resolved_display_name = dn
						else
							display_name_invalid = true
						end
					end
					if display_name_invalid then
						break
					end

					local ratio = if type(task_prog) == "table" and type(task_prog[1]) == "number"
						then math.clamp(task_prog[1], 0, 1)
						else 0
					local quest = {
						Type = quest_type,
						Title = resolved_display_name or quest_data.Name,
						Description = description,
						Theme = quest_data.Theme,
						NPC = quest_data.NPC,
						ProgressRatio = ratio,
					}

					if quest_type == "Farm" or quest_type == "Goo" then
						if is_tool_task then
							quest.Type = "Tool"
							quest.Tool = task_info.Tag
							table.insert(priority, quest)
							continue
						end

						quest.Amount = farm_amount
						quest.NPC = quest_data.NPC

						if farm_is_zone then
							quest.Type2 = "Field"
							quest.Field = task_info.Zone
						elseif farm_color then
							quest.Type2 = "Color"
							quest.Color = farm_color
						end

						table.insert(list, quest)
					elseif quest_type == "Duped" then
						quest.NPC = quest_data.NPC
						quest.Field = duped_field
						table.insert(list, quest)
					elseif quest_type == "Blooms" then
						if bloom_field then
							quest.Field = bloom_field
							quest.NPC = quest_data.NPC
							table.insert(list, quest)
						elseif bloom_color then
							quest.Color = bloom_color
							quest.NPC = quest_data.NPC
							table.insert(list, quest)
						end
					elseif quest_type == "Items" then
						quest.Type = "Feed"
						quest.Item = task_info.Item
						quest.Progress = task_prog
						table.insert(priority, quest)
					elseif
						quest_type == "Craft"
						or quest_type == "Share"
						or quest_type == "RJ"
						or quest_type == "Donate"
					then
						quest.Item = task_info.Item or (task_info).Recipe
						quest.Progress = task_prog
						table.insert(priority, quest)
					elseif quest_type == "Puffshrooms" then
						quest.Field = task_info.Zone
						table.insert(puffshrooms, quest)
					elseif quest_type == "Ant" or quest_type == "Rage" or quest_type == "Match" then
						table.insert(priority, quest)
					elseif quest_type == "Mob" then
						quest.MonsterType = task_info.MonsterType
						table.insert(priority, quest)
					elseif quest_type == "Toy" then
						quest.Toy = task_info.Toy
						table.insert(priority, quest)
					elseif quest_type == "Planter Tokens" then
						local field, count = string.gsub(task_info.Tag, "Planter In ", "")
						if FieldNames[field] then
							quest.Field = field
						elseif count == 0 then
							quest.Planter = task_info.Tag
						end

						if quest.Field or quest.Planter then
							table.insert(planters, quest)
						end
					elseif quest_type == "Planter Items" then
						quest.Item = task_info.Item
						table.insert(planters, quest)
					elseif quest_type == "Planter Nectar" then
						quest.NectarType = task_info.NectarType
						quest.Progress = task_prog
						table.insert(planters, quest)
					end
				end
			end
		end
	end
end

return {
	State = StateQuests,
	Refresh = Refresh,
}
end

__ATLAS_MODS["@s/features/rbc"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.Values
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Field = __ATLAS_REQUIRE("@s/movement/field")
local Shops = __ATLAS_REQUIRE("@s/movement/shops")
local Move = __ATLAS_REQUIRE("@s/movement").Move
local Equip = __ATLAS_REQUIRE("@s/features/equipment").Equip
local Stickers = __ATLAS_REQUIRE("@s/features/stickers")
local HiveCells = __ATLAS_REQUIRE("@s/utils/hive_cells")










local LiveState = {
	Phase = "Idle",
	BeeOptions = nil,
	UpgradeOptions = nil,
	QuestOptions = nil,
	MaxQuestRerolls = 0,
	LastDialogStart = 0,
}

local function ResetLiveState()
	LiveState.Phase = "Idle"
	LiveState.BeeOptions = nil
	LiveState.UpgradeOptions = nil
	LiveState.QuestOptions = nil
	LiveState.MaxQuestRerolls = 0
end

-- Real BSS Cog-granting upgrades verified in ReplicatedStorage/RBCUpgrades.luau
local COG_UPGRADES = {
	Botnet = true,
	Credit = true,
	Outsource = true,
	Crypto = true,
	Subscribe = true,
	beeBay = true,
	NFT = true,
}

local PRESET_DEFAULTS = {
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

local DRIVE_KEY_MAP = {
	Blue = "BlueDrive",
	Red = "RedDrive",
	White = "WhiteDrive",
	Glitched = "GlitchedDrive",
}

local COLOR_DEFAULT_FIELDS = {
	Blue = "Pine Tree Forest",
	Red = "Pepper Patch",
	White = "Spider Field",
}

local BEE_BONUS_SCORE = {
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

local EMPTY_TABLE = {}

local last_pass_buy = 0

local function ApplyPreset(preset_name)
	local spec = PRESET_DEFAULTS[preset_name]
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

local function GetActiveChallenge(cache)
	if type(cache) ~= "table" or type(cache.RoboChallenges) ~= "table" then
		return nil
	end
	return cache.RoboChallenges.ActiveChallenge
end

local function GetPlayerCogs(cache, active)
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
local function resolve_bee_option_name(opt, cache)
	if type(opt) == "table" then
		if type(opt[1]) == "number" and type(opt[2]) == "number" then
			local cell = HiveCells.GetCell(cache, opt[1], opt[2])
			local bt = HiveCells.GetBeeType(cell)
			return bt or "", HiveCells.HasTrait(cell, "Gifted")
		end
		local name = tostring(opt.Type or opt.Bee or opt.Name or "")
		return name, opt.Gifted == true
	end
	return tostring(opt), false
end

local function PickBestBeeIndex(options, rerolls_used, cache)
	if type(options) ~= "table" or #options == 0 then
		return nil, false
	end
	local prio_map = StateConfig["rbc_bee_priority"]
	local want_digital = StateConfig["rbc_reroll_bees"] == true
	local max_rerolls = if type(StateConfig["rbc_reroll_bees_max"]) == "number" then StateConfig["rbc_reroll_bees_max"] else 2

	local has_digital = false
	local best_idx = 1
	local best_score = -math.huge

	for i, opt in options do
		local name, gifted = resolve_bee_option_name(opt, cache)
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
		local bonus = BEE_BONUS_SCORE[name]
		if bonus then
			score += bonus
		end
		if score > best_score then
			best_score = score
			best_idx = i
		end
	end

	if want_digital and not has_digital and rerolls_used < max_rerolls then
		return nil, true
	end
	return best_idx, false
end

-- Inspects real BSS QuestOption ({ Tasks = { ... }, Reward = number }) and simplified fixtures
local function inspect_quest_option(q)
	if type(q) ~= "table" then
		return "", 10, false
	end
	local cogs = if type(q.Reward) == "number"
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

local function PickBestQuestIndex(options, round, quest_rerolls, max_rerolls)
	if type(options) ~= "table" or #options == 0 then
		return nil, false
	end
	local preset = if type(StateConfig["rbc_preset"]) == "string" then StateConfig["rbc_preset"] else "Red"
	local highest_cog = StateConfig["rbc_highest_cog"] == true
	local allow_convert = StateConfig["rbc_cog_convert"] == true
	local cog_max_round = if type(StateConfig["rbc_cog_max_round"]) == "number" then StateConfig["rbc_cog_max_round"] else 9
	local reroll_color = StateConfig["rbc_reroll_quests"] == true
	local reroll_min = if type(StateConfig["rbc_reroll_quests_min"]) == "number" then StateConfig["rbc_reroll_quests_min"] else 10

	local best_idx = 1
	local best_score = -math.huge
	local matched_hive_color = false

	for i, q in options do
		local score = 0
		local color, cogs, is_convert = inspect_quest_option(q)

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

	local can_reroll = max_rerolls == nil or (quest_rerolls or 0) < max_rerolls
	if reroll_color and round >= reroll_min and not matched_hive_color and can_reroll then
		return nil, true
	end
	return best_idx, false
end

local function PickUpgradeIndex(options, cogs)
	if type(options) ~= "table" or #options == 0 then
		return nil
	end
	local buy_cog = StateConfig["rbc_cog_upgrades"] == true
	local buy_custom = StateConfig["rbc_upgrades"] == true
	local custom_map = StateConfig["rbc_custom_upgrades"]

	for i, upg in options do
		-- Real BSS marks already-purchased upgrade slots as the string "None"
		if upg == "None" or type(upg) ~= "table" then
			continue
		end
		local name = tostring(upg[1] or upg.Name or "")
		local cost = if type(upg[2]) == "number" then upg[2] elseif type(upg.Cost) == "number" then upg.Cost else 999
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

local function ResolveRBCField(color)
	local c = color or (if type(StateConfig["rbc_preset"]) == "string" then StateConfig["rbc_preset"] else "Red")
	local chosen = nil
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

local function ApplyRoundEquipment(round, color)
	local c = color or (if type(StateConfig["rbc_preset"]) == "string" then StateConfig["rbc_preset"] else "Red")
	if StateConfig["rbc_mask"] == true then
		local min_r = if type(StateConfig["rbc_mask_min_round"]) == "number" then StateConfig["rbc_mask_min_round"] else 5
		if round >= min_r then
			local mask = if c == "Blue"
				then StateConfig["rbc_blue_mask"]
				elseif c == "Red" then StateConfig["rbc_red_mask"]
				else StateConfig["rbc_white_mask"]
			if type(mask) == "string" then
				pcall(Equip, mask)
			end
		end
	end
	if StateConfig["rbc_tool"] == true then
		local min_r = if type(StateConfig["rbc_tool_min_round"]) == "number" then StateConfig["rbc_tool_min_round"] else 4
		if round >= min_r then
			local tool = if c == "Blue"
				then StateConfig["rbc_blue_tool"]
				elseif c == "Red" then StateConfig["rbc_red_tool"]
				else StateConfig["rbc_white_tool"]
			if type(tool) == "string" then
				pcall(Equip, tool)
			end
		end
	end
end

local function TryBuyDrivesAndPass(cache)
	local want_pass = StateConfig["rbc_buy_pass"] == true
	local buy_drives = StateConfig["rbc_buy_drives"]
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

	local eggs = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else EMPTY_TABLE

	if want_pass and (eggs.RoboPass or 0) <= 0 then
		local now = os.clock()
		local cd_mins = if type(StateConfig["rbc_pass_cooldown"]) == "number" then StateConfig["rbc_pass_cooldown"] else 0
		if (now - last_pass_buy) >= (cd_mins * 60) then
			last_pass_buy = now
			if Move(Shops.DigitalBeeShop, "Buy Robo Pass") then
				pcall(Remotes.Event.ItemPackageEvent, "Purchase", { Category = "Eggs", Type = "RoboPass", Amount = 1 })
				task.wait(0.4)
				return true
			end
		end
	end

	if has_drive_cfg then
		for color_name, enabled in buy_drives do
			if enabled == true then
				local dkey = DRIVE_KEY_MAP[color_name]
				if dkey and (eggs[dkey] or 0) < 5 then
					if Move(Shops.DigitalBeeShop, `Buy {color_name} Drive`) then
						pcall(Remotes.Event.ItemPackageEvent, "Purchase", { Category = "Eggs", Type = dkey, Amount = 1 })
						task.wait(0.35)
						return true
					end
				end
			end
		end
	end
	return false
end

local function ApplyRoundBoosts(cache, round)
	if StateConfig["rbc_stacker"] == true then
		local min_r = if type(StateConfig["rbc_stacker_round"]) == "number" then StateConfig["rbc_stacker_round"] else 20
		if round >= min_r then
			Stickers.TryStickerStack(cache, true)
		end
	end
	if StateConfig["rbc_boosters"] == true then
		local min_r = if type(StateConfig["rbc_boosters_round"]) == "number" then StateConfig["rbc_boosters_round"] else 20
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
		local mats = StateConfig["rbc_materials_list"]
		if type(mats) == "table" then
			for mat_name, on in mats do
				if on == true and not Remotes.GetBuffInfo(mat_name) then
					pcall(Remotes.Event.PlayerActivesCommand, { Name = mat_name })
				end
			end
		end
	end
end

local function ShouldSuppressOutsideRBC(kind, in_rbc)
	if in_rbc then
		return false
	end
	if kind == "boosters" then
		return StateConfig["rbc_booster_srbc"] == true
	end
	return StateConfig["rbc_stacker_rbc"] == true
end

local function CheckHomepageReady(cache, round)
	if StateConfig["rbc_homepage"] ~= true then
		return false
	end
	local min_lvl = if type(StateConfig["rbc_homepage_min"]) == "number" then StateConfig["rbc_homepage_min"] else 1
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
end

__ATLAS_MODS["@s/features/stickers"] = function()
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values
local State = __ATLAS_REQUIRE("@s/state")
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local Move = __ATLAS_REQUIRE("@s/movement").Move

local CONDENSER_MIN_SEC = 43200 -- 12 hours verified in LocalNectarCondenser/init.luau
local PRINTER_COOLDOWN = 3600

local EGG_DISPLAY_TO_KEY = {
	["Basic Egg"] = "Basic",
	["Silver Egg"] = "Silver",
	["Gold Egg"] = "Gold",
	["Diamond Egg"] = "Diamond",
	["Mythic Egg"] = "Mythic",
	["Star Egg"] = "Star",
	["Gifted Silver Egg"] = "GiftedSilver",
	["Gifted Gold Egg"] = "GiftedGold",
	["Gifted Diamond Egg"] = "GiftedDiamond",
	["Gifted Mythic Egg"] = "GiftedMythic",
}

local NECTAR_BUFF_NAMES = {
	Comforting = "Comforting Nectar",
	Motivating = "Motivating Nectar",
	Satisfying = "Satisfying Nectar",
	Refreshing = "Refreshing Nectar",
	Invigorating = "Invigorating Nectar",
}

local function has_any_true(tbl)
	if type(tbl) ~= "table" then
		return false
	end
	for _, v in tbl do
		if v == true then
			return true
		end
	end
	return false
end

local function get_child(parent, name)
	if not parent then
		return nil
	end
	if type(parent.FindFirstChild) == "function" then
		return parent:FindFirstChild(name)
	elseif type(parent) == "table" then
		return parent[name]
	end
	return nil
end

local function get_sticker_stack_module()
	local inst = get_child(Services.ReplicatedStorage, "StickerStack")
	if not inst then
		return nil
	end
	local ok, mod = pcall(require, inst)
	return if ok and type(mod) == "table" then mod else nil
end

local function get_sticker_file_module()
	local dir = get_child(Services.ReplicatedStorage, "Stickers")
	local inst = get_child(dir, "StickerFile")
	if not inst then
		return nil
	end
	local ok, mod = pcall(require, inst)
	return if ok and type(mod) == "table" then mod else nil
end

local function is_safe_discard_sticker(name)
	local def = if type(Remotes.StickerTypes) == "table" then (Remotes.StickerTypes)[name] else nil
	if type(def) == "table" then
		if def.CosmeticType ~= "Sticker" or def.Test or def.System then
			return false
		end
	end
	if string.find(name, "Star Sign", 1, true) or string.find(name, "Voucher", 1, true) then
		return false
	end
	return true
end

local function get_cosmetic_type(wrapped)
	if type(wrapped) == "table" and type(wrapped.GetCosmeticType) == "function" then
		local ok_c, ctype = pcall(wrapped.GetCosmeticType, wrapped)
		return if ok_c and type(ctype) == "string" then ctype else "Sticker"
	end
	return "Sticker"
end

local function resolve_sticker_name(raw_entry, sf_mod)
	if type(raw_entry) ~= "table" then
		return nil, nil
	end
	-- Real BSS StickerFile already wrapped (e.g. from StickerStack.GetDonatableStickerFiles)
	if type(raw_entry.GetTypeName) == "function" then
		local ok_n, name = pcall(raw_entry.GetTypeName, raw_entry)
		return raw_entry, if ok_n and type(name) == "string" then name else nil
	end
	-- Bit-packed NumBitsArray entry from cache.Stickers.Book -> wrap with Stickers.StickerFile.FromData
	if type(raw_entry[1]) == "number" then
		local mod = sf_mod or get_sticker_file_module()
		if mod and type(mod.FromData) == "function" then
			local ok_w, wrapped = pcall(mod.FromData, raw_entry)
			if ok_w and type(wrapped) == "table" and type(wrapped.GetTypeName) == "function" then
				local ok_n, name = pcall(wrapped.GetTypeName, wrapped)
				return wrapped, if ok_n and type(name) == "string" then name else nil
			end
		end
	end
	-- Plain table fallback (tests / simplified fixtures)
	local name = raw_entry.Type or raw_entry.Name or (if type(raw_entry[1]) == "string" then raw_entry[1] else nil)
	return raw_entry, if type(name) == "string" then name else nil
end

local function resolve_sticker_file(raw_entry)
	local wrapped, name = resolve_sticker_name(raw_entry, nil)
	if not wrapped then
		return nil, nil, nil
	end
	return wrapped, name, get_cosmetic_type(wrapped)
end

local function find_stackable_sticker(cache, allowed_map, stack_mod_override)
	if not has_any_true(allowed_map) then
		return nil, nil
	end
	-- Primary: real BSS StickerStack.GetDonatableStickerFiles(cache)
	local stack_mod = stack_mod_override or get_sticker_stack_module()
	if stack_mod and type(stack_mod.GetDonatableStickerFiles) == "function" then
		local ok, files = pcall(stack_mod.GetDonatableStickerFiles, cache)
		if ok and type(files) == "table" then
			local sf_mod = nil
			local sf_checked = false
			for _, sf in ipairs(files) do
				if not sf_checked and type(sf) == "table" and type(sf.GetTypeName) ~= "function" and type(sf[1]) == "number" then
					sf_checked = true
					sf_mod = get_sticker_file_module()
				end
				local wrapped, name = resolve_sticker_name(sf, sf_mod)
				if wrapped and name and allowed_map[name] == true and get_cosmetic_type(wrapped) == "Sticker" then
					return wrapped, name
				end
			end
			return nil, nil
		end
	end
	-- Fallback: cache.Stickers.Book
	if type(cache) == "table" and type(cache.Stickers) == "table" and type(cache.Stickers.Book) == "table" then
		local sf_mod = nil
		local sf_checked = false
		for _, entry in cache.Stickers.Book do
			if not sf_checked and type(entry) == "table" and type(entry.GetTypeName) ~= "function" and type(entry[1]) == "number" then
				sf_checked = true
				sf_mod = get_sticker_file_module()
			end
			local wrapped, name = resolve_sticker_name(entry, sf_mod)
			if wrapped and name and allowed_map[name] == true and get_cosmetic_type(wrapped) == "Sticker" then
				return wrapped, name
			end
		end
	end
	return nil, nil
end

local function is_stack_off_cooldown(cache, stack_mod_override)
	local stack_mod = stack_mod_override or get_sticker_stack_module()
	if stack_mod and type(stack_mod.IsOffCooldown) == "function" then
		local ok, ready = pcall(stack_mod.IsOffCooldown, cache)
		if ok and type(ready) == "boolean" then
			return ready
		end
	end
	return not Remotes.GetBuffInfo("Sticker Stack")
end

local function TryStickerStack(cache, force)
	if not force and StateConfig["stacker"] ~= true then
		return false
	end
	local allowed_map = StateConfig["stacker_stickers"]
	local has_sticker_cfg = has_any_true(allowed_map)
	local tickets = if type(cache) == "table" and type(cache.Eggs) == "table" then (cache.Eggs.Ticket or 0) else 0
	local can_use_tickets = StateConfig["stacker_tickets"] == true and tickets >= 25
	if not has_sticker_cfg and not can_use_tickets then
		return false
	end

	local stack_mod = get_sticker_stack_module()
	if not is_stack_off_cooldown(cache, stack_mod) then
		return false
	end

	local arg = nil
	local label = "Sticker"
	if has_sticker_cfg then
		local sticker_file, sticker_name = find_stackable_sticker(cache, allowed_map, stack_mod)
		arg = sticker_file
		if sticker_name then
			label = sticker_name
		end
	end
	if not arg then
		if can_use_tickets then
			arg = "Tickets"
			label = "25 Tickets"
		else
			return false
		end
	end

	local toys = if workspace then workspace:FindFirstChild("Toys") else nil
	local machine = if toys then (toys:FindFirstChild("Sticker Stack") or toys:FindFirstChild("StickerStack")) else nil
	local platform = if machine then machine:FindFirstChild("Platform") else nil
	if platform and platform:IsA("BasePart") then
		if not Move(platform.Position + Vector3.new(0, 3, 0), "Sticker Stack") then
			return false
		end
	end

	if State.Console then
		State.Console.Status(true, `Activating Sticker Stack ({label})`)
	end
	pcall(Remotes.Event.StickerStackActivate, arg)
	task.wait(0.6)
	return true
end

local function TryDiscardStickers(cache)
	if StateConfig["stacker_discard"] ~= true then
		return 0
	end
	local discard_map = StateConfig["discard_stickers"]
	if not has_any_true(discard_map) then
		return 0
	end

	local discarded = 0
	if type(cache) == "table" and type(cache.Stickers) == "table" and type(cache.Stickers.Book) == "table" then
		local sf_mod = nil
		local sf_checked = false
		for _, entry in cache.Stickers.Book do
			if not sf_checked and type(entry) == "table" and type(entry.GetTypeName) ~= "function" and type(entry[1]) == "number" then
				sf_checked = true
				sf_mod = get_sticker_file_module()
			end
			local wrapped, name = resolve_sticker_name(entry, sf_mod)
			if
				wrapped
				and name
				and discard_map[name] == true
				and is_safe_discard_sticker(name)
				and get_cosmetic_type(wrapped) == "Sticker"
			then
				local ok = pcall(Remotes.Event.StickerDiscard, wrapped, false)
				if ok then
					discarded += 1
					task.wait(0.15)
				end
			end
		end
	end
	return discarded
end

local function TryStickerPrinter(cache)
	if StateConfig["printer"] ~= true then
		return false
	end
	local eggs_allowed = StateConfig["printer_eggs"]
	if not has_any_true(eggs_allowed) then
		return false
	end

	local inv = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else nil
	if not inv then
		return false
	end

	local last = if type(Remotes.StatTools) == "table" and type(Remotes.StatTools.GetLastCooldownTime) == "function"
		then Remotes.StatTools.GetLastCooldownTime(cache, "StickerPrinter")
		else nil
	local now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()
	if type(last) == "number" and (now - last) < PRINTER_COOLDOWN then
		return false
	end

	local chosen_key = nil
	for disp, wanted in eggs_allowed do
		if wanted == true then
			local key = EGG_DISPLAY_TO_KEY[disp] or disp
			if (inv[key] or 0) > 0 then
				chosen_key = key
				break
			end
		end
	end
	if not chosen_key then
		return false
	end

	local toys = if workspace then workspace:FindFirstChild("Toys") else nil
	local printer = if toys then toys:FindFirstChild("Sticker Printer") else nil
	local platform = if printer then printer:FindFirstChild("Platform") else nil
	if platform and platform:IsA("BasePart") then
		if not Move(platform.Position + Vector3.new(0, 3, 0), "Sticker Printer") then
			return false
		end
	end

	if State.Console then
		State.Console.Status(true, `Sticker Printer: {chosen_key}`)
	end
	pcall(Remotes.Event.StickerPrinterActivate, chosen_key)
	task.wait(0.8)
	return true
end

local function TryNectarCondenser()
	if StateConfig["condenser"] ~= true then
		return false
	end
	local selected = StateConfig["condenser_nectars"]
	if not has_any_true(selected) then
		return false
	end

	local now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()

	for nectar, enabled in selected do
		if enabled ~= true then
			continue
		end
		local buff_name = NECTAR_BUFF_NAMES[nectar] or `{nectar} Nectar`
		local ok, tile = pcall(Remotes.GetBuffTile, buff_name)
		if ok and type(tile) == "table" and type(tile.TimerStart) == "number" and type(tile.TimerDur) == "number" then
			local rem = (tile.TimerStart + tile.TimerDur) - now
			if rem >= CONDENSER_MIN_SEC then
				local toys = if workspace then workspace:FindFirstChild("Toys") else nil
				local cond = if toys then toys:FindFirstChild("Nectar Condenser") else nil
				local platform = if cond then cond:FindFirstChild("Platform") else nil
				if platform and platform:IsA("BasePart") then
					if not Move(platform.Position + Vector3.new(0, 3, 0), "Nectar Condenser") then
						return false
					end
				end
				if State.Console then
					State.Console.Status(true, `Condensing 12h {nectar} Nectar -> Vial`)
				end
				pcall(Remotes.Event.NectarCondenser, nectar)
				task.wait(0.6)
				return true
			end
		end
	end
	return false
end

return {
	IsSafeDiscardSticker = is_safe_discard_sticker,
	ResolveStickerFile = resolve_sticker_file,
	TryStickerStack = TryStickerStack,
	TryDiscardStickers = TryDiscardStickers,
	TryStickerPrinter = TryStickerPrinter,
	TryNectarCondenser = TryNectarCondenser,
}
end

__ATLAS_MODS["@s/features/wind_shrine"] = function()
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values
local State = __ATLAS_REQUIRE("@s/state")
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local Field = __ATLAS_REQUIRE("@s/movement/field")
local Move = __ATLAS_REQUIRE("@s/movement").Move

local DEFAULT_SHRINE_COOLDOWN = 3600
local winds_names_cache = {}

local function get_shrine_cooldown_remaining(cache)
	local rs = Services.ReplicatedStorage
	local cd_obj = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("WindShrineCooldown") else nil
	local cd_len = if cd_obj and type((cd_obj).Value) == "number"
		then (cd_obj).Value
		else DEFAULT_SHRINE_COOLDOWN

	local last = if type(Remotes.StatTools) == "table" and type(Remotes.StatTools.GetLastCooldownTime) == "function"
		then Remotes.StatTools.GetLastCooldownTime(cache, "WindShrine")
		else nil
	if type(last) ~= "number" then
		return 0
	end
	local now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()
	return math.max(0, cd_len - (now - last))
end

local function normalize_egg_key(raw)
	return (raw:gsub("[%s%-]", ""))
end

local function TryDonate(cache)
	if StateConfig["windshrine"] ~= true then
		return false
	end
	if get_shrine_cooldown_remaining(cache) > 0 then
		return false
	end

	local raw_item = StateConfig["windshrine_item"]
	local raw_amt = StateConfig["windshrine_amount"]
	if type(raw_item) ~= "string" or raw_item == "" then
		return false
	end
	local amount = if type(raw_amt) == "number" then math.max(1, math.floor(raw_amt)) else 1
	local eggs = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else nil
	if not eggs then
		return false
	end
	local item_key = if eggs[raw_item] ~= nil then raw_item else normalize_egg_key(raw_item)
	local have = eggs[item_key] or 0
	if have < amount then
		return false
	end

	local npcs = if workspace then workspace:FindFirstChild("NPCs") else nil
	local shrine = if npcs then npcs:FindFirstChild("Wind Shrine") else nil
	local platform = if shrine then shrine:FindFirstChild("Platform") else nil
	if not platform or not platform:IsA("BasePart") then
		return false
	end

	if State.Console then
		State.Console.Status(true, `Donating {amount}x {item_key} to Wind Shrine`)
	end
	if not Move(platform.Position + Vector3.new(0, 3, 0), "Wind Shrine") then
		return false
	end

	task.wait(0.25)
	pcall(Remotes.Event.WindShrineDonation, item_key, amount)
	pcall(Remotes.Event.WindShrineTrigger)
	task.wait(0.8)
	return true
end

local function FindBestWindsField()
	if StateConfig["winds_farm"] ~= true then
		return nil
	end
	local bl = StateConfig["winds_fields_bl"]
	local has_bl = type(bl) == "table"
	local best_field = nil
	local best_combo = 0

	for _, fname in Field.AllFields do
		if not Field.FieldNames[fname] then
			continue
		end
		if has_bl and bl[fname] == true then
			continue
		end
		local entry = winds_names_cache[fname]
		if not entry then
			local short = fname:gsub(" Field$", ""):gsub(" Patch$", ""):gsub(" Forest$", "")
			entry = {
				Full = `{fname} Winds`,
				Short = if short ~= fname then `{short} Winds` else nil,
			}
			winds_names_cache[fname] = entry
		end
		local _, combo = Remotes.GetBuffInfo(entry.Full)
		local c = combo
		if not c and entry.Short then
			local _, combo2 = Remotes.GetBuffInfo(entry.Short)
			c = combo2
		end
		if c and c > best_combo then
			best_combo = c
			best_field = fname
		end
	end
	return best_field
end

return {
	GetShrineCooldownRemaining = get_shrine_cooldown_remaining,
	TryDonate = TryDonate,
	FindBestWindsField = FindBestWindsField,
}
end

__ATLAS_MODS["@s/integrations"] = function()
local function GetUrl(subdomain, t)
	if subdomain == "script.luau" or subdomain == "dev.luau" or subdomain == "loader.luau" then
		return `https://raw.githubusercontent.com/Realwaan/atlasbss-clean/main/dist/{subdomain}`
	elseif t == "dashboard" then
		return `https://gumtune.net/{subdomain}`
	elseif t == "dashboard_api" then
		return `https://api.gumtune.net/{subdomain}`
	elseif t == "dashboard_websocket" then
		return `wss://api.gumtune.net/websocket/{subdomain}`
	elseif t == "websocket" then
		return `ws://88.99.190.15:8080/{subdomain}`
	else
		return `https://chris12089.github.io/atlas/{subdomain}`
	end
end

local request_fn = request
	or http_request
	or (httprequest)
	or (if http then (http).request else nil)
	or (if syn then (syn).request else nil)
local State = __ATLAS_REQUIRE("@s/state")

local function log_error(message, detail)
	local console = State.Console
	if console then
		console.Error(message, detail)
	else
		warn(message, detail)
	end
end

local function HttpRequest(data, message)
	if not State.Active then
		return nil, nil
	end

	if type(request_fn) ~= "function" then
		log_error(message, "Executor does not provide an HTTP request function")
		return nil, nil
	end

	local ok, req = pcall(request_fn, data)
	if not ok or type(req) ~= "table" then
		-- Request errors can contain the full webhook URL.
		log_error(message, "HTTP request failed")
		return nil, nil
	end

	if req.Success == false or (req.StatusCode ~= 200 and req.StatusCode ~= 204) then
		log_error(message, req.StatusCode)
		return nil, if req.StatusCode ~= 200 and req.StatusCode ~= 204 then req.StatusCode else nil
	end

	return req.Body, req.StatusCode
end

local PNG_MAGIC = "\137PNG\r\n\26\n"
local MAX_PNG_BYTES = 8 * 1024 * 1024

local function IsValidDiscordWebhook(url)
	if type(url) ~= "string" or url == "" then
		return false
	end

	return url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-]+/?$") ~= nil
		or url:match("^https://discordapp%.com/api/webhooks/%d+/[%w_%-]+/?$") ~= nil
		or url:match("^https://ptb%.discord%.com/api/webhooks/%d+/[%w_%-]+/?$") ~= nil
		or url:match("^https://canary%.discord%.com/api/webhooks/%d+/[%w_%-]+/?$") ~= nil
end

local function BuildMultipartPNG(
	payload_json,
	png_bytes,
	guid_fn
)
	if type(png_bytes) ~= "string" or #png_bytes < 8 or png_bytes:sub(1, 8) ~= PNG_MAGIC then
		return nil, nil, "Invalid PNG payload header"
	end
	if #png_bytes > MAX_PNG_BYTES then
		return nil, nil, "PNG payload exceeds 8 MB limit"
	end

	local HttpService = __ATLAS_REQUIRE("@s/services").HttpService
	local rand = if guid_fn then guid_fn() else HttpService:GenerateGUID(false)
	local boundary = `AtlasBoundary_{rand:gsub("[^%w]", "")}`

	if payload_json:find(boundary, 1, true) or png_bytes:find(boundary, 1, true) then
		return nil, nil, "Multipart boundary collision"
	end

	local body = `--{boundary}\r\n`
		.. 'Content-Disposition: form-data; name="payload_json"\r\n'
		.. "Content-Type: application/json\r\n\r\n"
		.. payload_json
		.. `\r\n--{boundary}\r\n`
		.. 'Content-Disposition: form-data; name="file[0]"; filename="image.png"\r\n'
		.. "Content-Type: image/png\r\n\r\n"
		.. png_bytes
		.. `\r\n--{boundary}--`

	return body, `multipart/form-data; boundary={boundary}`, nil
end

return {
	GetUrl = GetUrl,
	Req = HttpRequest,
	IsValidDiscordWebhook = IsValidDiscordWebhook,
	BuildMultipartPNG = BuildMultipartPNG,
}
end

__ATLAS_MODS["@s/integrations/dashboard"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.Values
local State = __ATLAS_REQUIRE("@s/state")
local Tasks = __ATLAS_REQUIRE("@s/core/tasks")
local Services = __ATLAS_REQUIRE("@s/services")
local HttpService = Services.HttpService
local Player = Services.LocalPlayer
local Integrations = __ATLAS_REQUIRE("@s/integrations")
local Remotes = __ATLAS_REQUIRE("@s/remotes")

local SYNC_INTERVAL_SEC = 60
local MAX_CONSECUTIVE_ERRORS = 3

local error_streak = 0

local function BuildPayload()
	local honey = if Player and Player.CoreStats and Player.CoreStats.Honey then Player.CoreStats.Honey.Value else 0
	local ok, cache = pcall(Remotes.Cache)
	local balloon = if ok and type(cache) == "table" and type(cache.HiveBalloon) == "table"
		then (cache.HiveBalloon.Pollen or 0)
		else 0
	return {
		user_id = if Player then Player.UserId else 0,
		field = State.FieldName or "None",
		autofarm = StateConfig["autofarm"] == true,
		honey = honey,
		balloon_pollen = balloon,
		timestamp = os.time(),
	}
end

local function SendTelemetry()
	if StateConfig["dashboard"] ~= true then
		return false, "Dashboard disabled"
	end
	local key = StateConfig["dashboard_key"]
	if type(key) ~= "string" or key == "" then
		return false, "Missing Dashboard API Key"
	end

	local ok_enc, body = pcall(HttpService.JSONEncode, HttpService, BuildPayload())
	if not ok_enc or type(body) ~= "string" then
		return false, "Failed to encode dashboard payload"
	end

	local url = Integrations.GetUrl("telemetry", "dashboard_api")
	local res_body, status = Integrations.Req({
		Url = url,
		Method = "POST",
		Headers = {
			["Content-Type"] = "application/json",
			Authorization = `Bearer {key}`,
		},
		Body = body,
	}, "Dashboard sync")

	if res_body == nil and status ~= 204 then
		error_streak += 1
		if error_streak >= MAX_CONSECUTIVE_ERRORS then
			error_streak = 0
			Config.Set("dashboard", false)
			if State.Console then
				State.Console.Warn("Dashboard paused after 3 consecutive failures (external api.gumtune.net unreachable)")
			end
			if State.Notify then
				State.Notify("Dashboard Paused", "External dashboard API unreachable (3 failures)", { Type = "warning" })
			end
		end
		return false, if status then `HTTP {status}` else "Endpoint unreachable"
	end

	error_streak = 0
	return true, nil
end

local function SetEnabled(enabled)
	Tasks.Cancel("dashboard_sync")
	error_streak = 0
	if not enabled then
		return
	end
	Tasks.Add("dashboard_sync", function()
		while State.Active and StateConfig["dashboard"] == true do
			SendTelemetry()
			task.wait(SYNC_INTERVAL_SEC)
		end
	end)
end

return {
	BuildPayload = BuildPayload,
	SendTelemetry = SendTelemetry,
	SetEnabled = SetEnabled,
}
end

__ATLAS_MODS["@s/integrations/webhook"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.State
local Tasks = __ATLAS_REQUIRE("@s/core/tasks")
local State = __ATLAS_REQUIRE("@s/state")
local Remotes = __ATLAS_REQUIRE("@s/remotes")

local Integrations = __ATLAS_REQUIRE("@s/integrations")
local HttpRequest = Integrations.Req
local GetUrl = Integrations.GetUrl
local IsValidDiscordWebhook = Integrations.IsValidDiscordWebhook

local Services = __ATLAS_REQUIRE("@s/services")
local HttpService = Services.HttpService
local Player = Services.LocalPlayer

local Format = __ATLAS_REQUIRE("@s/utils/format")
local FormatNum = Format.FormatNum
local FormatTime = Format.FormatTime

local session_start = os.clock()

local NECTAR_ENTRIES = {
	{ Buff = "Comforting Nectar", Short = "Comforting" },
	{ Buff = "Motivating Nectar", Short = "Motivating" },
	{ Buff = "Satisfying Nectar", Short = "Satisfying" },
	{ Buff = "Refreshing Nectar", Short = "Refreshing" },
	{ Buff = "Invigorating Nectar", Short = "Invigorating" },
}

local TRACKED_ITEMS = {
	{ Key = "Ticket", Label = "Tickets" },
	{ Key = "Stinger", Label = "Stingers" },
	{ Key = "Gumdrops", Label = "Gumdrops" },
	{ Key = "Glue", Label = "Glue" },
	{ Key = "Oil", Label = "Oil" },
	{ Key = "Enzymes", Label = "Enzymes" },
	{ Key = "TropicalDrink", Label = "Tropical Drinks" },
	{ Key = "MicroConverter", Label = "Micro-Converters" },
}

local TRACKED_DRIVES = {
	{ Key = "RedDrive", Label = "Red" },
	{ Key = "BlueDrive", Label = "Blue" },
	{ Key = "WhiteDrive", Label = "White" },
	{ Key = "GlitchedDrive", Label = "Glitched" },
}







local function get_honey()
	local ok, value = pcall(function()
		return Player.CoreStats.Honey.Value
	end)
	return if ok and type(value) == "number" then value else 0
end

local honey_start = get_honey()

local function safe_cache()
	local ok, cache = pcall(Remotes.Cache)
	return if ok and type(cache) == "table" then cache else nil
end

local function build_status_fields(elapsed, gained)
	local per_hour = gained / math.max(elapsed, 1) * 3600
	local fields = {
		{ name = "Uptime", value = FormatTime(elapsed), inline = true },
		{ name = "Session Honey", value = FormatNum(gained), inline = true },
		{ name = "Honey / Hour", value = FormatNum(per_hour), inline = true },
		{ name = "Active Config", value = State.ActiveConfig, inline = true },
	}
	local total_sprouts = (State).TotalSprouts
	if type(total_sprouts) == "number" and total_sprouts > 0 then
		table.insert(fields, { name = "Total Sprouts", value = tostring(total_sprouts), inline = true })
	end

	local need_cache = StateConfig.webhook_balloon
		or StateConfig.webhook_items
		or StateConfig.webhook_drives
		or StateConfig.webhook_stickers
		or StateConfig.webhook_beequips
		or StateConfig.webhook_dappershop
	local cache = if need_cache then safe_cache() else nil

	if StateConfig.webhook_balloon and cache then
		local hb = cache.HiveBalloon
		local balloon = if type(hb) == "table" and type(hb.Pollen) == "number"
			then hb.Pollen
			else cache.BalloonPollen
		if type(balloon) == "number" and balloon > 0 then
			table.insert(fields, { name = "Balloon Pollen", value = FormatNum(balloon), inline = true })
		end
	end

	if StateConfig.webhook_nectars then
		local lines = {}
		local now = if workspace and type(workspace.GetServerTimeNow) == "function"
			then workspace:GetServerTimeNow()
			else os.time()
		local NECTAR_MAX_DUR = 86400
		for _, entry in NECTAR_ENTRIES do
			local ok, tile = pcall(Remotes.GetBuffTile, entry.Buff)
			if ok and type(tile) == "table" then
				local pct = "Active"
				if type(tile.TimerStart) == "number" and type(tile.TimerDur) == "number" and tile.TimerDur > 0 then
					local remaining = math.clamp((tile.TimerStart + tile.TimerDur) - now, 0, NECTAR_MAX_DUR)
					if remaining > 0 then
						local p = math.clamp(math.floor((remaining / NECTAR_MAX_DUR) * 100 + 0.5), 1, 100)
						pct = `{p}%`
					else
						continue
					end
				end
				table.insert(lines, `{entry.Short}: {pct}`)
			end
		end
		if #lines > 0 then
			table.insert(fields, { name = "Nectars", value = table.concat(lines, " | "), inline = false })
		end
	end

	if StateConfig.webhook_planters and type(debug) == "table" and type(debug.getupvalue) == "function" then
		local ok, planters = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
		if ok and type(planters) == "table" then
			local lines = {}
			for _, p in planters do
				if type(p) == "table" and p.Type and p.Active ~= false and not p.Collected then
					local pct = if type(p.GrowthPercent) == "number"
						then `{math.floor(p.GrowthPercent * 100)}%`
						else "?"
					table.insert(lines, `{tostring(p.Type)} ({pct})`)
				end
			end
			if #lines > 0 then
				table.insert(fields, { name = "Planters", value = table.concat(lines, ", "), inline = false })
			end
		end
	end

	if StateConfig.webhook_items and cache and type(cache.Eggs) == "table" then
		local parts = {}
		for _, item in TRACKED_ITEMS do
			local count = cache.Eggs[item.Key]
			if type(count) == "number" and count > 0 then
				table.insert(parts, `{item.Label}: {FormatNum(count)}`)
			end
		end
		if #parts > 0 then
			table.insert(fields, { name = "Items", value = table.concat(parts, " | "), inline = false })
		end
	end

	if StateConfig.webhook_drives and cache and type(cache.Eggs) == "table" then
		local parts = {}
		for _, drive in TRACKED_DRIVES do
			local count = cache.Eggs[drive.Key]
			if type(count) == "number" then
				table.insert(parts, `{drive.Label}: {count}`)
			end
		end
		if #parts > 0 then
			table.insert(fields, { name = "Digital Bee Drives", value = table.concat(parts, " | "), inline = false })
		end
	end

	if StateConfig.webhook_stickers and cache and type(cache.Stickers) == "table" then
		local stickers = cache.Stickers
		local book_count = 0
		if type(stickers.Book) == "table" then
			for _ in stickers.Book do
				book_count += 1
			end
		end
		local stack_count = if type(stickers.Stack) == "table" and type(stickers.Stack.IDs) == "table"
			then #stickers.Stack.IDs
			else 0
		local book_cap = if type(stickers.BookSize) == "number" then stickers.BookSize else book_count
		table.insert(
			fields,
			{ name = "Stickers", value = `Book: {book_count}/{book_cap} | Stack: {stack_count}`, inline = true }
		)
	end

	if StateConfig.webhook_beequips and cache then
		local bq = (cache).Beequips
		if type(bq) == "table" then
			local stored = 0
			for _ in bq do
				stored += 1
			end
			table.insert(fields, { name = "Beequips", value = `Stored: {stored}`, inline = true })
		end
	end

	-- Keep the old config key so existing opt-outs continue to apply.
	if StateConfig.webhook_dappershop and cache and type(cache.ToyTimes) == "table" then
		local last = cache.ToyTimes.Samovar
		if type(last) == "number" and last > 0 then
			table.insert(fields, { name = "Samovar", value = `Last used {FormatTime(math.max(0, os.time() - last))} ago`, inline = true })
		end
	end

	if StateConfig.webhook_console and State.Console and State.Console.GetRecentLines then
		local ok, lines = pcall(State.Console.GetRecentLines, 8)
		if ok and type(lines) == "table" and #lines > 0 then
			local text = table.concat(lines, "\n")
			if #text > 950 then
				text = text:sub(#text - 949)
			end
			table.insert(fields, { name = "Console", value = "```\n" .. text .. "\n```", inline = false })
		end
	end

	return fields
end

local function send_to(
	url,
	title,
	description,
	fields,
	color
)
	if not IsValidDiscordWebhook(url) then
		return false, "Invalid or unset Discord webhook URL (must start with https://discord.com/api/webhooks/)"
	end

	local exec_name = if identifyexecutor then tostring(identifyexecutor()) else "Unknown"
	local embed = {
		title = title,
		description = description,
		color = color or 0x294A7A,
		fields = fields,
		footer = {
			text = `Atlas Clean - {exec_name}`,
		},
	}

	local payload = HttpService:JSONEncode({
		username = "Atlas Clean",
		avatar_url = GetUrl("icon.png"),
		embeds = { embed },
	})

	local _, status = HttpRequest({
		Method = "POST",
		Url = url,
		Headers = { ["Content-Type"] = "application/json" },
		Body = payload,
	}, "Failed to send webhook:")

	if status == 200 or status == 204 then
		return true, nil
	end

	return false, if status then `HTTP status {status}` else "Webhook request failed. Check the console."
end

local function SendEmbed(title, description, fields, color)
	return send_to(StateConfig.webhook_url, title, description, fields, color)
end

local function TestGraphDestination()
	return send_to(StateConfig.webhook_graph_url, "Atlas Clean Graph Destination Test",
		"Discord can receive messages at this URL. This test does not use the graph relay.", nil, 0x1E8E68)
end

local function SendStatus()
	if not IsValidDiscordWebhook(StateConfig.webhook_url) then
		return false, "Invalid or unset Discord webhook URL (must start with https://discord.com/api/webhooks/)"
	end
	local current_honey = get_honey()
	local elapsed = math.max(os.clock() - session_start, 1)
	local gained = current_honey - honey_start
	local fields = build_status_fields(elapsed, gained)

	return SendEmbed(
		"Atlas Clean Status Update",
		`Player: {if StateConfig.anonymous then "[Anonymous]" else Player.Name}`,
		fields
	)
end

local function SendTest()
	return SendEmbed("Atlas Clean Webhook Test", "Webhook configuration is valid and reachable.", nil, 0x1E8E68)
end

local function NotifyQuestDone(npc_name, quest_name)
	if not StateConfig.webhook or not StateConfig.webhook_quest_done then
		return
	end
	task.spawn(SendEmbed, "Quest Completed", `{npc_name}: {quest_name}`, nil, 0x2E7D32)
end

local function SetEnabled(enabled)
	Tasks.Cancel("webhook")
	if not enabled then
		return
	end

	Tasks.Add("webhook", function()
		while State.Active and StateConfig.webhook do
			local interval_min = if type(StateConfig.webhook_interval) == "number"
				then math.clamp(StateConfig.webhook_interval, 1, 60)
				else 5

			local ok, err = SendStatus()
			if not ok and State.Console then
				State.Console.Warn("Periodic webhook skipped:", err)
			end

			task.wait(interval_min * 60)
		end
	end)
end

return {
	BuildStatusFields = build_status_fields,
	SendEmbed = SendEmbed,
	SendStatus = SendStatus,
	SendTest = SendTest,
	TestGraphDestination = TestGraphDestination,
	NotifyQuestDone = NotifyQuestDone,
	SetEnabled = SetEnabled,
}
end

__ATLAS_MODS["@s/integrations/websocket"] = function()
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local StateFollow = __ATLAS_REQUIRE("@s/tasks/main/30.follow")

local Tasks = __ATLAS_REQUIRE("@s/core/tasks")
local FieldNames = __ATLAS_REQUIRE("@s/movement/field").FieldNames

local Integrations = __ATLAS_REQUIRE("@s/integrations")
local HttpRequest = Integrations.Req
local GetUrl = Integrations.GetUrl
local IsValidDiscordWebhook = Integrations.IsValidDiscordWebhook
local BuildMultipartPNG = Integrations.BuildMultipartPNG

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Services = __ATLAS_REQUIRE("@s/services")
local Players = Services.Players
local Player = Services.LocalPlayer
local HttpService = Services.HttpService

local MIN_BACKOFF = 5
local MAX_BACKOFF = 60

local closing = false
local socket

local function close_socket()
	if socket then
		local s = socket
		socket = nil
		pcall(function()
			s:Close()
		end)
	end
end

local function send_follow_state(active_socket, console)
	local saved = StateConfig.follow
	local player = if saved ~= "None" then Players:FindFirstChild(saved) else nil

	local msg = HttpService:JSONEncode({
		type = "follow",
		data = if saved ~= "None" and player and player:IsA("Player") then player.UserId else nil,
	})

	if _G.dev then
		console.Log("Sending", msg)
	end

	pcall(function()
		active_socket:Send(msg)
	end)
end

local function connect_loop()
	if not WebSocket or not WebSocket.connect then
		local console = State.Console
		if console then
			console.Error("Executor does not support WebSocket.connect")
		end
		return
	end

	local backoff = MIN_BACKOFF

	while State.Active and not closing do
		local url = GetUrl(tostring(Player.UserId), "websocket")
		local console = assert(State.Console)

		if url:sub(1, 5) == "ws://" then
			console.Warn("WebSocket endpoint uses unencrypted ws:// transport:", url)
		end

		local start = os.clock()
		local ok, res = pcall(WebSocket.connect, url)

		if not State.Active or closing then
			if ok and res then
				pcall(function()
					res:Close()
				end)
			end
			return
		end

		if not ok or not res then
			console.Error("Failed to connect to websocket:", res)
			task.wait(backoff)
			backoff = math.min(backoff * 2, MAX_BACKOFF)
			continue
		end

		backoff = MIN_BACKOFF
		console.Log("Connected to websocket in", math.floor((os.clock() - start) * 100) / 100, "seconds")
		socket = res

		local closed_flag = false

		res.OnMessage:Connect(function(message)
			-- stylua: ignore
			if socket ~= res or not State.Active or closing or not StateConfig.enable_websocket or type(message) ~= "string" then return end
			local char = string.sub(message, 1, 1)

			if char == "{" then
				if _G.dev then
					console.Log("Received", message)
				end

				local decoded_ok, content = pcall(HttpService.JSONDecode, HttpService, message)
				if not decoded_ok or type(content) ~= "table" or type(content.type) ~= "string" then
					return
				end

				if content.type == "farm_field" then
					if StateConfig.follow ~= "None" and type(content.field) == "string" and FieldNames[content.field] and not StateConfig.follow_fields_bl[content.field] then
						StateFollow.Following = true

						local t1 = State.Task1
						if t1 and t1.Name == "setfield" then
							Context.Cancelled = true
						end

						StateFollow.Field = content.field
					end
				elseif content.type == "follow_stop" then
					StateFollow.Following = nil
					StateFollow.Field = nil
				elseif content.type == "followed" then
					if type(content.value) == "boolean" or content.value == nil then
						StateFollow.Followed = content.value
					end
				elseif content.type == "planter_times" then
					--todo plantersdata.timers = content.data
				end

				if socket == res and content._id ~= nil then
					pcall(function()
						res:Send(HttpService:JSONEncode({
							_id = content._id,
							type = "ack",
						}))
					end)
				end
			elseif char == "g" and StateConfig.webhook_graph == true then
				local webhook_url = StateConfig.webhook_graph_url
				if not IsValidDiscordWebhook(webhook_url) then
					console.Warn("Skipped graph upload: invalid or unset Discord webhook URL")
					return
				end

				local exec_name = if identifyexecutor then tostring(identifyexecutor()) else "Unknown"
				local json = HttpService:JSONEncode({
					username = "Atlas BSS",
					avatar_url = GetUrl("icon.png"),
					embeds = {
						{
							author = {
								name = `{if string.sub(message, 2, 2) == "t" then "Webhook Test" else "Atlas BSS"} - {exec_name}`,
								icon_url = GetUrl("icon.png"),
							},
							image = {
								url = "attachment://image.png",
							},
						},
					},
				})

				local png_bytes = string.sub(message, 3)
				local form_data, content_type, build_err = BuildMultipartPNG(json, png_bytes)
				if not form_data or not content_type then
					console.Warn("Rejected invalid graph payload from websocket:", build_err)
					return
				end

				HttpRequest({
					Method = "POST",
					Url = webhook_url,
					Headers = { ["Content-Type"] = content_type },
					Body = form_data,
				}, "Failed to send graph:")
			end
		end)

		res.OnClose:Connect(function()
			closed_flag = true
			if socket ~= res then return end
			socket = nil

			StateFollow.Field = nil
			StateFollow.Following = nil
			StateFollow.Followed = nil

			if not State.Active or closing then
				return
			end

			console.Warn("Connection to websocket closed")

			local t1 = State.Task1
			if t1 and t1.Name == "setfield" then
				Context.Cancelled = true
			end
		end)

		send_follow_state(res, console)

		while State.Active and not closing and not closed_flag do
			task.wait(1)
		end

		if State.Active and not closing then
			task.wait(backoff)
			backoff = math.min(backoff * 2, MAX_BACKOFF)
		end
	end
end

local function close()
	closing = true
	close_socket()
	StateFollow.Following = nil
	StateFollow.Field = nil
	StateFollow.Followed = nil
end

return function(enabled)
	if not enabled then
		close()
		Tasks.Cancel("websocket")
		return
	end

	close()
	Tasks.Cancel("websocket")
	closing = false
	Tasks.Add("websocket", connect_loop)
end
end

__ATLAS_MODS["@s/library"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")

local Services = __ATLAS_REQUIRE("@s/services")
local CoreGui = Services.CoreGui
local UserInputService = Services.UserInputService
local WaitWhile = Services.WaitWhile

local Listeners = __ATLAS_REQUIRE("@s/core/listeners")
local Tasks = __ATLAS_REQUIRE("@s/core/tasks")
local Hooks = __ATLAS_REQUIRE("@s/listeners/state").List

local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddCorner = Utils.AddCorner
local AddPadding = Utils.AddPadding
local AddListLayout = Utils.AddListLayout

local CreateBarButton = __ATLAS_REQUIRE("@s/library/elements/button_bar")
local CreateNotification = __ATLAS_REQUIRE("@s/library/features/notification")
local CreateConsole = __ATLAS_REQUIRE("@s/library/features/console")
local CreateSearch = __ATLAS_REQUIRE("@s/library/features/search")

local SetupWindow = __ATLAS_REQUIRE("@s/library/elements/window")
local RenderSchema = __ATLAS_REQUIRE("@s/library/render_schema")

return function(title_text)
	if _G.atlas then
		_G.atlas:Destroy()

		WaitWhile(function()
			return _G.atlas ~= nil
		end, 3)
	end

	local screen = Instance.new("ScreenGui")
	screen.DisplayOrder = -1
	screen.ScreenInsets = Enum.ScreenInsets.None
	local ui_parent = CoreGui
	if not _G.dev and type(gethui) == "function" then
		local hui_ok, hui = pcall(gethui)
		if hui_ok and typeof(hui) == "Instance" then
			ui_parent = hui
		end
	end
	screen.Parent = ui_parent
	_G.atlas = screen

	local desktop = screen.AbsoluteSize.X >= 850 and screen.AbsoluteSize.Y >= 500
	State.Desktop = desktop

	local initial_size = if desktop then Vector2.new(750, 407) else Vector2.new(450, 280)
	local tabs = {}

	



	local main = Instance.new("Frame")
	main.Active = true
	main.BackgroundColor3 = Utils.BackgroundColor
	main.BorderSizePixel = 0
	main.ClipsDescendants = true
	AddCorner(main, 5)
	main.Parent = screen

	local tabs_frame = Instance.new("Frame")
	tabs_frame.BackgroundColor3 = Utils.TabsBackColor
	tabs_frame.BorderSizePixel = 0
	tabs_frame.Position = UDim2.fromOffset(0, 25)
	tabs_frame.Size = UDim2.new(0, 90, 1, -25)
	AddCorner(tabs_frame, 5)
	tabs_frame.Parent = main

	local tab_buttons = Instance.new("ScrollingFrame")
	tab_buttons.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tab_buttons.BackgroundTransparency = 1
	tab_buttons.BorderSizePixel = 0
	tab_buttons.CanvasSize = UDim2.new()
	tab_buttons.ScrollBarThickness = 0
	tab_buttons.ScrollingDirection = Enum.ScrollingDirection.Y
	tab_buttons.Position = UDim2.fromOffset(5, 5)
	tab_buttons.Size = UDim2.new(1, -5, 1, -10)
	AddPadding(tab_buttons, { Right = 10, Bottom = 10 })
	AddListLayout(tab_buttons, 4)
	tab_buttons.Parent = tabs_frame

	local function update_layout_mode(size)
		local new_desktop = size.X >= 700 and size.Y >= 350

		if new_desktop ~= State.Desktop then
			State.Desktop = new_desktop

			local selected = State.SelectedTab
			local tab = if selected then tabs[selected.Index] else nil

			if tab then
				tab.SetLayout(new_desktop)
			end
		end
	end

	local window = SetupWindow(main, title_text, screen, initial_size, Vector2.new(450, 280), {
		OnSizeChanged = update_layout_mode,
		PreviewDrag = true,
	})

	local title_bar = window.Bar
	local title_label = title_bar.TextLabel

	local function SetTitle(value)
		--%S is non whitespace
		local custom_title = if value and value:match("%S") then value else nil
		title_label.Text = custom_title or title_text
	end

	main.Position = Utils.CenteredPosition(screen.AbsoluteSize, window.GetExpandedSize())

	State.Notify = CreateNotification(screen)
	local search

	local console = CreateConsole(screen, main)
	local console_btn = CreateBarButton(title_bar, "Console", UDim2.new(1, -90, 0.1, 0))
	console_btn.Activated:Connect(console.Toggle)
	State.Console = console

	-- stylua: ignore
	Listeners.Add("keybinds", UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Semicolon then
			if UserInputService:GetFocusedTextBox() then
				return
			end

			main.Visible = not main.Visible
			return
		end

		if search then
			if input.KeyCode == Enum.KeyCode.Escape and search.IsOpen() then
				search.Close()
				return
			end

			if input.KeyCode == Enum.KeyCode.F and (
				UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
				or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
			) then
				local focused = UserInputService:GetFocusedTextBox()
				if not focused or focused == search.TextBox then
					main.Visible = true
					window.SetCollapsed(false)
					search.Toggle()
				end
			end
		end
	end))

	screen.Destroying:Connect(function()
		State.Active = false
		Listeners.DisconnectAll()
		Tasks.CancelAll()

		if _G.dev then
			__ATLAS_REQUIRE("@s/movement/pathfinding/draw_route").Destroy()
		end

		local gyro = State.Gyro
		local root = State.Root

		if gyro then
			gyro:Destroy()
			State.Gyro = nil
		end

		WaitWhile(function()
			return root.AssemblyLinearVelocity.Magnitude > 0.1
		end, 2)

		if type(restorefunction) == "function" then
			for hook in Hooks do
				pcall(restorefunction, hook)
			end
		end

		if _G.atlas == screen then
			_G.atlas = nil
		end
	end)

	








	local Load = function(self, schema)
		search = CreateSearch(self)
		local search_btn = CreateBarButton(title_bar, "Search", UDim2.new(1, -155, 0.1, 0))
		search_btn.Activated:Connect(search.Toggle)

		local search_items = RenderSchema(self, schema)
		search.SetItems(search_items)
	end

	return {
		Screen = screen,
		Main = main,
		TabButtons = tab_buttons,
		Tabs = tabs,

		SetTitle = SetTitle,
		Load = Load,
	}
end
end

__ATLAS_MODS["@s/library/elements/bar"] = function()
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddCorner = Utils.AddCorner

local TweenService = __ATLAS_REQUIRE("@s/services").TweenService
local bar_instance








local function clone_bar()
	if bar_instance then
		return bar_instance:Clone()
	end

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Active = true
	bar.BorderSizePixel = 0
	bar.ClipsDescendants = true
	local corner = AddCorner(bar, 4)
	corner.BottomLeftRadius = UDim.new(0, 0)
	corner.BottomRightRadius = UDim.new(0, 0)
	bar.Size = UDim2.new(1, 0, 0, 25)

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextSize = 14
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.fromOffset(10, -1.5)
	title.Size = UDim2.new(1, -45, 1, 0)
	title.Parent = bar

	local indicator = Instance.new("ImageButton")
	indicator.BackgroundTransparency = 1
	indicator.Image = Utils.Indicator
	indicator.Rotation = 90
	indicator.Position = UDim2.new(1, -25, 0, 2.5)
	indicator.Size = UDim2.fromOffset(20, 20)
	indicator.Parent = bar

	bar_instance = bar
	return bar:Clone()
end

return function(parent, title, on_toggle, preview_screen)
	local Bar = clone_bar()
	Utils.BindMainColor(Bar)

	local title_label = Bar.TextLabel
	title_label.Text = title

	do -- Drag
		local drag = Instance.new("UIDragDetector")
		drag.ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset
		drag.Parent = Bar

		local drag_start, position_start
		local preview

		local function clear_drag()
			drag_start = nil
			position_start = nil

			if preview then
				preview:Destroy()
				preview = nil
			end
		end

		if preview_screen then
			parent:GetPropertyChangedSignal("Visible"):Connect(function()
				if not parent.Visible then
					clear_drag()
				end
			end)

			preview_screen:GetPropertyChangedSignal("Enabled"):Connect(function()
				if not preview_screen.Enabled then
					clear_drag()
				end
			end)

			Bar.Destroying:Once(clear_drag)
		end

		local function get_position(position)
			if drag_start and position_start then
				local delta = position - drag_start
				return position_start + UDim2.fromOffset(delta.X, delta.Y)
			end
			return nil
		end

		drag.DragStart:Connect(function(position)
			clear_drag()
			drag_start = position
			position_start = parent.Position

			if preview_screen then
				local outline = Instance.new("Frame")
				outline.BackgroundTransparency = 1
				outline.AnchorPoint = parent.AnchorPoint
				outline.Position = parent.Position
				outline.Size = parent.Size
				AddCorner(outline, 5)

				local stroke = Instance.new("UIStroke")
				stroke.Color = Color3.fromRGB(170, 195, 235)
				stroke.Thickness = 2
				stroke.Parent = outline

				outline.Parent = preview_screen
				preview = outline
			end
		end)

		drag.DragContinue:Connect(function(position)
			local next_position = get_position(position)
			local target = preview or parent

			if next_position and target.Position ~= next_position then
				target.Position = next_position
			end
		end)

		drag.DragEnd:Connect(function(position)
			local next_position = get_position(position)
			clear_drag()

			if next_position then
				parent.Position = next_position
			end
		end)
	end

	local collapsed = false
	local ui_corner = Bar.UICorner
	local indicator = Bar.ImageButton

	local function SetCollapsed(value)
		-- stylua: ignore start
		if collapsed == value then return end
		collapsed = value
		-- stylua: ignore end

		TweenService:Create(indicator, Utils.Tween12, {
			Rotation = if collapsed then 180 else 90,
		}):Play()

		ui_corner.BottomLeftRadius = UDim.new(0, if collapsed then 4 else 0)
		ui_corner.BottomRightRadius = UDim.new(0, if collapsed then 4 else 0)
		on_toggle(collapsed)
	end

	indicator.Activated:Connect(function()
		SetCollapsed(not collapsed)
	end)

	Bar.Parent = parent
	return Bar, SetCollapsed
end
end

__ATLAS_MODS["@s/library/elements/button"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")

local Services = __ATLAS_REQUIRE("@s/services")
local TextService = Services.TextService
local TweenService = Services.TweenService

local CreateConfirm = __ATLAS_REQUIRE("@s/library/features/confirm")
local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddCorner = Utils.AddCorner

local CLICK_EFFECT = "rbxassetid://266543268"
local button_instance

return function(parent, title, id, options)
	if not button_instance then
		local button = Instance.new("TextButton")
		button_instance = button

		button.AutoButtonColor = false
		button.BorderSizePixel = 0
		button.ClipsDescendants = true
		button.Font = Enum.Font.GothamBold
		button.TextColor3 = Color3.new(1, 1, 1)
		button.TextSize = 13
		button.Size = UDim2.fromOffset(91, 20)
		AddCorner(button, 4)
	end

	local instance = button_instance:Clone()
	Utils.BindMainColor(instance)
	instance.Text = title

	local confirm_msg = if options then options.Confirm else nil
	local confirm = if confirm_msg then CreateConfirm(title, confirm_msg) else nil

	local label_width = TextService:GetTextSize(title, 13, Enum.Font.GothamBold, Vector2.new(300, 0)).X + 20
	instance.Size = UDim2.fromOffset(label_width, 20)

	instance.Activated:Connect(function()
		local circle = Instance.new("ImageLabel")
		circle.BackgroundTransparency = 1
		circle.ImageTransparency = 0.5
		circle.Image = CLICK_EFFECT
		circle.Parent = instance

		local mouse = Services.UserInputService:GetMouseLocation()
		circle.Position = UDim2.fromOffset(mouse.X - circle.AbsolutePosition.X, mouse.Y - circle.AbsolutePosition.Y)

		local effect_size = instance.AbsoluteSize.X * 1.5
		local tween = TweenService:Create(circle, Utils.Tween16, {
			Size = UDim2.fromOffset(effect_size, effect_size),
			Position = UDim2.new(0.5, -effect_size / 2, 0.5, -effect_size / 2),
			ImageTransparency = 1,
		})

		-- stylua: ignore
		tween.Completed:Once(function() circle:Destroy() end)
		tween:Play()

		if id and (not confirm or confirm()) then
			Config.RunAction(id)
		end
	end)

	ShowIf.Bind(instance, options and options.ShowIf)
	instance.Parent = parent
	return instance
end
end

__ATLAS_MODS["@s/library/elements/button_bar"] = function()
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local button_instance

return function(parent, text, position)
	if not button_instance then
		local button = Instance.new("TextButton")
		button_instance = button

		button.AutoButtonColor = true
		button.BackgroundColor3 = Utils.ObjectColor
		button.BackgroundTransparency = 0.35
		button.BorderSizePixel = 0
		button.Font = Enum.Font.GothamBold
		button.TextColor3 = Color3.new(1, 1, 1)
		button.TextSize = 12
		button.Size = UDim2.new(0, 60, 0.8, 0)
		Utils.AddCorner(button, 4)
	end

	local button = button_instance:Clone()
	button.Text = text
	button.Position = position
	button.Parent = parent
	return button
end
end

__ATLAS_MODS["@s/library/elements/colorpicker"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")

local Services = __ATLAS_REQUIRE("@s/services")
local GuiService = Services.GuiService

local CreateBarButton = __ATLAS_REQUIRE("@s/library/elements/button_bar")
local CreateButton = __ATLAS_REQUIRE("@s/library/elements/button")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateSlider = __ATLAS_REQUIRE("@s/library/elements/slider")
local CreateSpace = __ATLAS_REQUIRE("@s/library/elements/space")
local CreateTextBox = __ATLAS_REQUIRE("@s/library/elements/textbox")

local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local ORIGINAL = Utils.OriginalColor
local colorpicker_instance

local function format_rgb(color)
	return string.format("%d, %d, %d", math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255))
end

local function clone_colorpicker()
	if not colorpicker_instance then
		local palette = Instance.new("Frame")
		colorpicker_instance = palette

		palette.BackgroundTransparency = 1
		palette.BorderSizePixel = 0
		palette.Size = UDim2.fromOffset(180, 180)

		local drag = Instance.new("UIDragDetector")
		drag.ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset
		drag.Parent = palette

		local circle = Instance.new("ImageLabel")
		circle.BackgroundTransparency = 1
		circle.Image = "rbxassetid://102199950536953"
		circle.Size = UDim2.fromScale(1, 1)
		circle.Parent = palette

		local selector = Instance.new("ImageLabel")
		selector.AnchorPoint = Vector2.new(0.5, 0.5)
		selector.BackgroundTransparency = 1
		selector.Image = "rbxassetid://93079291196574"
		selector.Size = UDim2.fromOffset(20, 20)
		selector.Parent = circle
	end

	return (colorpicker_instance




):Clone()
end

return function(
	ui,
	parent,
	title,
	id,
	initial_value,
	on_changed,
	options
)
	local ok, parsed_color = pcall(Color3.fromHex, initial_value)
	local initial_color = if ok then parsed_color else Utils.MainColor()

	local instance = CreateButton(parent, title)
	ShowIf.Bind(instance, options and options.ShowIf)

	local update_from_hsv
	local modal_frame

	local current_color = initial_color
	local current_h, current_s, current_v = initial_color:ToHSV()

	local brightness_id = `colorpicker:{id}:brightness`
	local hex_id = `colorpicker:{id}:hex`
	local rgb_id = `colorpicker:{id}:rgb`

	instance.Activated:Connect(function()
		if modal_frame then
			modal_frame:Destroy()
			modal_frame = nil

			update_from_hsv = nil
			return
		end

		local modal = CreateModal(ui.Screen, ui.Main, "Color Picker")
		modal_frame = modal.Instance

		modal.Box.TextBox:Destroy()
		CreateSpace(modal.Box, 10)

		modal.Instance.Destroying:Once(function()
			modal_frame = nil
			update_from_hsv = nil
		end)

		local inset = GuiService:GetGuiInset()
		local hex_update
		local rgb_update

		local picker = clone_colorpicker()
		local pointer = picker.ImageLabel.ImageLabel
		picker.Parent = modal.Box

		local slider = CreateSlider(modal.Box, "", brightness_id, 0, 1, current_v, function(_id, value)
			if update_from_hsv then
				update_from_hsv(current_h, current_s, value, true)
			end
		end, { Step = 0.01, NoTextBox = true })

		local update_brightness = Config.GetUpdateEvent(brightness_id)
		slider.BackgroundColor3 = Color3.new(1, 1, 1)

		for _, child in slider:GetChildren() do
			if child:IsA("GuiObject") and child.Name ~= "Drag" then
				child.Visible = false
			end
		end

		CreateTextBox(modal.Box, "Hex", hex_id, "", function(_id, value)
			if update_from_hsv and type(value) == "string" then
				local ok, parsed_color = pcall(Color3.fromHex, value)

				if ok then
					local h, s, v = parsed_color:ToHSV()
					update_from_hsv(h, s, v, true)
				else
					hex_update(`#{current_color:ToHex()}`)
				end
			end
		end)

		CreateTextBox(modal.Box, "RGB", rgb_id, "", function(_id, value)
			if update_from_hsv and type(value) == "string" then
				local r, g, b = value:match("^(%d+),%s*(%d+),%s*(%d+)$")
				r, g, b = tonumber(r), tonumber(g), tonumber(b)

				if r and g and b and r <= 255 and g <= 255 and b <= 255 then
					local color = Color3.fromRGB(r, g, b)
					local h, s, v = color:ToHSV()
					update_from_hsv(h, s, v, true)
				else
					rgb_update(format_rgb(current_color))
				end
			end
		end)

		hex_update = assert(Config.GetUpdateEvent(hex_id))
		rgb_update = assert(Config.GetUpdateEvent(rgb_id))

		Config.Events[brightness_id] = nil
		Config.Events[hex_id] = nil
		Config.Events[rgb_id] = nil

		local bright_pointer = Instance.new("ImageLabel")
		bright_pointer.AnchorPoint = Vector2.new(0.5, 0.5)
		bright_pointer.BackgroundTransparency = 1
		bright_pointer.Image = "rbxassetid://15702060640"
		bright_pointer.Size = UDim2.fromOffset(20, 20)
		bright_pointer.Parent = slider

		local uigradient = Instance.new("UIGradient")
		uigradient.Parent = slider

		update_from_hsv = function(h, s, v, notify)
			current_h, current_s, current_v = h, s, v
			local color = Color3.fromHSV(h, s, v)
			current_color = color

			uigradient.Color = ColorSequence.new(Color3.new(), Color3.fromHSV(h, s, 1))
			bright_pointer.Position = UDim2.fromScale(v, 0.5)

			local radius = s / 2
			local angle = h * 2 * math.pi - math.pi
			pointer.Position = UDim2.fromScale(0.5 + math.cos(angle) * radius, 0.5 - math.sin(angle) * radius)

			if update_brightness then
				update_brightness(v)
			end

			local hex = `#{color:ToHex()}`
			hex_update(hex)
			rgb_update(format_rgb(color))

			if notify and on_changed then
				on_changed(id, hex)
			end
		end

		picker.UIDragDetector.DragContinue:Connect(function(pos)
			if update_from_hsv then
				local rel = (pos - inset - picker.AbsolutePosition) / picker.AbsoluteSize - Vector2.new(0.5, 0.5)
				local v = rel * Vector2.new(1, -1)

				local h = (math.atan2(v.Y, v.X) + math.pi) / (2 * math.pi)
				local s = math.min(v.Magnitude * 2, 1)
				update_from_hsv(h, s, current_v, true)
			end
		end)

		update_from_hsv(current_h, current_s, current_v)
		local reset_btn = CreateBarButton(modal.Bar, "Reset", UDim2.new(1, -155, 0, 3.5))

		reset_btn.Activated:Connect(function()
			if update_from_hsv then
				local h, s, v = ORIGINAL:ToHSV()
				update_from_hsv(h, s, v, true)
			end
		end)
	end)

	Config.BindUpdate(instance, id, function(new_value)
		if type(new_value) == "string" then
			local ok, parsed_color = pcall(Color3.fromHex, new_value)

			if ok and parsed_color:ToHex() ~= current_color:ToHex() then
				current_color = parsed_color
				current_h, current_s, current_v = parsed_color:ToHSV()

				if update_from_hsv then
					update_from_hsv(current_h, current_s, current_v)
				end
			end
		end
	end)

	return instance
end
end

__ATLAS_MODS["@s/library/elements/dropdown"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")

local Services = __ATLAS_REQUIRE("@s/services")
local TweenService = Services.TweenService

local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddCorner = Utils.AddCorner
local AddPadding = Utils.AddPadding
local AddListLayout = Utils.AddListLayout

local dropdown_instance
local option_instance

local SELECTED_ICON = `  {utf8.char(10003)}  `

--todo move these
local FIELD_TEXTURES = {
	["Dandelion Field"] = "rbxassetid://2908769047",
	["Sunflower Field"] = "rbxassetid://2908769405",
	["Mushroom Field"] = "rbxassetid://2908769124",
	["Clover Field"] = "rbxassetid://2908768973",
	["Blue Flower Field"] = "rbxassetid://2908768899",
	["Bamboo Field"] = "rbxassetid://2908768829",
	["Spider Field"] = "rbxassetid://2908769301",
	["Strawberry Field"] = "rbxassetid://2908769330",
	["Pineapple Patch"] = "rbxassetid://2908769153",
	["Stump Field"] = "rbxassetid://2908769372",
	["Cactus Field"] = "rbxassetid://2908768937",
	["Pumpkin Patch"] = "rbxassetid://2908769220",
	["Pine Tree Forest"] = "rbxassetid://2908769190",
	["Rose Field"] = "rbxassetid://2908818982",
	["Mountain Top Field"] = "rbxassetid://2908769086",
	["Coconut Field"] = "rbxassetid://2908769010",
	["Pepper Patch"] = "http://www.roblox.com/asset/?id=3835712489",
	None = "rbxassetid://10747384394",
}

local PLANTER_TEXTURES = {
	["Paper Planter"] = "rbxassetid://8310368347",
	["Ticket Planter"] = "rbxassetid://8346910600",
	["Sticker Planter"] = "rbxassetid://15742519363",
	["Festive Planter"] = "rbxassetid://8310370747",
	["Plastic Planter"] = "rbxassetid://8284642158",
	["Candy Planter"] = "rbxassetid://8284643507",
	["Red Clay Planter"] = "rbxassetid://8284644329",
	["Blue Clay Planter"] = "rbxassetid://8284645953",
	["Tacky Planter"] = "rbxassetid://8284648621",
	["Pesticide Planter"] = "rbxassetid://8284650236",
	["Petal Planter"] = "rbxassetid://8284657454",
	["Heat-Treated Planter"] = "rbxassetid://8284652694",
	["Hydroponic Planter"] = "rbxassetid://8284655951",
	["The Planter Of Plenty"] = "rbxassetid://8310373847",
	None = "rbxassetid://10747384394",
}

local DRIVES_TEXTURES = {
	Blue = "rbxassetid://11782096305",
	Red = "rbxassetid://11782094454",
	White = "rbxassetid://11782092199",
	Glitched = "rbxassetid://11782097887",
}

local function clone_dropdown()
	if not dropdown_instance then
		local frame = Instance.new("Frame")
		dropdown_instance = frame

		frame.BackgroundTransparency = 1
		frame.ClipsDescendants = false
		frame.Size = UDim2.fromOffset(200, 20)

		local button = Instance.new("TextButton")
		button.AutoButtonColor = false
		button.BackgroundColor3 = Utils.ObjectColor
		button.BorderSizePixel = 0
		button.Font = Enum.Font.GothamBold
		button.TextColor3 = Color3.fromRGB(200, 200, 200)
		button.TextSize = 13
		button.TextXAlignment = Enum.TextXAlignment.Left
		button.Size = UDim2.new(1, 0, 0, 20)
		AddCorner(button, 4)
		button.Parent = frame

		local indicator = Instance.new("ImageLabel")
		indicator.BackgroundTransparency = 1
		indicator.Image = Utils.Indicator
		indicator.Rotation = 180
		indicator.Position = UDim2.new(1, -20, 0, 3)
		indicator.Size = UDim2.fromOffset(15, 15)
		indicator.Parent = button

		local badge = Instance.new("Frame")
		badge.AnchorPoint = Vector2.new(1, 0.5)
		badge.AutomaticSize = Enum.AutomaticSize.X
		badge.BackgroundColor3 = Utils.ObjectLightColor
		badge.BorderSizePixel = 0
		badge.Position = UDim2.new(1, -25, 0.5, 0)
		badge.Size = UDim2.fromOffset(0, 14)
		badge.Visible = false
		AddCorner(badge, 4)
		AddPadding(badge, { Left = 5, Right = 5 })
		badge.Parent = button

		local badge_label = Instance.new("TextLabel")
		badge_label.AutomaticSize = Enum.AutomaticSize.X
		badge_label.BackgroundTransparency = 1
		badge_label.Font = Enum.Font.GothamBold
		badge_label.TextColor3 = Color3.fromRGB(200, 200, 200)
		badge_label.TextSize = 11
		badge_label.Text = "0/0"
		badge_label.Size = UDim2.new(1, 0, 1, 0)
		badge_label.Parent = badge

		local box = Instance.new("Frame")
		box.BackgroundColor3 = Utils.ObjectColor
		box.BorderSizePixel = 0
		box.Position = UDim2.fromOffset(0, 24)
		box.Size = UDim2.new(1, 0, 1, -20)
		AddCorner(box, 4)
		box.Parent = frame

		local search_box = Instance.new("TextBox")
		search_box.BackgroundColor3 = Utils.ObjectLightColor
		search_box.BorderSizePixel = 0
		search_box.Font = Enum.Font.GothamMedium
		search_box.PlaceholderColor3 = Color3.fromRGB(165, 165, 165)
		search_box.PlaceholderText = "Search..."
		search_box.TextColor3 = Color3.fromRGB(200, 200, 200)
		search_box.TextSize = 13
		search_box.TextXAlignment = Enum.TextXAlignment.Left
		search_box.Text = ""
		search_box.Position = UDim2.fromOffset(4, 4)
		search_box.Size = UDim2.new(1, -8, 0, 20)
		search_box.Visible = false
		AddCorner(search_box, 4)
		AddPadding(search_box, { Left = 7 })
		search_box.Parent = box

		local list = Instance.new("ScrollingFrame")
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.CanvasSize = UDim2.new()
		list.ScrollBarThickness = 6
		list.ScrollingDirection = Enum.ScrollingDirection.Y
		list.ScrollingEnabled = false
		list.Size = UDim2.fromScale(1, 1)
		list.Visible = false
		AddCorner(list, 4)
		AddListLayout(list, 0)
		list.Parent = box
	end

	return (dropdown_instance

















):Clone()
end

local function clone_option()
	if option_instance then
		return option_instance:Clone()
	end

	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = Color3.fromRGB(200, 200, 200)
	button.TextSize = 14
	button.TextXAlignment = Enum.TextXAlignment.Left
	button.Size = UDim2.new(1, 0, 0, 20)
	AddCorner(button, 4)

	option_instance = button
	return button:Clone()
end

local function get_values(values, start_value)
	local seen = {}
	local result = {}

	if type(values) == "table" then
		local is_array = #values > 0

		for key, value in values do
			local choice = if is_array then value else key
			if type(choice) == "string" and not seen[choice] then
				seen[choice] = true
				table.insert(result, choice)
			end
		end

		if not is_array then
			table.sort(result)
		end
	end

	if start_value and not seen[start_value] then
		table.insert(result, 1, start_value)
	end

	return result
end

return function(
	parent,
	title,
	id,
	values,
	initial_value,
	on_changed,
	options,
	on_height_changed
)
	local settings = options or {}
	local choices = get_values(values, settings.Start)

	if #choices == (settings.Start and 1 or 0) and settings.Values then
		choices = get_values(settings.Values(), settings.Start)
	end

	local indent = settings.Indent == true
	local multiple = settings.Multiple == true or settings.Blacklist == true
	local blacklist = settings.Blacklist == true
	local clear = settings.Clear == true

	local instance = clone_dropdown()
	ShowIf.Bind(instance, settings.ShowIf)

	local button = instance.TextButton
	local indicator = button.ImageLabel
	local badge = button.Frame
	local badge_label = badge.TextLabel

	local box = instance.Frame
	local list = box.ScrollingFrame

	local search_box = box.TextBox

	if settings.Full then
		instance.Size = UDim2.new(1, -20, 0, 20)
	elseif settings.Width then
		instance.Size = UDim2.fromOffset(settings.Width, 20)
	end

	if indent then
		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = Utils.IndentIcon
		icon.Position = UDim2.fromOffset(5, 4)
		icon.Size = UDim2.fromOffset(12, 12)
		icon.Parent = instance

		box.Position = UDim2.fromOffset(22, 24)
		button.Position = UDim2.fromOffset(22, 0)
	end

	local is_open = false
	local search_query = ""
	local current_value = if clear then nil else initial_value

	local option_buttons = {}
	local search_labels = {}

	local function is_selected(value)
		if multiple then
			local selected = type(current_value) == "table" and current_value[value] == true
			return if blacklist then not selected else selected
		end

		return current_value == value
	end

	local function render()
		if multiple then
			local count = 0
			for _, value in choices do
				if is_selected(value) then
					count += 1
				end
			end

			badge.Visible = true
			badge_label.Text = `{count}/{#choices}`
			button.Text = `   {title}`
		else
			local selected = if type(current_value) == "string" then current_value else nil
			button.Text = if selected then `   {title}: {selected}` else `   {title}`
		end

		for _, option_btn in option_buttons do
			local value = option_btn.Name
			local selected = is_selected(value)
			local icon = option_btn:FindFirstChildOfClass("ImageLabel")

			local text = if selected then SELECTED_ICON else "      "
			local icon_padding = if icon and selected then "     " else ""
			option_btn.Text = text .. icon_padding .. value

			if icon then
				icon.Position = UDim2.new(0, if selected then 20 else 5, 0.5, -7.5)
			end
		end
	end

	local visible_count = 0
	local function apply_filter()
		visible_count = 0

		for index, option_btn in option_buttons do
			local show = search_query == "" or string.find(search_labels[index], search_query, 1, true) ~= nil
			option_btn.Visible = show

			if show then
				visible_count += 1
			end
		end
	end

	local function update_scroll(content_height, viewport_height)
		local max_scroll = math.max(0, content_height - viewport_height)
		list.CanvasSize = UDim2.fromOffset(0, content_height)
		list.ScrollingEnabled = max_scroll > 0
		list.CanvasPosition = Vector2.new(0, math.clamp(list.CanvasPosition.Y, 0, max_scroll))
	end

	local function set_open(open)
		-- stylua: ignore
		if is_open == open then return end
		is_open = open

		if not open then
			search_query = ""
			search_box.Text = ""

			if search_box:IsFocused() then
				search_box:ReleaseFocus()
			end
		end

		TweenService:Create(indicator, Utils.Tween08, {
			Rotation = if open then 90 else 180,
		}):Play()

		local has_search = #choices > 8
		local content_height = if open then visible_count * 20 else 0
		local list_height = math.min(content_height, 160)
		list.Size = UDim2.new(1, 0, 0, list_height)
		update_scroll(content_height, list_height)

		list.Position = UDim2.fromOffset(0, if has_search then 28 else 0)
		search_box.Visible = open and has_search
		list.Visible = open

		local open_box_height = (if has_search then 28 else 0) + list_height
		box.Size = UDim2.new(1, 0, 0, if open then open_box_height else 0)

		-- stylua: ignore start
		local target_height = if open then 24 + open_box_height else 20
		if on_height_changed then on_height_changed(target_height) end
		-- stylua: ignore end

		local tween = TweenService:Create(instance, Utils.LayoutTween, {
			Size = UDim2.new(instance.Size.X.Scale, instance.Size.X.Offset, 0, target_height),
		})
		tween:Play()
	end

	local function set_value(value, notify)
		if current_value ~= value then
			current_value = value
			render()
		end

		if notify and on_changed then
			on_changed(id, value)
		end
	end

	local function select_option(value)
		local selected = is_selected(value)

		if multiple then
			local next_value = if type(current_value) == "table" then table.clone(current_value) else {}
			next_value[value] = if blacklist == selected then true else nil
			set_value(next_value, true)
		else
			set_open(false)

			if clear then
				if on_changed then
					on_changed(id, value)
				end
			elseif not selected then
				set_value(value, true)
			end
		end
	end

	if settings.Values or #choices > 8 then
		search_box:GetPropertyChangedSignal("Text"):Connect(function()
			if is_open then
				search_query = string.lower(search_box.Text)
				apply_filter()
				update_scroll(visible_count * 20, list.Size.Y.Offset)
			end
		end)

		search_box.FocusLost:Connect(function(entered)
			if entered and is_open and not multiple then
				for index, option_btn in option_buttons do
					if option_btn.Visible then
						select_option(choices[index])
						break
					end
				end
			end
		end)
	end

	render()
	local refresh_options = true

	button.Activated:Connect(function()
		if is_open then
			set_open(false)
			return
		end

		if settings.Values then
			local values = settings.Values()
			local new_choices = get_values(values, settings.Start)

			local changed = #new_choices ~= #choices
			if not changed then
				for index, value in new_choices do
					if choices[index] ~= value then
						changed = true
						break
					end
				end
			end

			if changed then
				choices = new_choices
				refresh_options = true
			end
		end

		if refresh_options then
			local has_search = #choices > 8
			local existing = {}

			for _, option_btn in option_buttons do
				existing[option_btn.Name] = option_btn
			end

			table.clear(option_buttons)
			table.clear(search_labels)

			for index, value in choices do
				if has_search then
					search_labels[index] = string.lower(value)
				end

				local old_option_btn = existing[value]
				if old_option_btn then
					old_option_btn.LayoutOrder = index
					option_buttons[index] = old_option_btn
					existing[value] = nil
				else
					local option_btn = clone_option()
					option_buttons[index] = option_btn

					option_btn.Name = value
					Utils.BindMainColor(option_btn)
					option_btn.LayoutOrder = index
					option_btn.Parent = list

					if settings.Field or settings.Planter or settings.Drives then
						-- stylua: ignore
						local image = if settings.Field then FIELD_TEXTURES[value]
							elseif settings.Planter then PLANTER_TEXTURES[value]
							else DRIVES_TEXTURES[value]

						if image then
							local icon = Instance.new("ImageLabel")
							icon.BackgroundTransparency = 1
							icon.Image = image
							icon.Position = UDim2.new(0, if is_selected(value) then 20 else 5, 0.5, -7.5)
							icon.Size = UDim2.fromOffset(15, 15)
							icon.ZIndex = 2
							icon.Parent = option_btn
						end
					end

					-- stylua: ignore start
					option_btn.MouseEnter:Connect(function() option_btn.BackgroundTransparency = 0 end)
					option_btn.MouseLeave:Connect(function() option_btn.BackgroundTransparency = 1 end)
					-- stylua: ignore end

					option_btn.Activated:Connect(function()
						select_option(value)
					end)
				end
			end

			-- stylua: ignore
			for _, option_btn in existing do option_btn:Destroy() end
			refresh_options = false
			render()
		end

		if #choices > 0 then
			apply_filter()
			set_open(true)
		else
			local notify = __ATLAS_REQUIRE("@s/state").Notify
			if notify then notify(title, "No choices are available.", { Type = "warning" }) end
		end
	end)

	local events_map = Config.GetEvents(id)

	Config.BindUpdate(instance, id, function(new_value)
		if not clear then
			set_value(new_value)
		end
	end)
	local function close()
		set_open(false)
	end
	events_map.DropdownClose = close
	instance.Destroying:Once(function()
		if events_map.DropdownClose == close then
			events_map.DropdownClose = nil
		end
	end)

	instance.Parent = parent
	return instance
end
end

__ATLAS_MODS["@s/library/elements/folder"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")

local Services = __ATLAS_REQUIRE("@s/services")
local TweenService = Services.TweenService

local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddCorner = Utils.AddCorner
local AddPadding = Utils.AddPadding
local AddListLayout = Utils.AddListLayout

local folder_instance
local function clone_folder()
	if not folder_instance then
		local folder = Instance.new("Frame")
		folder_instance = folder

		folder.BackgroundColor3 = Utils.TabsBackColor
		folder.BackgroundTransparency = 1
		folder.BorderSizePixel = 0
		folder.ClipsDescendants = true
		folder.Size = UDim2.new(1, 0, 0, 23)
		AddCorner(folder, 4)

		local header = Instance.new("TextButton")
		header.AutoButtonColor = false
		header.BackgroundColor3 = Utils.FolderColor
		header.BorderSizePixel = 0
		header.ClipsDescendants = true
		header.Size = UDim2.new(1, 0, 0, 23)
		AddCorner(header, 4)
		header.Parent = folder

		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBold
		title.TextColor3 = Color3.fromRGB(200, 200, 200)
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Position = UDim2.fromOffset(9, 0)
		title.Size = UDim2.new(1, -38, 1, 0)
		title.Parent = header

		local indicator = Instance.new("ImageLabel")
		indicator.BackgroundTransparency = 1
		indicator.Image = Utils.Indicator
		indicator.Rotation = 180
		indicator.Position = UDim2.new(1, -25, 0, 1)
		indicator.Size = UDim2.fromOffset(20, 20)
		indicator.Parent = header

		local box = Instance.new("Frame")
		box.Name = "Box"
		box.BackgroundTransparency = 1
		box.ClipsDescendants = true
		box.Position = UDim2.fromOffset(0, 21)
		box.Size = UDim2.new(1, 0, 1, -21)
		box.Visible = false
		AddCorner(box, 4)
		AddListLayout(box, 4)
		AddPadding(box, { Top = 12, Left = 12 })
		box.Parent = folder
	end

	return (folder_instance











):Clone()
end

return function(
	tab,
	title,
	left_parent,
	right_parent,
	options
)
	local instance = clone_folder()
	local box = instance.Box
	local padding = box.UIPadding
	local layout = box.UIListLayout

	local header = instance.TextButton
	local ui_corner = header.UICorner
	local indicator = header.ImageLabel

	local right = if options then options.Right else nil
	local enabled = if options then options.Enabled else nil
	local enabled_when_desktop = if options then options.Enabled_D else nil

	header.TextLabel.Text = title
	instance.Parent = if State.Desktop and right then right_parent else left_parent

	local is_open = false
	local pushed_heights = {}
	setmetatable(pushed_heights, { __mode = "k" })

	local function tween_size(height, closing)
		local tween = TweenService:Create(instance, Utils.LayoutTween, {
			Size = UDim2.new(1, 0, 0, height),
			BackgroundTransparency = if closing then 1 else 0,
		})

		if closing then
			tween.Completed:Once(function(state)
				if state == Enum.PlaybackState.Completed and not is_open then
					box.Visible = false
					ui_corner.BottomLeftRadius = UDim.new(0, 4)
					ui_corner.BottomRightRadius = UDim.new(0, 4)
				end
			end)
		end

		tween:Play()
	end

	local refresh_folder

	local rows = ShowIf.Track(box, function()
		refresh_folder()
	end)

	local function get_open_height()
		local height = 21 + 10 + padding.PaddingTop.Offset + padding.PaddingBottom.Offset
		local visible_count = 0

		for _, child in box:GetChildren() do
			if child:IsA("GuiObject") then
				local target = rows.GetTargetHeight(child)
				if target ~= nil then
					height += pushed_heights[child] or target
					visible_count += 1
				end
			end
		end

		if visible_count > 1 then
			height += (visible_count - 1) * layout.Padding.Offset
		end

		return height
	end

	-- When config loads and all showifs change at once
	local refresh_pending = false

	refresh_folder = function()
		-- stylua: ignore
		if refresh_pending then return end
		refresh_pending = true

		task.defer(function()
			refresh_pending = false

			if is_open and instance.Parent then
				local height = get_open_height()
				rows.ApplyPending(true)
				tween_size(height)
			else
				rows.ApplyPending(false)
			end
		end)
	end

	local function SetChildHeight(child, height)
		rows.FinishTransition(child)
		pushed_heights[child] = height
		refresh_folder()
	end

	local function SetLayout(desktop)
		instance.Parent = if State.Desktop and right then right_parent else left_parent
	end

	local function SetOpen(open)
		-- stylua: ignore
		if is_open == open then return end
		is_open = open

		if open then
			box.Visible = true
			ui_corner.BottomLeftRadius = UDim.new(0, 0)
			ui_corner.BottomRightRadius = UDim.new(0, 0)
		end

		tween_size(if open then get_open_height() else 23, not open)

		TweenService:Create(indicator, Utils.Tween08, {
			Rotation = if open then 90 else 180,
		}):Play()
	end

	header.Activated:Connect(function()
		SetOpen(not is_open)
	end)

	if enabled or enabled_when_desktop and State.Desktop then
		SetOpen(true)
	end

	local hidden = false
	local filtered = false
	local on_availability_changed

	local function OnAvailabilityChanged(callback)
		on_availability_changed = callback
	end

	local function IsHidden()
		return hidden
	end

	local function SetFiltered(is_filtered)
		filtered = is_filtered
		instance.Visible = not hidden and not filtered
	end

	ShowIf.Bind(instance, options and options.ShowIf, function(visible)
		local changed = hidden == visible
		hidden = not visible
		instance.Visible = not hidden and not filtered

		if changed and on_availability_changed then
			on_availability_changed()
		end
	end)

	










	local Folder = {
		Instance = instance,
		Box = box,
		IsHidden = IsHidden,
		OnAvailabilityChanged = OnAvailabilityChanged,
		SetFiltered = SetFiltered,
		SetLayout = SetLayout,
		SetOpen = SetOpen,
		SetChildHeight = SetChildHeight,
	}

	if tab then
		table.insert(tab.Folders, Folder)
	end
	return Folder
end
end

__ATLAS_MODS["@s/library/elements/label"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local Utils = __ATLAS_REQUIRE("@s/library/utils")

local label_instance

return function(parent, text, id, options)
	if not label_instance then
		local label = Instance.new("TextLabel")
		label_instance = label

		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamMedium
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextSize = 13
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Size = UDim2.new(1, 0, 0, 17)
	end

	local label = label_instance:Clone()
	label.Text = text

	if id then
		Config.BindUpdate(label, id, function(new_text)
			if type(new_text) == "string" then
				label.Text = new_text
			end
		end)
	end

	local frame = label
	if options and options.Indent then
		frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Size = label.Size

		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = Utils.IndentIcon
		icon.Position = UDim2.fromOffset(5, 2.5)
		icon.Size = UDim2.fromOffset(12, 12)
		icon.Parent = frame

		label.Position = UDim2.fromOffset(22, 0)
		label.Size = UDim2.new(1, -22, 1, 0)
		label.Parent = frame
	end

	ShowIf.Bind(frame, options and options.ShowIf)
	frame.Parent = parent
	return label
end
end

__ATLAS_MODS["@s/library/elements/modal"] = function()
local Services = __ATLAS_REQUIRE("@s/services")
local GuiService = Services.GuiService

local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddCorner = Utils.AddCorner
local AddPadding = Utils.AddPadding
local AddListLayout = Utils.AddListLayout

local SetupWindow = __ATLAS_REQUIRE("@s/library/elements/window")
local CreateBarButton = __ATLAS_REQUIRE("@s/library/elements/button_bar")

local GAP = 8
local modal_instance

local function clone_modal()
	if not modal_instance then
		local frame = Instance.new("Frame")
		frame.Name = "Modal"
		frame.Active = true
		frame.BackgroundColor3 = Utils.ModalBackgroundColor
		frame.BorderSizePixel = 0
		frame.ClipsDescendants = true
		AddCorner(frame, 4)

		local box = Instance.new("ScrollingFrame")
		box.AutomaticCanvasSize = Enum.AutomaticSize.Y
		box.BackgroundTransparency = 1
		box.BorderSizePixel = 0
		box.CanvasSize = UDim2.new()
		box.ScrollBarThickness = 6
		box.ScrollingDirection = Enum.ScrollingDirection.Y
		box.Size = UDim2.fromScale(1, 1)

		local layout = AddListLayout(box, 4)
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center

		AddPadding(box, { Left = 10, Right = 10, Top = 35, Bottom = 10 })
		box.Parent = frame

		local search = Instance.new("TextBox")
		search.BackgroundColor3 = Utils.ObjectColor
		search.BorderSizePixel = 0
		search.ClearTextOnFocus = true
		search.Font = Enum.Font.GothamBold
		search.TextColor3 = Color3.new(1, 1, 1)
		search.TextSize = 13
		search.PlaceholderText = "Search"
		search.Text = ""
		search.Size = UDim2.fromOffset(150, 20)
		AddCorner(search, 4)
		AddPadding(search, { Bottom = 4 })
		search.Parent = box

		modal_instance = frame
	end

	return (modal_instance






):Clone()
end

--- Default min_size is 300x200
return function(parent, main_window, title, min_size)
	local main = clone_modal()
	local box = main.ScrollingFrame

	local size = Vector2.new(300, if main_window then main_window.AbsoluteSize.Y else 520)
	local window = SetupWindow(main, title, parent, size, min_size or Vector2.new(300, 200))
	local width = window.GetExpandedSize().X

	-- clamp within viewport
	local viewport = parent.AbsoluteSize
	local x = if main_window then main_window.AbsolutePosition.X + main_window.AbsoluteSize.X + GAP else GAP

	if x + width > viewport.X then
		x = math.max(8, viewport.X - width - GAP)
	end

	local y = if main_window then main_window.AbsolutePosition.Y + GuiService:GetGuiInset().Y else GAP
	main.Position = UDim2.fromOffset(x, y)
	main.Parent = parent

	local close_btn = CreateBarButton(window.Bar, "Close", UDim2.new(1, -90, 0, 3.5))
	close_btn.Activated:Once(function()
		main:Destroy()
	end)

	return {
		Instance = main,
		Box = box,
		Bar = window.Bar,
	}
end
end

__ATLAS_MODS["@s/library/elements/slider"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local GetSliderValue = Config.GetSliderValue

local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddCorner = Utils.AddCorner

local TEXT_BOX_WIDTH = 56
local slider_instance

local function clone_slider()
	if not slider_instance then
		local frame = Instance.new("Frame")
		slider_instance = frame

		frame.BackgroundColor3 = Utils.ObjectColor
		frame.BorderSizePixel = 0
		frame.Size = UDim2.new(1, -15, 0, 20)
		AddCorner(frame, 4)

		local indicator = Instance.new("Frame")
		indicator.BackgroundColor3 = Utils.ObjectLightColor
		indicator.BorderSizePixel = 0
		indicator.Size = UDim2.fromOffset(0, 20)
		AddCorner(indicator, 4)
		indicator.Parent = frame

		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBold
		title.TextColor3 = Color3.fromRGB(200, 200, 200)
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Position = UDim2.new(0, 0, 0.5, -10)
		title.Size = UDim2.fromOffset(0, 20)
		title.Parent = frame

		local value = title:Clone()
		value.Name = "Value"
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.Text = "0"
		value.Position = UDim2.new(1, -50, 0.5, -10)
		value.Size = UDim2.fromOffset(45, 20)
		value.Parent = frame

		local drag_frame = Instance.new("Frame")
		drag_frame.Name = "Drag"
		drag_frame.BackgroundTransparency = 1
		drag_frame.Size = UDim2.fromScale(1, 1)
		drag_frame.Parent = frame

		local drag = Instance.new("UIDragDetector")
		drag.ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset
		drag.DragStyle = Enum.UIDragDetectorDragStyle.TranslateLine
		drag.Parent = drag_frame

		local input = Instance.new("TextBox")
		input.BackgroundColor3 = Utils.ObjectLightColor
		input.BorderSizePixel = 0
		input.ClearTextOnFocus = false
		input.Font = title.Font
		input.TextColor3 = title.TextColor3
		input.TextSize = title.TextSize
		input.Size = UDim2.fromOffset(TEXT_BOX_WIDTH - 4, 16)
		input.Position = UDim2.new(1, -TEXT_BOX_WIDTH + 2, 0, 2)
		AddCorner(input, 4)
		input.Parent = frame
	end

	return (slider_instance










):Clone()
end

return function(
	parent,
	title,
	id,
	min,
	max,
	initial_value,
	on_changed,
	options
)
	local instance = clone_slider()
	local indicator = instance.Frame
	local value_label = instance.Value

	local drag_frame = instance.Drag
	local text_box = instance.TextBox

	local title_label = instance.Title
	title_label.Text = `   {title}`

	local indent = if options then options.Indent else nil
	local scale = if options then options.Scale else nil
	local step = if options then options.Step else nil

	local current_value = nil
	local current_ratio = 0

	local function apply_indicator_size()
		if scale then
			indicator.Size = UDim2.new(current_ratio, drag_frame.Size.X.Offset * current_ratio, 0, 20)
		else
			indicator.Size = UDim2.fromOffset(current_ratio * drag_frame.AbsoluteSize.X, 20)
		end
	end

	local function set_value(value, notify)
		-- stylua: ignore start
		local rounded = GetSliderValue(value, min, max, step)
		if rounded == current_value then return end
		-- stylua: ignore end

		current_value = rounded
		value_label.Text = tostring(rounded)
		text_box.Text = value_label.Text

		local ratio = if rounded == max then 1 else math.clamp((rounded - min) / (max - min), 0, 1)
		current_ratio = ratio
		apply_indicator_size()

		if notify and on_changed then
			on_changed(id, rounded)
		end
	end

	local drag = drag_frame.UIDragDetector
	local drag_start, size_start

	drag.DragStart:Connect(function()
		drag_start = drag_frame.AbsolutePosition.X
		size_start = drag_frame.AbsoluteSize.X
	end)

	drag.DragContinue:Connect(function(position)
		if drag_start and size_start and size_start > 0 then
			local progress = math.clamp((position.X - drag_start) / size_start, 0, 1)
			set_value(min + progress * (max - min), true)
		end
	end)

	text_box.FocusLost:Connect(function()
		local value = tonumber(text_box.Text)
		if value and math.abs(value) < math.huge then
			set_value(value, true)
		end
		text_box.Text = value_label.Text
	end)

	if not scale then
		drag_frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply_indicator_size)
	end
	set_value(initial_value)

	if not (options and options.NoTextBox) then
		local function update_textbox(new_value)
			local show = new_value == true
			drag_frame.Size = UDim2.new(1, if show then -TEXT_BOX_WIDTH - 2 else 0, 1, 0)

			value_label.Visible = not show
			text_box.Visible = show
			apply_indicator_size()
		end

		update_textbox(Config.State.slider_text_boxes)
		instance.Destroying:Once(Config.Subscribe("slider_text_boxes", update_textbox))
	end

	Config.BindUpdate(instance, id, function(new_value)
		if type(new_value) == "number" then
			set_value(new_value)
		end
	end)

	local row = instance
	if indent then
		row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = instance.Size

		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = Utils.IndentIcon
		icon.Position = UDim2.fromOffset(5, 4)
		icon.Size = UDim2.fromOffset(12, 12)
		icon.Parent = row

		instance.Position = UDim2.fromOffset(22, 0)
		instance.Size = UDim2.new(1, -22, 1, 0)
		instance.Parent = row
	end

	ShowIf.Bind(row, options and options.ShowIf)
	row.Parent = parent
	return row
end
end

__ATLAS_MODS["@s/library/elements/space"] = function()
local space_instance

return function(parent, height)
	if not space_instance then
		local space = Instance.new("Frame")
		space_instance = space

		space.BackgroundTransparency = 1
		space.Size = UDim2.new(1, 0, 0, 20)
	end

	local space = space_instance:Clone()
	if height then
		space.Size = UDim2.new(1, 0, 0, height)
	end

	space.Parent = parent
	return space
end
end

__ATLAS_MODS["@s/library/elements/switch"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local Cache = __ATLAS_REQUIRE("@s/remotes").Cache
local TweenService = __ATLAS_REQUIRE("@s/services").TweenService

local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.State

local CreateConfirm = __ATLAS_REQUIRE("@s/library/features/confirm")
local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddCorner = Utils.AddCorner

local GROUP_ID = 3982592
local switch_instance

local function clone_switch()
	if not switch_instance then
		local frame = Instance.new("Frame")
		switch_instance = frame

		frame.BackgroundTransparency = 1
		frame.Size = UDim2.new(1, -20, 0, 20)

		local switch = Instance.new("TextButton")
		switch.AutoButtonColor = false
		switch.BackgroundTransparency = 0.4
		switch.BorderSizePixel = 0
		switch.Font = Enum.Font.SourceSans
		switch.TextColor3 = Color3.new(1, 1, 1)
		switch.TextSize = 18
		switch.Size = UDim2.fromOffset(20, 20)
		AddCorner(switch, 4)
		switch.Parent = frame

		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamMedium
		label.TextColor3 = Color3.fromRGB(200, 200, 200)
		label.TextSize = 13
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Position = UDim2.fromOffset(25, 0)
		label.Size = UDim2.fromOffset(0, 20)
		label.Parent = switch
	end

	return (switch_instance




):Clone()
end

return function(
	parent,
	title,
	id,
	initial_value,
	on_changed,
	options
)
	local instance = clone_switch()
	local enabled = initial_value == true

	local confirm_msg = if options then options.Confirm else nil
	local confirm_on = if options then options.ConfirmOn else nil
	local confirm = if confirm_msg then CreateConfirm(title, confirm_msg, confirm_on) else nil

	local text_btn = instance.TextButton
	Utils.BindMainColor(text_btn)

	local text_label = text_btn.TextLabel
	text_label.Text = title

	local indent = if options then options.Indent else nil
	local tooltip = if options then options.Tooltip else nil
	local settings_action = if options then options.Settings else nil

	if indent then
		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = Utils.IndentIcon
		icon.Position = UDim2.fromOffset(5, 4)
		icon.Size = UDim2.fromOffset(12, 12)
		icon.Parent = instance
		text_btn.Position = UDim2.fromOffset(22, 0)
	end

	local label_hit = Instance.new("TextButton")
	label_hit.Name = "LabelHit"
	label_hit.AutoButtonColor = false
	label_hit.BackgroundTransparency = 1
	label_hit.BorderSizePixel = 0
	label_hit.Text = ""
	local hit_x = if indent then 45 else 23
	local hit_right = if settings_action and tooltip then 44 elseif settings_action or tooltip then 22 else 0
	label_hit.Position = UDim2.fromOffset(hit_x, 0)
	label_hit.Size = UDim2.new(1, -hit_x - hit_right, 1, 0)
	label_hit.Parent = instance

	if tooltip then
		local indicator = Instance.new("ImageButton")
		indicator.AutoButtonColor = false
		indicator.BackgroundTransparency = 1
		indicator.Image = "rbxassetid://10723415903"
		indicator.ImageTransparency = 0.5
		indicator.Position = UDim2.new(1, if settings_action then -39 else -15, 0, 2.5)
		indicator.Size = UDim2.fromOffset(15, 15)
		indicator.Parent = instance

		indicator.Activated:Connect(function()
			local notify = assert(State.Notify)
			notify(title, tooltip)
		end)
	end

	if settings_action then
		local label_x = if indent then 47 else 25
		local right_inset = if tooltip then 43 else 24
		text_label.Position = UDim2.fromOffset(label_x, 0)
		text_label.Size = UDim2.new(1, -label_x - right_inset, 0, 20)
		text_label.Parent = instance

		local button = Instance.new("TextButton")
		button.AutoButtonColor = false
		button.BackgroundColor3 = Utils.ObjectColor
		button.BackgroundTransparency = 0.35
		button.BorderSizePixel = 0
		button.Text = ""
		button.Position = UDim2.new(1, -13, 0, 0)
		button.Size = UDim2.fromOffset(20, 20)
		AddCorner(button, 4)
		button.Parent = instance

		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Image = Utils.SettingsIcon
		image.ImageColor3 = Color3.fromRGB(200, 200, 200)
		image.Position = UDim2.fromOffset(3, 3)
		image.Size = UDim2.fromOffset(14, 14)
		image.Parent = button

		button.Activated:Connect(function()
			Config.RunAction(settings_action)
		end)

		button.MouseEnter:Connect(function()
			TweenService:Create(button, Utils.Tween16, {
				BackgroundColor3 = Utils.ObjectLightColor,
				BackgroundTransparency = 0,
			}):Play()
		end)

		button.MouseLeave:Connect(function()
			TweenService:Create(button, Utils.Tween16, {
				BackgroundColor3 = Utils.ObjectColor,
				BackgroundTransparency = 0.35,
			}):Play()
		end)
	end

	-- stylua: ignore
	local function render() text_btn.Text = if enabled then utf8.char(10003) else "" end
	render()

	local function can_enable()
		if not options then
			return true
		end

		local message

		if options.Cannon and not StateConfig.cannon then
			message = "You must enable the red cannon"
		elseif options.Bee then
			local col = Config.Values["hive_slot_col"]
			local row = Config.Values["hive_slot_row"]
			if type(col) ~= "number" or type(row) ~= "number" or col < 1 or col > 5 or row < 1 or row > 10 then
				message = "Select a hive bee slot first (Select Position)"
			end
		elseif options.Group then
			local ok, data = pcall(Cache)
			if not ok or type(data) ~= "table" or type(data.Groups) ~= "table" then
				if State.Notify then
					State.Notify(title, "Group membership unavailable. Try again later.", { Type = "warning" })
				end
				return false
			end
			local joined

			for _, group in data.Groups do
				if group == GROUP_ID then
					joined = true
					break
				end
			end

			if not joined then
				message = "You must join the bss group"
			end
		end

		if message then
			local notify = assert(State.Notify)
			notify(title, message, { Type = "warning" })
			return false
		end

		return true
	end

	local function set_value(value, notify)
		if enabled == value or value and notify and not can_enable() then
			return
		end

		enabled = value
		render()

		if notify and on_changed then
			on_changed(id, enabled)
		end
	end

	local function toggle()
		local value = not enabled
		if not confirm or confirm(value) then
			set_value(value, true)
		end
	end

	text_btn.Activated:Connect(toggle)
	label_hit.Activated:Connect(toggle)

	Config.BindUpdate(instance, id, function(new_value)
		if type(new_value) == "boolean" then
			set_value(new_value)
		end
	end)

	ShowIf.Bind(instance, options and options.ShowIf)
	instance.Parent = parent
	return instance
end
end

__ATLAS_MODS["@s/library/elements/tab"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local TweenService = __ATLAS_REQUIRE("@s/services").TweenService

local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddCorner = Utils.AddCorner
local AddPadding = Utils.AddPadding
local AddListLayout = Utils.AddListLayout

local PAGE_LEFT = 95
local PAGE_TOP = 30
local NAV_HEIGHT = 23



















local tab_btn_instance
local tab_page_instance

local nav_row_instance
local nav_button_instance

local function clone_tab_button()
	if tab_btn_instance then
		return tab_btn_instance:Clone()
	end

	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	button.BackgroundTransparency = 0.96
	button.BorderSizePixel = 0
	button.Text = ""
	button.Size = UDim2.new(1, 0, 0, 23)
	AddCorner(button, 4)

	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromOffset(6, 6)
	icon.Size = UDim2.fromOffset(12, 12)
	icon.Parent = button

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextColor3 = Color3.fromRGB(237, 237, 237)
	title.TextSize = 11.5
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.fromOffset(22, 0)
	title.Size = UDim2.new(1, -24, 1, 0)
	title.Parent = button

	tab_btn_instance = button
	return button:Clone()
end

local function clone_tab_page()
	if tab_page_instance then
		return tab_page_instance:Clone()
	end

	local tab = Instance.new("ScrollingFrame")
	tab.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tab.BackgroundTransparency = 1
	tab.BorderSizePixel = 0
	tab.CanvasSize = UDim2.new()
	tab.ScrollBarThickness = 5
	tab.ScrollBarImageTransparency = 1
	tab.ScrollingDirection = Enum.ScrollingDirection.Y
	tab.VerticalScrollBarInset = Enum.ScrollBarInset.None
	tab.Position = UDim2.fromOffset(PAGE_LEFT, PAGE_TOP)
	tab.Size = UDim2.new(1, -PAGE_LEFT, 1, -PAGE_TOP)
	AddPadding(tab, { Bottom = 5 })

	local box = Instance.new("Frame")
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.Size = UDim2.new(1, -5, 1, 0)
	AddListLayout(box, 5)
	box.Parent = tab

	tab_page_instance = tab
	return tab:Clone()
end

local function clone_nav_row()
	if nav_row_instance then
		return nav_row_instance:Clone()
	end

	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.ClipsDescendants = true
	row.Position = UDim2.fromOffset(PAGE_LEFT, PAGE_TOP)
	row.Size = UDim2.new(1, -PAGE_LEFT - 5, 0, NAV_HEIGHT)
	row.Visible = false
	AddListLayout(row, 4).FillDirection = Enum.FillDirection.Horizontal

	nav_row_instance = row
	return row:Clone()
end

local function clone_nav_button()
	if nav_button_instance then
		return nav_button_instance:Clone()
	end

	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.AutomaticSize = Enum.AutomaticSize.X
	button.BackgroundColor3 = Utils.FolderColor
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = Color3.fromRGB(237, 237, 237)
	button.TextSize = 12
	button.Size = UDim2.fromOffset(0, NAV_HEIGHT)
	AddCorner(button, 4)
	AddPadding(button, { Left = 9, Right = 9 })

	nav_button_instance = button
	return button:Clone()
end

local function tween_button(target, transparency)
	-- Search has no sidebar button
	if not target.Parent then
		return
	end

	TweenService:Create(target, Utils.Tween16, {
		BackgroundTransparency = transparency,
	}):Play()
end

return function(ui, title, icon, use_right, use_nav_bar)
	local button = clone_tab_button()
	button.TextLabel.Text = title
	button.ImageLabel.Image = icon or ""
	button.Parent = ui.TabButtons

	local tabs = ui.Tabs
	local tab_num = #tabs + 1

	local row = if use_nav_bar then clone_nav_row() else nil
	local page_top = if row then PAGE_TOP + NAV_HEIGHT + 4 else PAGE_TOP

	if row then
		row.Parent = ui.Main
	end

	local folders = {}
	local folder_groups = {}
	local nav_groups = {}
	local selected_group

	local left_page = clone_tab_page()
	left_page.Position = UDim2.fromOffset(PAGE_LEFT, page_top)
	left_page.Size = UDim2.new(1, -PAGE_LEFT, 1, -page_top)
	left_page.Visible = false
	left_page.Parent = ui.Main
	local right_page

	if use_right then
		right_page = clone_tab_page()
		right_page.Visible = false
		right_page.Parent = ui.Main
	end

	button.MouseEnter:Connect(function()
		local sel = State.SelectedTab
		if not sel or sel.Index ~= tab_num then
			tween_button(button, 0.9)
		end
	end)

	button.MouseLeave:Connect(function()
		local sel = State.SelectedTab
		if not sel or sel.Index ~= tab_num then
			tween_button(button, 0.96)
		end
	end)

	local function SetLayout(desktop)
		if not right_page then
			return
		end

		local use_columns = desktop == true
		local half_sidebar = PAGE_LEFT / 2
		left_page.Size = if use_columns
			then UDim2.new(0.5, -half_sidebar, 1, -page_top)
			else UDim2.new(1, -PAGE_LEFT, 1, -page_top)

		right_page.Position = UDim2.new(0.5, half_sidebar, 0, page_top)
		right_page.Size = UDim2.new(0.5, -half_sidebar, 1, -page_top)
		right_page.Visible = left_page.Visible and use_columns

		for _, folder in folders do
			folder.SetLayout(use_columns)
		end
	end

	local function select_group(group)
		-- stylua: ignore start
		if selected_group == group then return end
		selected_group = group
		-- stylua: ignore end

		for _, grp in nav_groups do
			local selected = group == grp
			grp.Button.BackgroundColor3 = if selected then Utils.ObjectLightColor else Utils.FolderColor
			grp.Button.BackgroundTransparency = 0

			for _, folder in grp.Folders do
				folder.SetFiltered(not selected)
			end
		end

		left_page.CanvasPosition = Vector2.new()
		if right_page then
			right_page.CanvasPosition = Vector2.new()
		end
	end

	local function select_first_available()
		for _, group in nav_groups do
			if group.Button.Visible then
				select_group(group)
				return
			end
		end

		select_group(nil)
	end

	local function AddNavGroup(group_title, group_folders)
		local button = clone_nav_button()
		button.Text = group_title
		button.Parent = row

		local group = { Button = button, Folders = group_folders }
		table.insert(nav_groups, group)

		button.MouseEnter:Connect(function()
			if selected_group ~= group then
				TweenService:Create(button, Utils.Tween16, {
					BackgroundColor3 = Utils.ObjectLightColor,
					BackgroundTransparency = 0.3,
				}):Play()
			end
		end)

		button.MouseLeave:Connect(function()
			if selected_group ~= group then
				TweenService:Create(button, Utils.Tween16, {
					BackgroundColor3 = Utils.FolderColor,
					BackgroundTransparency = 0,
				}):Play()
			end
		end)

		local function refresh_group()
			local available = false
			for _, folder in group_folders do
				if not folder.IsHidden() then
					available = true
					break
				end
			end

			button.Visible = available
			if (not available and selected_group == group) or (available and not selected_group) then
				select_first_available()
			end
		end

		for _, folder in group_folders do
			folder_groups[folder] = group
			folder.SetFiltered(true)
			folder.OnAvailabilityChanged(refresh_group)
		end
		refresh_group()

		button.Activated:Connect(function()
			select_group(group)
		end)
	end

	local function SelectGroup(folder)
		local group = folder_groups[folder]

		if group and not folder.IsHidden() then
			select_group(group)
		end
	end

	local function SetVisible(visible)
		if row then
			row.Visible = visible
		end

		if right_page then
			right_page.Visible = visible and State.Desktop == true
		end

		left_page.Visible = visible
		tween_button(button, if visible then 0.85 else 0.96)
	end

	local function Select()
		local sel = State.SelectedTab
		SetLayout(State.Desktop)

		if sel then
			if sel.Index ~= tab_num then
				local prev_tab = tabs[sel.Index]

				if prev_tab then
					prev_tab.SetVisible(false)
				end
			end

			sel.Name = title
			sel.Index = tab_num
		else
			State.SelectedTab = {
				Name = title,
				Index = tab_num,
			}
		end

		SetVisible(true)
	end

	-- stylua: ignore
	-- 1 instead of 0 to skip search tab
	if #tabs == 1 then Select() end
	button.Activated:Connect(Select)

	













	local Tab = {
		Folders = folders,
		Button = button,
		Left = left_page,
		Right = right_page,

		AddNavGroup = AddNavGroup,
		SelectGroup = SelectGroup,

		SetVisible = SetVisible,
		SetLayout = SetLayout,
		Select = Select,
	}

	SetLayout(State.Desktop)
	table.insert(tabs, Tab)
	return Tab
end
end

__ATLAS_MODS["@s/library/elements/textbox"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")

local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddCorner = Utils.AddCorner
local textbox_instance

local function clone_textbox()
	if not textbox_instance then
		local frame = Instance.new("Frame")
		textbox_instance = frame

		frame.BackgroundColor3 = Utils.ObjectColor
		frame.BorderSizePixel = 0
		frame.Size = UDim2.new(1, -15, 0, 20)
		AddCorner(frame, 4)

		local textbox = Instance.new("TextBox")
		textbox.BackgroundTransparency = 1
		textbox.ClearTextOnFocus = false
		textbox.Font = Enum.Font.GothamBold
		textbox.MultiLine = false
		textbox.PlaceholderColor3 = Color3.fromRGB(200, 200, 200)
		textbox.TextColor3 = Color3.fromRGB(200, 200, 200)
		textbox.TextSize = 13
		textbox.TextXAlignment = Enum.TextXAlignment.Left
		textbox.Text = ""
		textbox.Position = UDim2.fromOffset(10, 0)
		textbox.Size = UDim2.new(1, -10, 1, 0)
		textbox.Parent = frame
	end

	return (textbox_instance


):Clone()
end

return function(
	parent,
	placeholder,
	id,
	initial_value,
	on_changed,
	options
)
	local instance = clone_textbox()
	local textbox = instance.TextBox

	local width = if options then options.Width else nil
	local number_mode = if options then options.Number else nil
	local clear_mode = if options then options.Clear else nil

	if width then
		instance.Size = UDim2.fromOffset(width, 20)
	end

	local text = if initial_value == nil then "" else tostring(initial_value)

	local function render_text(editing)
		textbox.Text = if editing then text
			elseif text == "" then placeholder
			elseif Config.ExcludedFromExport[id] then `{placeholder}: ••••••••`
			else `{placeholder}: {text}`
	end

	-- stylua: ignore start
	render_text(false)
	textbox.Focused:Connect(function() render_text(true) end)
	-- stylua: ignore end

	textbox.FocusLost:Connect(function()
		local value = if number_mode then tonumber(textbox.Text) else textbox.Text
		if value and (type(value) ~= "number" or math.abs(value) < math.huge) then
			text = tostring(value)
			if on_changed then
				on_changed(id, value)
			end
		end

		-- stylua: ignore
		if clear_mode then text = "" end
		render_text(false)
	end)

	Config.BindUpdate(instance, id, function(new_value)
		if clear_mode then
			return
		end

		if new_value == nil then
			text = ""
		elseif number_mode then
			local parsed = tonumber(new_value)
			text = if parsed then tostring(parsed) else ""
		else
			text = tostring(new_value)
		end

		render_text(textbox:IsFocused())
	end)

	local frame = instance
	if options and options.Indent then
		frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Size = if width then UDim2.fromOffset(width + 22, 20) else instance.Size

		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = Utils.IndentIcon
		icon.Position = UDim2.fromOffset(5, 4)
		icon.Size = UDim2.fromOffset(12, 12)
		icon.Parent = frame

		instance.Position = UDim2.fromOffset(22, 0)
		instance.Size = UDim2.new(1, -22, 1, 0)
		instance.Parent = frame
	end

	ShowIf.Bind(frame, options and options.ShowIf)
	frame.Parent = parent
	return frame
end
end

__ATLAS_MODS["@s/library/elements/window"] = function()
local TweenService = __ATLAS_REQUIRE("@s/services").TweenService
local CreateBar = __ATLAS_REQUIRE("@s/library/elements/bar")
local Utils = __ATLAS_REQUIRE("@s/library/utils")

local function clamp_size(viewport, minimum_size, size)
	local max_width = math.max(120, viewport.X - 16)
	local max_height = math.max(120, viewport.Y - 16)
	local min_width = math.min(minimum_size.X, max_width)
	local min_height = math.min(minimum_size.Y, max_height)

	-- stylua: ignore
	return Vector2.new(
		math.clamp(size.X, min_width, max_width),
		math.clamp(size.Y, min_height, max_height)
	)
end






return function(
	window,
	title,
	viewport,
	initial_size,
	minimum_size,
	options
)
	local expanded_size = clamp_size(viewport.AbsoluteSize, minimum_size, initial_size)
	local collapsed = false

	local function window_size()
		return UDim2.fromOffset(expanded_size.X, if collapsed then 25 else expanded_size.Y)
	end

	local on_size_changed = if options then options.OnSizeChanged else nil
	window.Size = window_size()

	local resize = Instance.new("Frame")
	resize.AnchorPoint = Vector2.new(1, 1)
	resize.BackgroundTransparency = 1
	resize.Position = UDim2.fromScale(1, 1)
	resize.Size = UDim2.fromOffset(20, 20)
	resize.Parent = window

	local Bar, SetCollapsed = CreateBar(window, title, function(is_collapsed)
		collapsed = is_collapsed
		resize.Visible = not collapsed

		local tween = TweenService:Create(window, Utils.Tween10, {
			Size = window_size(),
		})

		tween:Play()
		return tween
	end, if options and options.PreviewDrag then viewport else nil)

	local function SetSize(width, height)
		expanded_size = clamp_size(viewport.AbsoluteSize, minimum_size, Vector2.new(width, height))
		window.Size = window_size()

		-- stylua: ignore
		if on_size_changed then on_size_changed(expanded_size) end
		return expanded_size
	end

	local drag = Instance.new("UIDragDetector")
	drag.ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset
	drag.Parent = resize

	local drag_start
	local size_start

	drag.DragStart:Connect(function(position)
		drag_start = position
		size_start = window.AbsoluteSize
	end)

	drag.DragContinue:Connect(function(position)
		local size = size_start + (position - drag_start)
		SetSize(size.X, size.Y)
	end)

	local function GetExpandedSize()
		return expanded_size
	end

	return {
		Bar = Bar,
		SetCollapsed = SetCollapsed,

		SetSize = SetSize,
		GetExpandedSize = GetExpandedSize,
	}
end
end

__ATLAS_MODS["@s/library/features/confirm"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")



return function(title, message, mode)
	local expires_at = 0
	local pending_text
	local pending_value

	return function(value)
		if (mode == "Enable" and value == false) or (mode == "Disable" and value == true) then
			expires_at = 0
			return true
		end

		local text = if type(message) == "function" then message() else message
		local now = os.clock()

		if now < expires_at and pending_text == text and pending_value == value then
			expires_at = 0
			return true
		end

		expires_at = now + 4
		pending_text = text
		pending_value = value
		local notify = assert(State.Notify)
		notify(title, text, { Type = "warning" })
		return false
	end
end
end

__ATLAS_MODS["@s/library/features/console"] = function()
local SetupWindow = __ATLAS_REQUIRE("@s/library/elements/window")
local Prefabs = __ATLAS_REQUIRE("@s/library/features/console/prefabs")
local CreateOutput = __ATLAS_REQUIRE("@s/library/features/console/output")

local Services = __ATLAS_REQUIRE("@s/services")
local GuiService = Services.GuiService
local GAP = 8











return function(parent, main_window)
	local console = Prefabs.CreateConsole()
	local main = console.Main

	local size = Vector2.new(450, main_window.AbsoluteSize.Y)
	local window = SetupWindow(main, "Atlas Console", parent, size, Vector2.new(300, 180))

	local output = CreateOutput(console.Box, console.Layout)
	console.CopyButton.Activated:Connect(output.Copy)
	console.ClearButton.Activated:Connect(output.Clear)

	local function Toggle()
		if main.Visible then
			main.Visible = false
		else
			local size = window.SetSize(window.GetExpandedSize().X, main_window.AbsoluteSize.Y)
			local width = size.X

			-- clamp within viewport
			local viewport = parent.AbsoluteSize
			local right = main_window.AbsolutePosition.X + main_window.AbsoluteSize.X + GAP
			local x = math.clamp(right, GAP, math.max(GAP, viewport.X - width - GAP))

			main.Position = UDim2.fromOffset(x, main_window.AbsolutePosition.Y + GuiService:GetGuiInset().Y)
			main.Visible = true
		end
	end

	local Console = {
		Toggle = Toggle,

		Log = output.Log,
		Warn = output.Warn,
		Error = output.Error,
		Table = output.Table,
		Status = output.Status,
		GetRecentLines = output.GetRecentLines,
	}

	main.Parent = parent
	return Console
end
end

__ATLAS_MODS["@s/library/features/console/output"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local RunService = __ATLAS_REQUIRE("@s/services").RunService

local Serializer = __ATLAS_REQUIRE("@s/utils/leopard-syn")
local Prefabs = __ATLAS_REQUIRE("@s/library/features/console/prefabs")

local MAX_LOG_ROWS = 30
local INFO_COLOR = Color3.new(1, 1, 1)
local WARN_COLOR = Color3.fromRGB(255, 230, 30)
local ERROR_COLOR = Color3.fromRGB(255, 0, 0)
local TABLE_COLOR = Color3.fromRGB(200, 200, 255)

local function format_values(...)
	-- stylua: ignore start
	local count = select("#", ...)
	if count == 1 then return tostring((...)) end
	-- stylua: ignore end

	local values = table.create(count)

	for index = 1, count do
		values[index] = tostring(select(index, ...))
	end

	return table.concat(values, " ")
end

return function(box, layout)
	local label_pool = {}
	local log_queue = {}

	local status_label
	local status_text
	local status_print = false

	local function create_label()
		return table.remove(label_pool) or Prefabs.CloneLogLabel()
	end

	local pinned = true
	local scroll_pending = false

	local function is_scrolled_to_bottom()
		return box.CanvasPosition.Y >= box.AbsoluteCanvasSize.Y - box.AbsoluteWindowSize.Y - 1
	end

	box:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		pinned = is_scrolled_to_bottom()
	end)

	local function scroll_to_bottom()
		if scroll_pending then
			return
		end

		scroll_pending = true
		RunService.Heartbeat:Once(function()
			scroll_pending = false
			local bottom = math.max(0, layout.AbsoluteContentSize.Y - box.AbsoluteWindowSize.Y)
			box.CanvasPosition = Vector2.new(box.CanvasPosition.X, bottom)
			pinned = true
		end)
	end

	local function should_follow()
		return pinned or is_scrolled_to_bottom()
	end

	local function clear()
		for _, label in log_queue do
			label.Parent = nil
			table.insert(label_pool, label)
		end
		table.clear(log_queue)

		if status_label then
			status_label.Parent = nil
			table.insert(label_pool, status_label)
			status_label = nil

			status_text = nil
			status_print = false
		end
	end

	local function get_recent_lines(limit)
		local max_n = if type(limit) == "number" and limit > 0 then math.floor(limit) else #log_queue
		local start_i = math.max(1, #log_queue - max_n + 1)
		local out = {}

		for i = start_i, #log_queue do
			local text = string.gsub(log_queue[i].Text, '<font color="[^"]+">', "")
			text = string.gsub(text, "</font>", "")
			table.insert(out, text)
		end

		return out
	end

	local function copy()
		local notify = assert(State.Notify)
		local lines = get_recent_lines()

		if #lines == 0 then
			notify("Console", "There is nothing to copy", { Type = "warning" })
			return
		end

		local ok, err = pcall(setclipboard, table.concat(lines, "\n"))
		if ok then
			notify("Console", "Console output copied", { Type = "success" })
		else
			notify("Console", `Copy failed: {err}`, { Type = "error" })
		end
	end

	local function append_lines(lines, color)
		local should_scroll = should_follow()
		local next_order = if #log_queue == 0 then 1 else log_queue[#log_queue].LayoutOrder + 1

		for _, line in lines do
			local old = if #log_queue == MAX_LOG_ROWS then table.remove(log_queue, 1) else nil
			local label = old or create_label()

			label.LayoutOrder = next_order
			next_order += 1

			label.TextColor3 = color
			label.Text = line

			-- stylua: ignore
			if not old then label.Parent = box end
			table.insert(log_queue, label)
		end

		if status_label then
			status_label.LayoutOrder = next_order
		end

		if should_scroll then
			scroll_to_bottom()
		end
	end

	local function print(message_type, color, ...)
		local timestamp = `[{os.date("%X")}] [{message_type}] `
		local lines = format_values(...):split("\n")
		lines[1] = timestamp .. lines[1]
		append_lines(lines, color)
	end

	local function table_print(...)
		-- stylua: ignore start
		local count = select("#", ...)
		if count == 0 then return end
		-- stylua: ignore end

		local timestamp = `[{os.date("%X")}] [Table] `
		local lines = {}

		for index = 1, count do
			local value = select(index, ...)
			local serialized = tostring(if type(value) == "table" then Serializer.Serialize(value) else value)
			local chunk = serialized:split("\n")
			chunk[1] = timestamp .. chunk[1]

			if #chunk >= MAX_LOG_ROWS then
				-- Keep only the last MAX_LOG_ROWS lines
				table.move(chunk, #chunk - MAX_LOG_ROWS + 1, #chunk, 1, lines)
			else
				local drop = math.max(0, #lines + #chunk - MAX_LOG_ROWS)
				local keep = #lines - drop

				if drop > 0 then
					-- Shift the old lines to keep to the front
					table.move(lines, drop + 1, #lines, 1)
				end

				-- Add the new chunk to the end
				table.move(chunk, 1, #chunk, keep + 1, lines)
			end
		end

		append_lines(lines, TABLE_COLOR)
	end

	--- `ignore = true` means the label will be replaced and will not be in history.
	local function status(ignore, ...)
		local output = format_values(...)
		if status_label and status_text == output then
			status_print = not ignore
			return
		end

		if status_print and status_text then
			print("Info", INFO_COLOR, status_text)
		end

		local label = status_label or create_label()
		if not status_label then
			label.LayoutOrder = if #log_queue == 0 then 1 else log_queue[#log_queue].LayoutOrder + 1
			label.TextColor3 = INFO_COLOR
			status_label = label
		end

		label.Text = output
		status_print = not ignore
		status_text = output

		if not label.Parent then
			local should_scroll = should_follow()
			label.Parent = box

			if should_scroll then
				scroll_to_bottom()
			end
		end
	end

	-- stylua: ignore
	return {
		Clear = clear,
		Copy = copy,
		GetRecentLines = get_recent_lines,
		Log = function(...) print("Info", INFO_COLOR, ...) end,
		Warn = function(...) print("Warn", WARN_COLOR, ...) end,
		Error = function(...) print("Error", ERROR_COLOR, ...) end,
		Table = table_print,
		Status = status,
	}
end
end

__ATLAS_MODS["@s/library/features/console/prefabs"] = function()
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local CreateBarButton = __ATLAS_REQUIRE("@s/library/elements/button_bar")

local log_label_instance

local function create_action_button(parent, name, x)
	local button = CreateBarButton(parent, name, UDim2.fromOffset(x, 2))
	button.Name = name .. "Button"
	button.BackgroundTransparency = 0
	button.Size = UDim2.fromOffset(60, 20)
	return button
end

local function CreateConsole()
	local main = Instance.new("Frame")
	main.Active = true
	main.BackgroundColor3 = Utils.BackgroundColor
	main.BackgroundTransparency = 0.05
	main.BorderSizePixel = 0
	main.ClipsDescendants = true
	main.Visible = false
	Utils.AddCorner(main, 5)

	local controls = Instance.new("Frame")
	controls.Name = "Controls"
	controls.BackgroundTransparency = 1
	controls.Position = UDim2.fromOffset(5, 29)
	controls.Size = UDim2.new(1, -10, 0, 24)
	controls.Parent = main

	local box = Instance.new("ScrollingFrame")
	box.AutomaticCanvasSize = Enum.AutomaticSize.XY
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.CanvasSize = UDim2.new()
	box.ElasticBehavior = Enum.ElasticBehavior.Never
	box.ScrollBarThickness = 6
	box.ScrollingDirection = Enum.ScrollingDirection.XY
	box.Position = UDim2.fromOffset(5, 58)
	box.Size = UDim2.new(1, -10, 1, -63)
	local layout = Utils.AddListLayout(box, 4)
	box.Parent = main

	return {
		Main = main,
		Box = box,
		Layout = layout,
		CopyButton = create_action_button(controls, "Copy", 0),
		ClearButton = create_action_button(controls, "Clear", 64),
	}
end

local function CloneLogLabel()
	-- stylua: ignore start
	local instance = log_label_instance
	if instance then return instance:Clone() end
	-- stylua: ignore end

	local label = Instance.new("TextLabel")
	label.AutomaticSize = Enum.AutomaticSize.X
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Ubuntu
	label.RichText = true
	label.TextSize = 14
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Size = UDim2.fromOffset(0, 15)

	log_label_instance = label
	return label:Clone()
end

return {
	CreateConsole = CreateConsole,
	CloneLogLabel = CloneLogLabel,
}
end

__ATLAS_MODS["@s/library/features/notification"] = function()
local Prefabs = __ATLAS_REQUIRE("@s/library/features/notification/prefabs")
local RunService = __ATLAS_REQUIRE("@s/services").RunService
local Utils = __ATLAS_REQUIRE("@s/library/utils")

local COLORS = {
	info = Utils.OriginalColor,
	success = Color3.fromRGB(94, 196, 139),
	warning = Color3.fromRGB(240, 177, 79),
	error = Color3.fromRGB(234, 107, 112),
}













-- stylua: ignore






return function(parent)
	local container = Instance.new("Frame")
	container.AnchorPoint = Vector2.new(0, 1)
	container.BackgroundTransparency = 1
	container.Position = UDim2.new(0, 12, 1, -12)
	container.Size = UDim2.new(1, -24, 1, -24)
	container.Parent = parent

	local size_limit = Instance.new("UISizeConstraint")
	size_limit.MaxSize = Vector2.new(390, math.huge)
	size_limit.Parent = container

	local layout = Instance.new("UIListLayout")
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = container

	--- `options`: `Type` (`"info" | "success" | "warning" | "error"`), `Duration` (`number`), `Persistent` (`boolean`), `Actions` (`{ { Text: string, Callback: () -> () } }`)
	local function notify(title, description, options)
		local notification = Prefabs.CloneNotification()
		local progress = notification.Progress
		local fill = progress.Fill

		local type_name = (options and options.Type) or "info"
		fill.BackgroundColor3 = COLORS[type_name] or COLORS.info

		local actions = if options then options.Actions else nil
		local action_count = if actions then #actions else 0
		notification.Actions.Visible = action_count > 0

		local duration = (options and options.Duration) or 4
		local timed = not (options and options.Persistent) and duration > 0 and duration < math.huge
		progress.Visible = timed

		local message = notification.Message
		message.Description.Text = description
		message.Description.Visible = description ~= ""

		local header = message.Header
		header.Title.Text = title
		header.Title.Size = UDim2.new(1, if timed then -84 else -23, 0, 18)
		header.Countdown.Visible = timed

		local function dismiss()
			if notification.Parent then
				notification:Destroy()
			end
		end

		if actions then
			for i, action in actions do
				local button = Prefabs.CreateAction(action.Text, i, action_count)
				button.Parent = notification.Actions

				button.Activated:Once(function()
					dismiss()
					local ok, err = pcall(action.Callback)

					if not ok then
						notify("Action Failed", `Notification action failed: {err}`, { Type = "error" })
					end
				end)
			end
		end

		if timed then
			local end_time = os.clock() + duration
			local seconds = math.ceil(duration)
			header.Countdown.Text = `{seconds}s`

			local timer = RunService.Heartbeat:Connect(function()
				local remaining = end_time - os.clock()
				if remaining <= 0 then
					dismiss()
					return
				end

				fill.Size = UDim2.fromScale(remaining / duration, 1)
				local next_seconds = math.ceil(remaining)

				if next_seconds ~= seconds then
					seconds = next_seconds
					header.Countdown.Text = `{seconds}s`
				end
			end)

			notification.Destroying:Once(function()
				timer:Disconnect()
			end)
		end

		header.ImageButton.Activated:Once(dismiss)
		notification.Parent = container
		return dismiss
	end

	return notify
end
end

__ATLAS_MODS["@s/library/features/notification/prefabs"] = function()
local Utils = __ATLAS_REQUIRE("@s/library/utils")

local BUTTON = Color3.fromRGB(44, 47, 61)
local GAP = 8

local function label(parent, name, font, size)
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.Font = font
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextSize = size
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextYAlignment = Enum.TextYAlignment.Top
	text.Text = ""
	text.Parent = parent
	return text
end

local function row(parent, name, height)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = UDim2.new(1, 0, 0, height)
	frame.Parent = parent
	return frame
end

local notification_instance
local function clone_notification()
	if not notification_instance then
		local frame = Instance.new("Frame")
		notification_instance = frame

		frame.Active = true
		frame.AutomaticSize = Enum.AutomaticSize.Y
		frame.BackgroundColor3 = Utils.BackgroundColor
		frame.BackgroundTransparency = 0.05
		frame.BorderSizePixel = 0
		frame.Size = UDim2.fromScale(1, 0)
		Utils.AddCorner(frame, 10)
		Utils.AddPadding(frame, { Top = 14, Bottom = 14, Left = 14, Right = 14 })
		Utils.AddListLayout(frame, 8)

		local message = row(frame, "Message", 0)
		message.AutomaticSize = Enum.AutomaticSize.Y
		Utils.AddListLayout(message, 3)

		local header = row(message, "Header", 18)
		header.AutomaticSize = Enum.AutomaticSize.Y

		local title = label(header, "Title", Enum.Font.GothamBold, 14)
		title.AutomaticSize = Enum.AutomaticSize.Y
		title.Size = UDim2.fromScale(1, 0)
		title.TextWrapped = true

		local countdown = label(header, "Countdown", Enum.Font.GothamMedium, 11)
		countdown.AnchorPoint = Vector2.new(1, 0)
		countdown.TextXAlignment = Enum.TextXAlignment.Right
		countdown.TextYAlignment = Enum.TextYAlignment.Center
		countdown.Position = UDim2.new(1, -20, 0, -3)
		countdown.Size = UDim2.fromOffset(56, 18)

		local close = Instance.new("ImageButton")
		close.AnchorPoint = Vector2.new(1, 0)
		close.BackgroundTransparency = 1
		close.Image = Utils.Indicator
		close.Rotation = 90
		close.Position = UDim2.fromScale(1, 0)
		close.Size = UDim2.fromOffset(16, 16)
		close.Parent = header

		local description = label(message, "Description", Enum.Font.Gotham, 12)
		description.AutomaticSize = Enum.AutomaticSize.Y
		description.Size = UDim2.fromScale(1, 0)
		description.TextWrapped = true

		local actions = row(frame, "Actions", 30)
		Utils.AddListLayout(actions, GAP).FillDirection = Enum.FillDirection.Horizontal

		local progress = row(frame, "Progress", 3)
		progress.BackgroundColor3 = BUTTON
		progress.BackgroundTransparency = 0
		Utils.AddCorner(progress, 2)

		local fill = row(progress, "Fill", 3)
		fill.BackgroundTransparency = 0
		Utils.AddCorner(fill, 2)
	end

	return (notification_instance










):Clone()
end

local function create_action(text, order, count)
	local button = Instance.new("TextButton")
	button.AutoButtonColor = true
	button.BackgroundColor3 = if order == 1 then Utils.OriginalColor else BUTTON
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamMedium
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextSize = 12
	button.Text = text
	button.TextTruncate = Enum.TextTruncate.AtEnd

	local total_gap = GAP * (count - 1)
	button.Size = UDim2.new(1 / count, -total_gap / count, 1, 0)
	Utils.AddCorner(button, 6)
	return button
end

return {
	CloneNotification = clone_notification,
	CreateAction = create_action,
}
end

__ATLAS_MODS["@s/library/features/search"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.Values

local UserInputService = __ATLAS_REQUIRE("@s/services").UserInputService
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")

local CreateTab = __ATLAS_REQUIRE("@s/library/elements/tab")
local CreateFolder = __ATLAS_REQUIRE("@s/library/elements/folder")

local Utils = __ATLAS_REQUIRE("@s/library/utils")
local Prefabs = __ATLAS_REQUIRE("@s/library/features/search/prefabs")

local MAX_RESULTS = 50




















local function is_open()
	local sel = State.SelectedTab
	return sel ~= nil and sel.Name == "Search"
end

return function(ui)
	local search_tab = CreateTab(ui, "Search")
	search_tab.Button:Destroy()

	local page = search_tab.Left
	local search_folder = CreateFolder(search_tab, "Search Results", page.Frame, nil, { Enabled = true })

	local results_box = search_folder.Box
	local contents = Prefabs.CreateContents(results_box)
	local result_count = contents.TextLabel
	local text_box = contents.TextBox

	local result_buttons = {}
	local button_items = {}
	local items = {}

	local previous_tab
	local search_query, selected_slot = "", 0
	local shown = 0

	local function select_result(slot)
		local old = selected_slot
		selected_slot = slot

		if old ~= 0 then
			result_buttons[old].SelectionOutline.Enabled = false
		end

		if slot ~= 0 then
			local button = result_buttons[slot]
			button.SelectionOutline.Color = Utils.MainColor()
			button.SelectionOutline.Enabled = true

			local window_height = page.AbsoluteWindowSize.Y
			local top = button.AbsolutePosition.Y - page.AbsolutePosition.Y
			local bottom = top + button.AbsoluteSize.Y

			if top < 0 or bottom > window_height then
				local offset = if top < 0 or button.AbsoluteSize.Y >= window_height then top else bottom - window_height
				local max_y = math.max(0, page.AbsoluteCanvasSize.Y - window_height)

				local position = page.CanvasPosition
				page.CanvasPosition = Vector2.new(position.X, math.clamp(position.Y + offset, 0, max_y))
			end
		end
	end

	local function navigate_to(slot)
		local item = button_items[slot]
		if item and item.IsAvailable() then
			text_box:ReleaseFocus()
			item.NavigateTo()
		end
	end

	local function refresh()
		select_result(0)
		page.CanvasPosition = Vector2.new()

		local old_shown = shown
		shown = 0

		if search_query == "" then
			result_count.Text = "Try “User Interface” or “Window Title”"
		else
			local total = 0
			for _, item in items do
				if not item.IsAvailable() or not item.SearchText:find(search_query, 1, true) then
					continue
				end

				total += 1
				if total > MAX_RESULTS then
					continue
				end

				shown = total
				local slot = shown
				local button = result_buttons[slot]

				if not button then
					local btn = Prefabs.CloneResult()
					button = btn

					btn.LayoutOrder = slot + 2
					btn.Parent = results_box
					result_buttons[slot] = btn

					local function activate()
						navigate_to(slot)
					end

					btn.Activated:Connect(activate)
					btn.Back.Activated:Connect(activate)

					btn.MouseEnter:Connect(function()
						btn.BackgroundTransparency = 0.4
					end)
					btn.MouseLeave:Connect(function()
						btn.BackgroundTransparency = 0
					end)
				end

				if button_items[slot] ~= item then
					button_items[slot] = item
					button.Visible = true
					button.Path.Text = item.Path
					button.Title.Text = item.Title
				end

				local id = item.ID
				local value = if id then StateConfig[id] else nil

				if id and Config.ExcludedFromExport[id] then
					button.Value.Text = "Private"
				elseif value == nil then
					button.Value.Text = item.Kind
				elseif type(value) == "boolean" then
					button.Value.Text = if value then "On" else "Off"
				elseif type(value) == "table" then
					local selected = {}
					for key, enabled in value do
						if enabled then
							table.insert(selected, key)
						end
					end

					table.sort(selected)
					button.Value.Text = if #selected > 0 then table.concat(selected, ", ") else "None"
				else
					button.Value.Text = tostring(value)
				end
			end

			result_count.Text = if shown == 0
				then "No matching pages or settings"
				elseif total > shown then `{shown} of {total} result(s)`
				else `{total} result(s) across the menu`
		end

		for slot = shown + 1, old_shown do
			result_buttons[slot].Visible = false
			button_items[slot] = nil
		end
	end

	local function close()
		text_box:ReleaseFocus()
		if is_open() and previous_tab then
			local tab = previous_tab
			previous_tab = nil
			tab.Select()
		end
	end

	text_box.FocusLost:Connect(function(entered)
		local slot = if selected_slot == 0 then 1 else selected_slot
		select_result(0)

		if entered and is_open() then
			navigate_to(slot)
		end
	end)

	-- stylua: ignore
	Listeners.Add("search_navigation", UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Tab and is_open() and text_box:IsFocused() then
			local count = shown

			if count > 0 then
				local back = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
					or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)

				if back then
					select_result(if selected_slot <= 1 then count else selected_slot - 1)
				else
					select_result(selected_slot % count + 1)
				end
			end
		end
	end))

	text_box:GetPropertyChangedSignal("Text"):Connect(function()
		local text = text_box.Text
		local cleaned, tabs = text:gsub("\t", "")

		if tabs > 0 then
			local cursor = text_box.CursorPosition
			text_box.Text = cleaned

			if cursor > 0 then
				local _, tabs_before_cursor = text:sub(1, cursor - 1):gsub("\t", "")
				text_box.CursorPosition = cursor - tabs_before_cursor
			end
		end

		local query = string.lower(cleaned:match("^%s*(.-)%s*$") or "")
		if query ~= search_query then
			search_query = query
			refresh()
		end
	end)

	local function Toggle()
		if is_open() then
			close()
		else
			local sel = State.SelectedTab
			previous_tab = if sel then ui.Tabs[sel.Index] else nil
			search_tab.Select()

			text_box.Text = ""
			text_box:CaptureFocus()
		end
	end

	local function SetItems(new_items)
		items = new_items
		refresh()
	end

	return {
		TextBox = text_box,
		IsOpen = is_open,
		Close = close,

		Toggle = Toggle,
		SetItems = SetItems,
	}
end
end

__ATLAS_MODS["@s/library/features/search/highlight"] = function()
local TweenService = __ATLAS_REQUIRE("@s/services").TweenService
local Utils = __ATLAS_REQUIRE("@s/library/utils")

return function(target)
	local stroke = Instance.new("UIStroke")
	stroke.Name = "SearchHighlight"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Utils.MainColor()
	stroke.Thickness = 3
	stroke.Parent = target

	task.delay(0.9, function()
		if not stroke.Parent then
			return
		end

		local tween = TweenService:Create(stroke, Utils.Tween16, {
			Transparency = 1,
		})

		-- stylua: ignore
		tween.Completed:Once(function() stroke:Destroy() end)
		tween:Play()
	end)
end
end

__ATLAS_MODS["@s/library/features/search/prefabs"] = function()
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddCorner = Utils.AddCorner
local AddPadding = Utils.AddPadding
local result_instance

local function CreateContents(parent)
	local text_box = Instance.new("TextBox")
	text_box.BackgroundColor3 = Utils.ObjectColor
	text_box.BorderSizePixel = 0
	text_box.ClearTextOnFocus = false
	text_box.Font = Enum.Font.GothamMedium
	text_box.PlaceholderColor3 = Color3.fromRGB(200, 200, 200)
	text_box.PlaceholderText = "Search by name, section or ID"
	text_box.Text = ""
	text_box.TextColor3 = Color3.fromRGB(200, 200, 200)
	text_box.TextSize = 13
	text_box.TextXAlignment = Enum.TextXAlignment.Left
	text_box.Size = UDim2.new(1, -15, 0, 30)
	AddCorner(text_box, 4)
	AddPadding(text_box, { Left = 7 })
	text_box.Parent = parent

	local result_count = Instance.new("TextLabel")
	result_count.BackgroundTransparency = 1
	result_count.Font = Enum.Font.GothamMedium
	result_count.TextColor3 = Color3.fromRGB(200, 200, 200)
	result_count.TextSize = 13
	result_count.TextXAlignment = Enum.TextXAlignment.Left
	result_count.Text = ""
	result_count.Size = UDim2.new(1, -15, 0, 16)
	result_count.Parent = parent

	return {
		TextBox = text_box,
		TextLabel = result_count,
	}
end

local function CloneResult()
	if not result_instance then
		local button = Instance.new("TextButton")
		button.AutoButtonColor = false
		button.BackgroundColor3 = Utils.FolderColor
		button.BackgroundTransparency = 0
		button.BorderSizePixel = 0
		button.Text = ""
		button.Size = UDim2.new(1, -15, 0, 48)
		AddCorner(button, 4)

		local outline = Instance.new("UIStroke")
		outline.Name = "SelectionOutline"
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Thickness = 2
		outline.Enabled = false
		outline.Parent = button

		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamMedium
		title.TextColor3 = Color3.fromRGB(200, 200, 200)
		title.TextSize = 15
		title.TextTruncate = Enum.TextTruncate.AtEnd
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Position = UDim2.fromOffset(10, 5)
		title.Size = UDim2.new(1, -190, 0, 18)
		title.Parent = button

		local path = Instance.new("TextLabel")
		path.Name = "Path"
		path.BackgroundTransparency = 1
		path.Font = Enum.Font.Gotham
		path.TextColor3 = Color3.fromRGB(165, 165, 165)
		path.TextTransparency = 0.1
		path.TextSize = 13
		path.TextTruncate = Enum.TextTruncate.AtEnd
		path.TextXAlignment = Enum.TextXAlignment.Left
		path.Position = UDim2.fromOffset(10, 25)
		path.Size = UDim2.new(1, -190, 0, 16)
		path.Parent = button

		local value = Instance.new("TextLabel")
		value.Name = "Value"
		value.BackgroundColor3 = Utils.ObjectLightColor
		value.BorderSizePixel = 0
		value.Font = Enum.Font.GothamMedium
		value.TextColor3 = Color3.fromRGB(200, 200, 200)
		value.TextSize = 14
		value.TextTruncate = Enum.TextTruncate.AtEnd
		value.Position = UDim2.new(1, -182, 0.25, 0)
		value.Size = UDim2.new(0, 146, 0.5, 0)
		AddCorner(value, 4)
		value.Parent = button

		local arrow = Instance.new("TextButton")
		arrow.Name = "Back"
		arrow.AutoButtonColor = false
		arrow.BackgroundTransparency = 1
		arrow.Text = ""
		arrow.Position = UDim2.new(1, -26, 0.5, -8)
		arrow.Size = UDim2.fromOffset(16, 16)
		arrow.Parent = button

		for i = 1, 2 do
			local stroke = Instance.new("Frame")
			stroke.Name = "Stroke"
			stroke.AnchorPoint = Vector2.new(0.5, 0.5)
			stroke.BackgroundColor3 = Color3.fromRGB(165, 170, 178)
			stroke.BorderSizePixel = 0
			stroke.Rotation = if i == 1 then 231 else 129
			stroke.Position = UDim2.fromOffset(8, if i == 1 then 6 else 10)
			stroke.Size = UDim2.fromOffset(6, 1)
			stroke.Parent = arrow
		end

		result_instance = button
	end

	return (result_instance





):Clone()
end

return {
	CreateContents = CreateContents,
	CloneResult = CloneResult,
}
end

__ATLAS_MODS["@s/library/render_schema"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local Utils = __ATLAS_REQUIRE("@s/library/utils")

local Highlight = __ATLAS_REQUIRE("@s/library/features/search/highlight")
local CreateTab = __ATLAS_REQUIRE("@s/library/elements/tab")
local CreateFolder = __ATLAS_REQUIRE("@s/library/elements/folder")
local CreateSpace = __ATLAS_REQUIRE("@s/library/elements/space")
local CreateLabel = __ATLAS_REQUIRE("@s/library/elements/label")
local CreateSwitch = __ATLAS_REQUIRE("@s/library/elements/switch")
local CreateDropdown = __ATLAS_REQUIRE("@s/library/elements/dropdown")
local CreateSlider = __ATLAS_REQUIRE("@s/library/elements/slider")
local CreateTextBox = __ATLAS_REQUIRE("@s/library/elements/textbox")
local CreateButton = __ATLAS_REQUIRE("@s/library/elements/button")
local CreateColorPicker = __ATLAS_REQUIRE("@s/library/elements/colorpicker")

local function set_value(id, value, silent)
	Config.Set(id, value, silent)
end

local function create_search_item(
	title,
	path,
	kind,
	id,
	target,
	tab,
	folder
)
	local function is_available()
		return target.Visible and not folder.IsHidden()
	end

	local function navigate_to()
		tab.Select()
		tab.SelectGroup(folder)
		folder.SetOpen(true)

		task.delay(0.12, function()
			local page = target.Parent
			while page and not page:IsA("ScrollingFrame") do
				page = page.Parent
			end

			if not page or not page:IsA("ScrollingFrame") then
				return
			end

			local target_y = target.AbsolutePosition.Y - page.AbsolutePosition.Y + page.CanvasPosition.Y - 12
			local max_y = math.max(0, page.AbsoluteCanvasSize.Y - page.AbsoluteWindowSize.Y)
			page.CanvasPosition = Vector2.new(0, math.clamp(target_y, 0, max_y))
			Highlight(target)
		end)
	end

	return {
		Title = title,
		Path = path,
		Kind = kind,
		ID = id,
		SearchText = string.lower(`{title} {id or ""} {path}`),
		IsAvailable = is_available,
		NavigateTo = navigate_to,
	}
end

return function(ui, schema)
	local search_items = {}

	for _, tab_data in schema do
		local has_nav = false
		local use_right = false

		local folders = {}
		local groups = {}

		for _, child in tab_data.Children do
			if child.Kind == "navbar" then
				has_nav = true
				groups[child] = {}

				for _, folder in child.Children do
					table.insert(folders, {
						Data = folder,
						Group = child,
					})
				end
			else
				table.insert(folders, {
					Data = child,
				})
			end
		end

		for _, entry in folders do
			local options = entry.Data.Options
			if options and options.Right then
				use_right = true
				break
			end
		end

		-- stylua: ignore
		local tab = CreateTab(ui, tab_data.Title, tab_data.Icon, use_right, has_nav)

		for _, entry in folders do
			local folder_data = entry.Data
			local group = entry.Group

			local folder = CreateFolder(
				tab,
				folder_data.Title,
				tab.Left.Frame,
				if tab.Right then tab.Right.Frame else nil,
				folder_data.Options
			)

			if group then
				table.insert(groups[group], folder)
			end

			if not folder_data.Children then
				continue
			end

			local path = if group and group.Title ~= folder_data.Title
				then `{tab_data.Title} / {group.Title} / {folder_data.Title}`
				else `{tab_data.Title} / {folder_data.Title}`

			for _, item in folder_data.Children do
				local target
				local kind

				if item.Kind == "label" then
					CreateLabel(folder.Box, item.Text, item.ID, item.Options)
					continue
				elseif item.Kind == "space" then
					CreateSpace(folder.Box, item.Height)
					continue
				elseif item.Kind == "button" then
					target = CreateButton(folder.Box, item.Title, item.ID, item.Options)
					kind = "Button"
				elseif item.Kind == "switch" then
					local saved = Config.Values[item.ID]
					local initial_value = if type(saved) == "boolean" then saved else item.Default

					target = CreateSwitch(folder.Box, item.Title, item.ID, initial_value, set_value, item.Options)
					kind = "Switch"
				elseif item.Kind == "dropdown" then
					local saved = Config.Values[item.ID]
					local initial_value = if saved ~= nil then saved else item.Default

					local options = item.Options
					local on_change = if options and options.Clear then Config.RunAction else set_value

					local dropdown
					dropdown = CreateDropdown(
						folder.Box,
						item.Title,
						item.ID,
						item.Values,
						initial_value,
						on_change,
						options,
						function(height)
							folder.SetChildHeight(dropdown, height)
						end
					)

					target = dropdown
					kind = "Dropdown"
				elseif item.Kind == "slider" then
					kind = "Slider"
					local saved = Config.Values[item.ID]

					local initial_value = if type(saved) == "number"
							and saved <= item.Max
							and saved >= item.Min
						then saved
						else (item.Default or item.Min)

					target = CreateSlider(
						folder.Box,
						item.Title,
						item.ID,
						item.Min,
						item.Max,
						initial_value,
						set_value,
						item.Options
					)
				elseif item.Kind == "textbox" then
					local saved = Config.Values[item.ID]
					local initial_value = if saved ~= nil then saved else item.Default
					local options = item.Options

					local on_change = if options and options.Clear
						then Config.RunAction
						else set_value

					target = CreateTextBox(folder.Box, item.Title, item.ID, initial_value, on_change, options)
					kind = "TextBox"
				elseif item.Kind == "colorpicker" then
					local saved = Config.Values[item.ID]

					local initial_value = if type(saved) ~= "string"
						then (item.Default or `#{Utils.OriginalColor:ToHex()}`)
						else saved

					-- stylua: ignore
					target = CreateColorPicker(ui, folder.Box, item.Title, item.ID, initial_value, set_value, item.Options)
					kind = "ColorPicker"
				else
					warn(`Unknown item kind: {item.Kind}`)
					continue
				end

				table.insert(search_items, create_search_item(item.Title, path, kind, item.ID, target, tab, folder))
			end
		end

		for _, child in tab_data.Children do
			if child.Kind == "navbar" then
				tab.AddNavGroup(child.Title, groups[child])
			end
		end
	end

	return search_items
end
end

__ATLAS_MODS["@s/library/show_if"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local TweenService = __ATLAS_REQUIRE("@s/services").TweenService
local Utils = __ATLAS_REQUIRE("@s/library/utils")









local HANDLERS = setmetatable({}, { __mode = "k" })

local function SetVisible(instance, visible, animate)
	local parent = instance.Parent
	local handler = if parent then HANDLERS[parent] else nil

	if handler then
		handler(instance, visible, animate)
	else
		instance.Visible = visible
	end
end

local function Bind(instance, condition, set_visible)
	if not condition then
		return
	end

	local id = condition.Id
	local value = if condition.Value ~= nil then condition.Value else true

	local function update(visible, animate)
		if set_visible then
			set_visible(visible)
		else
			SetVisible(instance, visible, animate)
		end
	end

	if type(id) == "boolean" then
		update(id == value, false)
	else
		update(Config.Values[id] == value, false)
		instance.Destroying:Once(Config.Subscribe(id, function(new_value)
			update(new_value == value, true)
		end))
	end
end

local function Track(box, refresh_folder)
	local transitions = {}

	local function cancel_tween(transition)
		local animation = transition.Animation
		transition.Animation = nil

		if animation then
			animation.Tween:Cancel()
			animation.Tween:Destroy()
		end
	end

	local function FinishTransition(child)
		local transition = transitions[child]
		if not transition then
			return
		end

		transitions[child] = nil
		cancel_tween(transition)

		child.ClipsDescendants = transition.Clipped
		child.Size = transition.Size
		child.Visible = transition.Visible
	end

	HANDLERS[box] = function(child, visible, animate)
		local transition = transitions[child]

		if not animate then
			if transition then
				transition.Visible = visible
				FinishTransition(child)
			elseif child.Visible ~= visible then
				child.Visible = visible
			else
				return
			end
		elseif transition then
			if transition.Visible == visible then
				return
			end

			transition.Visible = visible
		elseif child.Visible ~= visible then
			transitions[child] = {
				Visible = visible,
				Size = child.Size,
				Clipped = child.ClipsDescendants,
			}
		else
			return
		end

		refresh_folder()
	end

	local function GetTargetHeight(child)
		local transition = transitions[child]

		return if transition
			then if transition.Visible then transition.Size.Y.Offset else nil
			else if child.Visible then child.Size.Y.Offset else nil
	end

	local function ApplyPending(animate)
		for child, transition in transitions do
			if not animate or child.Parent ~= box then
				FinishTransition(child)
				continue
			end

			local visible = transition.Visible
			local animation = transition.Animation
			local target = if animation then animation.Visible else child.Visible

			if target == visible then
				if not animation then
					FinishTransition(child)
				end
				continue
			end

			cancel_tween(transition)
			local collapsed = UDim2.new(transition.Size.X.Scale, transition.Size.X.Offset, 0, 0)
			child.ClipsDescendants = true

			if not child.Visible then
				child.Size = collapsed
				child.Visible = true
			end

			local tween = TweenService:Create(child, Utils.LayoutTween, {
				Size = if visible then transition.Size else collapsed,
			})

			tween.Completed:Once(function()
				local current = transition.Animation

				if current and current.Tween == tween and transition.Visible == visible then
					transition.Animation = nil
					tween:Destroy()
					FinishTransition(child)
				end
			end)

			transition.Animation = { Tween = tween, Visible = visible }
			tween:Play()
		end
	end

	box.ChildAdded:Connect(refresh_folder)
	box.ChildRemoved:Connect(function(child)
		if child:IsA("GuiObject") then
			FinishTransition(child)
		end

		refresh_folder()
	end)

	box.Destroying:Once(function()
		HANDLERS[box] = nil
		ApplyPending(false)
	end)

	return {
		GetTargetHeight = GetTargetHeight,
		ApplyPending = ApplyPending,
		FinishTransition = FinishTransition,
	}
end

return {
	Bind = Bind,
	Track = Track,
	SetVisible = SetVisible,
}
end

__ATLAS_MODS["@s/library/utils"] = function()
local INDICATOR = "https://www.roblox.com/Thumbs/Asset.ashx?width=420&height=420&assetId=4731371541"
local SETTINGS_ICON = "rbxassetid://10734950309"
local INDENT_ICON = "rbxassetid://10709812485"

local MAIN_COLOR = Color3.fromRGB(41, 74, 122)
local ORIGINAL_COLOR = MAIN_COLOR

local BACKGROUND_COLOR = Color3.fromRGB(21, 22, 23)
local MODAL_BACKGROUND_COLOR = Color3.fromRGB(27, 27, 29)
local TABS_BACK_COLOR = Color3.fromRGB(30, 30, 30)
local MODAL_TABS_BACK_COLOR = Color3.fromRGB(33, 33, 33)
local FOLDER_COLOR = Color3.fromRGB(42, 42, 42)
local OBJECT_COLOR = Color3.fromRGB(52, 53, 56)
local OBJECT_LIGHT_COLOR = Color3.fromRGB(65, 67, 71)

local function AddCorner(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
	return corner
end

local function AddListLayout(parent, padding)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, padding)
	layout.Parent = parent
	return layout
end








-- stylua: ignore
--- `values`: Optional `Top`, `Bottom`, `Left` and `Right` offsets in pixels.
local function AddPadding(parent, values)
	local padding = Instance.new("UIPadding")
	if values.Top then    padding.PaddingTop = UDim.new(0, values.Top) end
	if values.Bottom then padding.PaddingBottom = UDim.new(0, values.Bottom) end
	if values.Left then   padding.PaddingLeft = UDim.new(0, values.Left) end
	if values.Right then  padding.PaddingRight = UDim.new(0, values.Right) end
	padding.Parent = parent
	return padding
end

-- stylua: ignore
local function CenteredPosition(viewport, size)
	return UDim2.fromOffset(
		math.max(8, (viewport.X - size.X) / 2),
		math.max(8, (viewport.Y - size.Y) / 2)
	)
end

local accent_backgrounds

 = setmetatable({}, { __mode = "k" })

local function BindMainColor(instance)
	instance.BackgroundColor3 = MAIN_COLOR
	accent_backgrounds[instance] = true

	instance.Destroying:Once(function()
		accent_backgrounds[instance] = nil
	end)
end

local function SetMainColor(color)
	if color ~= MAIN_COLOR then
		MAIN_COLOR = color

		for instance in accent_backgrounds do
			instance.BackgroundColor3 = color
		end
	end
end

return {
	Indicator = INDICATOR,
	SettingsIcon = SETTINGS_ICON,
	IndentIcon = INDENT_ICON,

	OriginalColor = ORIGINAL_COLOR,
	BackgroundColor = BACKGROUND_COLOR,
	ModalBackgroundColor = MODAL_BACKGROUND_COLOR,
	TabsBackColor = TABS_BACK_COLOR,
	ModalTabsBackColor = MODAL_TABS_BACK_COLOR,
	FolderColor = FOLDER_COLOR,
	ObjectColor = OBJECT_COLOR,
	ObjectLightColor = OBJECT_LIGHT_COLOR,

	MainColor = function()
		return MAIN_COLOR
	end,

	SetMainColor = SetMainColor,
	BindMainColor = BindMainColor,

	AddCorner = AddCorner,
	AddListLayout = AddListLayout,
	AddPadding = AddPadding,
	CenteredPosition = CenteredPosition,

	Tween08 = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Tween10 = TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Tween12 = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Tween16 = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	LayoutTween = TweenInfo.new(0.08, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
}
end

__ATLAS_MODS["@s/listeners/events/alerts"] = function()
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")

local Alerts = __ATLAS_REQUIRE("@s/services").LocalPlayer.PlayerGui.ScreenGui.Alerts
local FieldNames = __ATLAS_REQUIRE("@s/movement/field").FieldNames

local corrupted_end = 0

local function is_science_bear_corruption(text)
	if not string.find(text, "Science Bear", 1, true) then
		return false
	end

	return string.find(text, "I've managed to corrupt", 1, true) ~= nil
		or string.find(text, "It seems I was able to corrupt", 1, true) ~= nil
		or string.find(text, "Ah ha! My device is glitching out", 1, true) ~= nil
end

local function added(instance)
	if not instance:IsA("TextLabel") then
		return
	end

	task.defer(function()
		if not instance.Parent then
			return
		end

		-- stylua: ignore start
		local text = instance.Text
		if not is_science_bear_corruption(text) then return end
		-- stylua: ignore end

		local field
		for field_name in FieldNames do
			if string.find(text, field_name, 1, true) then
				field = field_name
				break
			end
		end

		if field then
			Items.CorruptedField = field
			local expires_at = os.clock() + 240
			corrupted_end = expires_at

			task.delay(240, function()
				if corrupted_end == expires_at and Items.CorruptedField == field then
					Items.CorruptedField = nil
				end
			end)
		end
	end)
end

return function(enabled)
	if enabled and not Listeners.Get("alerts") then
		Listeners.Add("alerts", Alerts.ChildAdded:Connect(added))
	elseif not enabled then
		Listeners.Disconnect("alerts")
	end
end
end

__ATLAS_MODS["@s/listeners/events/balloons"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local Listeners = __ATLAS_REQUIRE("@s/core/listeners")
local PlayerName = __ATLAS_REQUIRE("@s/services").LocalPlayer.Name

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Balloons = Items.Balloon

local function added(instance)
	-- stylua: ignore start
	local name = instance:WaitForChild("PlayerName", 2)
	if not name or not name:IsA("StringValue") or name.Value ~= PlayerName or not State.Active then return end

	local body = instance:WaitForChild("BalloonBody", 2)
	if not body or not body:IsA("Part") or not State.Active then return end
	-- stylua: ignore end

	Balloons[instance] = {
		Body = body,
	}
end

local function removed(instance)
	Balloons[instance] = nil
end

return function(enabled)
	if enabled and not Listeners.Get("balloons1") then
		local balloons = workspace.Balloons:FindFirstChild("FieldBalloons")

		if balloons then
			Listeners.Add("balloons1", balloons.ChildAdded:Connect(added))
			Listeners.Add("balloons2", balloons.ChildRemoved:Connect(removed))
		end
	elseif
		not enabled
		and not StateConfig.balloons
		and not StateConfig.face_balloons
		and not StateConfig.face_gballoons
		and not StateConfig.hide_balloons
	then
		Listeners.Disconnect("balloons1")
		Listeners.Disconnect("balloons2")
	end
end
end

__ATLAS_MODS["@s/listeners/events/clouds"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Clouds = Items.Cloud

local function added(instance)
	-- stylua: ignore start
	local plane = instance:WaitForChild("Plane", 2)
	if not plane or not plane:IsA("Part") or not State.Active or not instance.Parent or not Listeners.Get("clouds1") then return end
	-- stylua: ignore end

	Clouds[instance] = {
		Plane = plane,
	}

	Manager.EnabledTasks.clouds = true
	Manager.CancelTask2("clouds")
end

local function removed(instance)
	Clouds[instance] = nil
end

return function(enabled)
	if enabled and not Listeners.Get("clouds1") then
		local clouds = workspace:FindFirstChild("Clouds")

		if clouds then
			Listeners.Add("clouds1", clouds.ChildAdded:Connect(added))
			Listeners.Add("clouds2", clouds.ChildRemoved:Connect(removed))

			for _, instance in clouds:GetChildren() do
				task.spawn(added, instance)
			end
		end
	elseif not enabled then
		Listeners.Disconnect("clouds1")
		Listeners.Disconnect("clouds2")

		table.clear(Clouds)
		Manager.EnabledTasks.clouds = nil
	end
end
end

__ATLAS_MODS["@s/listeners/events/flowers"] = function()
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")
local Manager = __ATLAS_REQUIRE("@s/core/manager")

local Leaves = Items.Leaves
local Sparkles = Items.Sparkles
local AntFire = Items.AntFire

local function added(instance)
	local name = instance.Name
	if name == "FireParticles" then
		local parent = instance.Parent
		if parent then
			AntFire[parent] = true
		end
		return
	end

	if not StateConfig.leaves or (name ~= "LeafBurst" and name ~= "Sparkles") then
		return
	end

	local parent = instance.Parent
	if not parent or not parent:IsA("BasePart") then
		return
	end

	if name == "LeafBurst" then
		Leaves[parent] = {}
	else
		Sparkles[parent] = {}
	end

	Manager.EnabledTasks.leaves = true
	Manager.CancelTask2("leaves")
end

local function removing(instance)
	local name = instance.Name
	if name == "FireParticles" then
		local parent = instance.Parent
		if parent then
			AntFire[parent] = nil
		end
	elseif name == "LeafBurst" then
		local parent = instance.Parent
		if parent then
			Leaves[parent] = nil
		end
	elseif name == "Sparkles" then
		local parent = instance.Parent
		if parent then
			Sparkles[parent] = nil
		end
	end
end

return function(enabled)
	if enabled and not Listeners.Get("flowers1") then
		local flowers = workspace:FindFirstChild("Flowers")

		if flowers then
			Listeners.Add("flowers1", flowers.DescendantAdded:Connect(added))
			Listeners.Add("flowers2", flowers.DescendantRemoving:Connect(removing))
		end
	else
		if not StateConfig.leaves then
			table.clear(Leaves)
			table.clear(Sparkles)
			Manager.EnabledTasks.leaves = nil
		end

		if not StateConfig.leaves then
			table.clear(AntFire)
			Listeners.Disconnect("flowers1")
			Listeners.Disconnect("flowers2")
		end
	end
end
end

__ATLAS_MODS["@s/listeners/events/monsters"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Manager = __ATLAS_REQUIRE("@s/core/manager")
local EnabledTasks = Manager.EnabledTasks

local Player = __ATLAS_REQUIRE("@s/services").LocalPlayer
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")
local FindField = __ATLAS_REQUIRE("@s/movement/field").Find

local Mobs = Items.Mob
local tracked_bosses = {}


local boss_keys = {
	["Coconut Crab (Lvl 12)"] = "CocoCrab",
	["King Beetle (Lvl 7)"] = "KingBeetle",
	["Stump Snail (Lvl 6)"] = "StumpSnail",
	["Tunnel Bear (Lvl 9)"] = "TunnelBear",
}
local partial_buckets = {
	Stick = Items.StickBug,
	Snowbear = Items.Snowbear,
	["Windy Bee"] = Items.WindyMob,
	["Commando Chick"] = Items.Commando,
}

local function find_bucket(name)
	for search, bucket in partial_buckets do
		if string.find(name, search, 1, true) then
			return bucket
		end
	end

	return nil
end

local function set_boss(key, model)
	Items[key] = model

	if key == "StumpSnail" then
		EnabledTasks.avoidsnail = if model then true else nil
	end
end

local function added(instance)
	if not instance:IsA("Model") then
		warn(instance.ClassName, instance:GetFullName())
		return
	end

	local name = instance.Name
	if name == "Mondo Chick (Lvl 8)" then
		Items.Mondo = instance
		EnabledTasks.avoidmondo = true

		if State.Task1 and EnabledTasks.mondo then
			Context.Cancelled = true
		elseif State.Task2 then
			Context.Cancelled2 = true
		end

		return
	end

	local key = boss_keys[name]
	if key then
		local target = instance:WaitForChild("Target", 2)
		if not target or not target:IsA("ObjectValue") or not instance.Parent or not State.Active then
			return
		end

		if target.Value == Player then
			tracked_bosses[instance] = key
			set_boss(key, instance)
		end

		return
	end

	local bucket = find_bucket(name)
	if bucket then
		bucket[instance] = true
		return
	end

	local vicious = string.find(name, "Vicious", 1, true) ~= nil
	local aphid = not vicious and string.find(name, "Aphid", 1, true) ~= nil

	if vicious or aphid then
		if aphid and not StateConfig.aphid then
			return
		end

		local root = instance:WaitForChild("HumanoidRootPart", 2)
		if not root or not root:IsA("BasePart") or not instance.Parent or not State.Active then
			return
		end

		local field = FindField(root.Position)
		if not field then
			return
		end

		if vicious then
			Items.Vicious = {
				Instance = instance,
				Gifted = string.find(name, "Gifted Vicious", 1, true) ~= nil,
				Lvl = tonumber(string.match(name, "%d+")) or 1,
				Field = field,
				Root = root,
			}

			EnabledTasks.vicious = StateConfig.vicious
			EnabledTasks.avoidvicious = true
		else
			Items.Aphid[instance] = { Field = field, Root = root }
			EnabledTasks.avoidaphid = true
		end
	else
		Mobs[instance] = true
		local t1 = State.Task1

		if t1 and t1.Name == "antchallenge" then
			Context.Cancelled = true
		end

		if
			StateConfig.avoid_mobs
			and (
				string.find(name, "Ladybug", 1, true)
				or string.find(name, "Rhino", 1, true)
				or name == "Spider (Lvl 4)"
				or string.find(name, "Mantis", 1, true)
				or string.find(name, "Scorpion", 1, true)
				or name == "Werewolf (Lvl 7)"
			)
		then
			local target = instance:WaitForChild("Target", 2)
			if target and target:IsA("ObjectValue") and instance.Parent and State.Active then
				local value = target.Value

				if value and value.Name == Player.Name then
					Manager.Cancel("avoidmobs", true, State.Task2, "Cancelled2", true)
				end
			end
		end
	end
end

local function removed(instance)
	local key = tracked_bosses[instance]
	local vicious = Items.Vicious

	if key then
		tracked_bosses[instance] = nil
		set_boss(key, nil)
	elseif Items.Mondo == instance then
		Items.Mondo = nil
		EnabledTasks.avoidmondo = nil
	elseif vicious and vicious.Instance == instance then
		Items.Vicious = nil
		EnabledTasks.avoidvicious = nil
		EnabledTasks.vicious = nil
	elseif Items.Aphid[instance] then
		Items.Aphid[instance] = nil
		if not next(Items.Aphid) then
			EnabledTasks.avoidaphid = nil
		end
	elseif Mobs[instance] then
		Mobs[instance] = nil
	elseif instance:IsA("Model") then
		local bucket = find_bucket(instance.Name)

		if bucket then
			bucket[instance] = nil
		end
	end
end

local monsters = workspace.Monsters
Listeners.Add("monsters1", monsters.ChildAdded:Connect(added))
Listeners.Add("monsters2", monsters.ChildRemoved:Connect(removed))

for _, instance in monsters:GetChildren() do
	task.spawn(added, instance)
end

return true
end

__ATLAS_MODS["@s/listeners/events/particles"] = function()
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Manager = __ATLAS_REQUIRE("@s/core/manager")
local EnabledTasks = Manager.EnabledTasks
local Cancel = Manager.Cancel
local CancelTask2 = Manager.CancelTask2

local avoid = Items.Avoid
local guiding = Items.Guiding
local fuzzbombs = Items.Fuzzbomb

local clock = os.clock
local task_delay = task.delay
local last_cancel = clock() - 10

local function added(instance)
	if not instance:IsA("BasePart") and not instance:IsA("Folder") then
		warn(instance.ClassName, instance:GetFullName())
		return
	end

	local name = instance.Name
	if name == "WarningDisk" then
		if instance.Size.X == 10 then
			avoid[instance.Position] = 8

			if State.Status == "farm" then
				local now = clock()
				if now - last_cancel > 1 then
					last_cancel = now
					Context.Cancelled2 = true
				end
			end
		end
	elseif name == "Guiding Star" then
		guiding[instance] = {}
		Cancel("guiding", StateConfig.guiding, State.Task1, "Cancelled", true)
	elseif name == "DustBunnyInstance" and StateConfig.fuzzbombs then
		local plane = instance:WaitForChild("Plane", 2)

		if plane and plane:IsA("BasePart") and instance.Parent and State.Active then
			fuzzbombs[instance] = {
				Plane = plane,
			}

			EnabledTasks.fuzzbombs = true
			CancelTask2("fuzzbombs")
		end
	end
end

local function removed(instance)
	if not instance:IsA("BasePart") and not instance:IsA("Folder") then
		warn(instance.ClassName, instance:GetFullName())
		return
	end

	local name = instance.Name
	if name == "WarningDisk" then
		if instance.Size.X == 10 then
			local pos = instance.Position
			task_delay(2, function()
				avoid[pos] = nil
			end)
		end
	elseif name == "Guiding Star" then
		guiding[instance] = nil
	elseif name == "DustBunnyInstance" then
		fuzzbombs[instance] = nil
	end
end

local particles = workspace.Particles
Listeners.Add("particles1", particles.ChildAdded:Connect(added))
Listeners.Add("particles2", particles.ChildRemoved:Connect(removed))
return true
end

__ATLAS_MODS["@s/listeners/events/passives"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Events = __ATLAS_REQUIRE("@s/remotes").Events

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")

local Manager = __ATLAS_REQUIRE("@s/core/manager")
local CancelTask2 = Manager.CancelTask2

local function on_event(passives)
	for passive, data in passives do
		if passive == "X-Flame" then
			local action = data.Action

			if action == "Use" then
				Items.XFlame = nil
				Items.XFlameActive = os.clock() + 12
				CancelTask2("xflame")
			elseif action == "Update" then
				Items.XFlame = data.Values[1]
				CancelTask2("xflamelineup")
			elseif action == "Remove" then
				Items.XFlame = nil
			end
		elseif passive == "Scorching Star" then
			local action = data.Action

			if action == "Update" then
				Items.Scorching = data.Values[1]
				CancelTask2("xflamelineup")
			elseif action == "Remove" or action == "Use" then
				Items.Scorching = nil
			end
		end
	end
end

return function(enabled)
	if enabled and not Listeners.Get("passives") then
		local event = Events.PlayerAbilityEvent.OnClientEvent
		Listeners.Add("passives", event:Connect(on_event))
	else
		Items.XFlame = nil
		Items.XFlameActive = nil

		Items.Scorching = nil
		Items.ScorchingActive = nil

		Manager.EnabledTasks.xflame = nil
		Manager.EnabledTasks.xflamelineup = nil
		Listeners.Disconnect("passives")
	end
end
end

__ATLAS_MODS["@s/listeners/events/rbc"] = function()
local Context = __ATLAS_REQUIRE("@s/state").Context
local EnabledTasks = __ATLAS_REQUIRE("@s/core/manager").EnabledTasks
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")
local Events = __ATLAS_REQUIRE("@s/remotes").Events
local RBC = __ATLAS_REQUIRE("@s/features/rbc")

local function find_event(name)
	if not Events then
		return nil
	end
	if type(Events.FindFirstChild) == "function" then
		local ev = Events:FindFirstChild(name)
		return if ev then (ev).OnClientEvent else nil
	end
	local ev = (Events)[name]
	return if ev then ev.OnClientEvent else nil
end

local function on_bee_select(options)
	local live = RBC.LiveState
	live.Phase = "Bee"
	live.BeeOptions = if type(options) == "table" then options else nil
	live.UpgradeOptions = nil
	live.QuestOptions = nil
	EnabledTasks.rbc = true
	Context.Cancelled = true
end

local function on_upgrade_select(options)
	local live = RBC.LiveState
	live.Phase = "Upgrade"
	live.UpgradeOptions = if type(options) == "table" then options else nil
	live.BeeOptions = nil
	live.QuestOptions = nil
	EnabledTasks.rbc = true
	Context.Cancelled = true
end

local function on_quest_select(options, max_rerolls)
	local live = RBC.LiveState
	live.Phase = "Quest"
	live.QuestOptions = if type(options) == "table" then options else nil
	live.MaxQuestRerolls = if type(max_rerolls) == "number" then max_rerolls else 0
	live.BeeOptions = nil
	live.UpgradeOptions = nil
	EnabledTasks.rbc = true
	Context.Cancelled = true
end

local function on_round_start()
	local live = RBC.LiveState
	live.Phase = "Round"
	live.BeeOptions = nil
	live.UpgradeOptions = nil
	live.QuestOptions = nil
	EnabledTasks.rbc = true
	Context.Cancelled = true
end

local function on_round_end()
	local live = RBC.LiveState
	live.Phase = "Idle"
	Context.Cancelled = true
end

local function on_challenge_end()
	local live = RBC.LiveState
	live.Phase = "End"
	live.BeeOptions = nil
	live.UpgradeOptions = nil
	live.QuestOptions = nil
	Context.Cancelled = true
end

local KEYS = { "rbc1", "rbc2", "rbc3", "rbc4", "rbc5", "rbc6" }

return function(enabled)
	if enabled and not Listeners.Get("rbc1") then
		local bindings = {
			{ Key = "rbc1", Event = "RoboBearRoundStart", Fn = on_round_start },
			{ Key = "rbc2", Event = "RoboBearRoundEnd", Fn = on_round_end },
			{ Key = "rbc3", Event = "RoboBearBeeSelect", Fn = on_bee_select },
			{ Key = "rbc4", Event = "RoboBearUpgradeSelect", Fn = on_upgrade_select },
			{ Key = "rbc5", Event = "RoboBearQuestSelect", Fn = on_quest_select },
			{ Key = "rbc6", Event = "RoboBearChallengeEnd", Fn = on_challenge_end },
		}
		for _, b in ipairs(bindings) do
			local sig = find_event(b.Event)
			if sig then
				Listeners.Add(b.Key, sig:Connect(b.Fn))
			end
		end
	elseif not enabled then
		for _, k in ipairs(KEYS) do
			Listeners.Disconnect(k)
		end
		RBC.ResetLiveState()
	end
end
end

__ATLAS_MODS["@s/listeners/events/sprouts"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")
local FindField = __ATLAS_REQUIRE("@s/movement/field").Find

local Manager = __ATLAS_REQUIRE("@s/core/manager")
local EnabledTasks = Manager.EnabledTasks

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Sprouts = Items.Sprout

local rarities = {
	["Sage green"] = 1, -- Basic
	["Light grey metallic"] = 2, -- Rare
	["Medium blue"] = 3, -- Moon
	Alder = 4, -- Gummy

	-- "CGA brown" = Epic
	-- "Electric blue" = Legendary
	-- "Bright green" = Festive
}


local rarities_name = {
	"Basic",
	"Rare",
	"Moon",
	"Gummy",
	"Epic+",
}

local function added(instance)
	if not StateConfig.sprouts_enabled or instance.Name ~= "Sprout" or not instance:IsA("MeshPart") then
		return
	end

	local pos = instance.Position
	local field = FindField(pos)

	if not field then
		return
	end

	EnabledTasks.sprouts = true
	local rarity = rarities[instance.BrickColor.Name] or 5

	Sprouts[instance] = {
		Rarity = rarity,
		RarityName = rarities_name[rarity],

		Pos = pos,
		Field = field,
	}

	local t1 = State.Task1
	if Items.SproutLooting or not t1 then
		return
	end

	local current_rarity = Items.SproutCurrentRarity
	local prio = Manager.Priorities.sprouts

	if
		(t1.Name ~= "sprouts" or not current_rarity) and prio and prio < t1.Priority
		or t1.Name == "sprouts" and current_rarity and rarity > current_rarity
	then
		Context.Cancelled = true
	end
end

local function removed(instance)
	if instance.Name == "Sprout" then
		Sprouts[instance] = nil
	end
end

return function()
	local enabled = StateConfig.sprouts_enabled

	if enabled and not Listeners.Get("sprouts1") then
		local sprouts = workspace:FindFirstChild("Sprouts")

		if sprouts then
			Listeners.Add("sprouts1", sprouts.ChildAdded:Connect(added))
			Listeners.Add("sprouts2", sprouts.ChildRemoved:Connect(removed))
			for _, instance in sprouts:GetChildren() do
				added(instance)
			end
		end
	elseif not enabled then
		table.clear(Sprouts)
		EnabledTasks.sprouts = false

		Listeners.Disconnect("sprouts1")
		Listeners.Disconnect("sprouts2")
	end

	Items.SproutCurrentRarity = nil
	Items.SproutLooting = nil

	EnabledTasks.sprouts = if enabled and (next(Sprouts) ~= nil or StateConfig.sprouts_plant) then true else nil

	local t1 = State.Task1
	Manager.Cancel("sprouts", EnabledTasks.sprouts, t1, "Cancelled")

	if not enabled and t1 and t1.Name == "sprouts" then
		Context.Cancelled = true
	end
end
end

__ATLAS_MODS["@s/listeners/functions/alerts"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Events = __ATLAS_REQUIRE("@s/remotes").Events

local StateHooks = __ATLAS_REQUIRE("@s/listeners/state")
local Hooks = StateHooks.List
local Items = StateHooks.Items

local conns = if type(getconnections) == "function" and Events and Events.ReceiveAlert
	then getconnections(Events.ReceiveAlert.OnClientEvent)
	else nil
local func = if conns and conns[1] then conns[1].Function else nil
local original

local function on_event(text, ...)
	if type(text) == "string" and string.find(text, "The Gummy Bee wants", 1, true) then
		Items.GummyBee = os.clock()
	end

	return original(text, ...)
end

if func then
	original = hookfunction(func, newcclosure(on_event))
	Hooks[func] = true
end
return true
end

__ATLAS_MODS["@s/listeners/functions/blooms"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local StateHooks = __ATLAS_REQUIRE("@s/listeners/state")
local Hooks = StateHooks.List
local Blooms = StateHooks.Items.Bloom

local Events = __ATLAS_REQUIRE("@s/remotes").Events

local function first_conn_fn(ev)
	if not ev or not ev.OnClientEvent or type(getconnections) ~= "function" then
		return nil
	end
	local ok, conns = pcall(getconnections, ev.OnClientEvent)
	if ok and type(conns) == "table" and conns[1] then
		return conns[1].Function
	end
	return nil
end

local func_spawn = first_conn_fn((Events).PoppablePlant_Spawn)
local func_update = first_conn_fn((Events).PoppablePlant_Update)
local func_remove = first_conn_fn((Events).PoppablePlant_Remove)
local func_init = first_conn_fn((Events).PoppablePlant_InitPlants)

local orig_spawn
local orig_update
local orig_remove
local orig_init

local function register_bloom(data)
	if type(data) ~= "table" or data.ID == nil then
		return
	end
	-- Real BSS PoppablePlant_Spawn sends `Pos`; support `Position` fallback for mocks/legacy
	local pos = data.Pos or data.Position
	if not pos then
		return
	end

	local farm = StateConfig.blooms or StateConfig.quest_near_blooms
	if farm or StateConfig.face_blooms then
		Blooms[data.ID] = {
			Position = pos,
		}

		if farm then
			Manager.EnabledTasks.blooms = true
			Manager.CancelTask2("blooms")
		end
	end
end

local function get_model_pos(model)
	if model:IsA("Model") then
		local primary = model.PrimaryPart or model:FindFirstChild("CorePart")
		if primary and primary:IsA("BasePart") then
			return primary.Position
		end
		local ok, cf = pcall(model.GetPivot, model)
		if ok and cf then
			return cf.Position
		end
	elseif model:IsA("BasePart") then
		return model.Position
	end
	return nil
end

local function seed_existing_blooms()
	local farm = StateConfig.blooms or StateConfig.quest_near_blooms
	if not farm and not StateConfig.face_blooms then
		return
	end
	local happenings = if workspace then workspace:FindFirstChild("Happenings") else nil
	local folder = if happenings then happenings:FindFirstChild("PoppablePlants") else nil
	if not folder then
		return
	end
	local seeded = false
	for _, child in folder:GetChildren() do
		local pos = get_model_pos(child)
		if pos then
			Blooms[child] = { Position = pos }
			seeded = true
		end
	end
	if seeded and farm then
		Manager.EnabledTasks.blooms = true
	end
end

local function on_spawn(data, ...)
	register_bloom(data)

	if not StateConfig.hide_blooms and orig_spawn then
		return orig_spawn(data, ...)
	end
end

local function on_init(list, ...)
	if type(list) == "table" then
		for _, entry in pairs(list) do
			register_bloom(entry)
		end
	end

	if not StateConfig.hide_blooms and orig_init then
		return orig_init(list, ...)
	end
end

local function on_update(...)
	if not StateConfig.hide_blooms and orig_update then
		return orig_update(...)
	end
end

local function on_remove(id, ...)
	Blooms[id] = nil
	if orig_remove then
		return orig_remove(id, ...)
	end
end

local function is_blooms_needed(enabled)
	return enabled == true
		or StateConfig.blooms == true
		or StateConfig.quest_near_blooms == true
		or StateConfig.face_blooms == true
		or StateConfig.hide_blooms == true
end

return function(enabled)
	local needed = is_blooms_needed(enabled)

	if func_spawn and func_update and func_remove then
		local hooked = isfunctionhooked(func_spawn)

		if not needed then
			if hooked then
				for _, func in { func_spawn, func_update, func_remove, func_init } do
					if func and isfunctionhooked(func) then
						restorefunction(func)
						Hooks[func] = nil
					end
				end
			end

			table.clear(Blooms)
			Manager.EnabledTasks.blooms = nil
		elseif not hooked then
			orig_spawn = hookfunction(func_spawn, newcclosure(on_spawn))
			Hooks[func_spawn] = true

			orig_update = hookfunction(func_update, newcclosure(on_update))
			Hooks[func_update] = true

			orig_remove = hookfunction(func_remove, newcclosure(on_remove))
			Hooks[func_remove] = true

			if func_init then
				orig_init = hookfunction(func_init, newcclosure(on_init))
				Hooks[func_init] = true
			end
		end
	elseif not needed then
		table.clear(Blooms)
		Manager.EnabledTasks.blooms = nil
	end

	if needed then
		seed_existing_blooms()
	end
end
end

__ATLAS_MODS["@s/listeners/functions/duped"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local BearMorphIcons = __ATLAS_REQUIRE("@s/utils/constants/bear_morph")

local StateHooks = __ATLAS_REQUIRE("@s/listeners/state")
local Hooks = StateHooks.List
local Items = StateHooks.Items

local Events = __ATLAS_REQUIRE("@s/remotes").Events
local function first_conn_fn(signal)
	if type(getconnections) ~= "function" or not signal then
		return nil
	end
	local ok, conns = pcall(getconnections, signal)
	return if ok and type(conns) == "table" and conns[1] then conns[1].Function else nil
end

local func_create = first_conn_fn(if Events and Events.DupedTokenCreate then Events.DupedTokenCreate.OnClientEvent else nil)
local func_destroy = first_conn_fn(if Events and Events.DupedTokenDestroy then Events.DupedTokenDestroy.OnClientEvent else nil)
local func_charge = first_conn_fn(if Events and Events.DupedTokenCharge then Events.DupedTokenCharge.OnClientEvent else nil)
local func_uncharge = first_conn_fn(if Events and Events.DupedTokenUncharge then Events.DupedTokenUncharge.OnClientEvent else nil)

local orig_create
local orig_destroy
local orig_charge
local orig_uncharge

local DupedIdMap = Items.DupedIdMap
local DupedTokens = Items.DupedTokens
local DupedBear = Items.DupedBear
local DupedSmiley = Items.DupedSmiley

local bear_bucket = {
	Bucket = DupedBear,
	Task = "dupedbear",
}

local smiley_bucket = {
	Bucket = DupedSmiley,
	Task = "dupedsmiley",
}

local default_bucket = {
	Bucket = DupedTokens,
	Task = "dupedtokens",
}

local icon_to_bucket = {
	["rbxassetid://5877939956"] = smiley_bucket,
}

for _, icon in BearMorphIcons do
	icon_to_bucket[icon] = bear_bucket
end

local function on_create(data)
	if StateConfig.duped_tokens or StateConfig.quest_duped_tokens then
		local route = icon_to_bucket[data.Icon] or default_bucket
		local bucket = route.Bucket

		local task_name = route.Task
		local id = data.ID

		local now = os.clock()
		local end_time = now + (data.EndTime - workspace.ServerTime.Value)
		local icon_id = if route == default_bucket then string.match(data.Icon, "%d+") else nil

		local token = {
			Position = data.Pos,
			Icon = data.Icon,
			IconId = icon_id,
			Start = now,
			End = end_time,
			Bucket = bucket,
		}

		bucket[id] = token
		DupedIdMap[id] = token
		Manager.EnabledTasks[task_name] = true

		if route ~= default_bucket then
			task.delay(end_time - now - 4, function()
				Manager.CancelTask2(task_name)
			end)
		else
			Manager.CancelTask2(task_name)
		end
	end

	if not StateConfig.hide_duped_tokens then
		return orig_create(data)
	end
end

local function on_destroy(id, collected)
	local token = DupedIdMap[id]

	if token then
		DupedIdMap[id] = nil
		local bucket = token.Bucket
		bucket[id] = nil
	end

	return orig_destroy(id, collected)
end

local function on_charge(id)
	local token = DupedIdMap[id]

	if token and not token.ChargeStart then
		token.ChargeStart = os.clock()
	end

	if not StateConfig.hide_duped_tokens then
		return orig_charge(id)
	end
end

local function on_uncharge(id)
	local token = DupedIdMap[id]

	if token then
		token.ChargeStart = nil
	end

	if not StateConfig.hide_duped_tokens then
		return orig_uncharge(id)
	end
end

return function(enabled)
	if func_create and func_destroy and func_charge and func_uncharge then
		local hooked = isfunctionhooked(func_create)

		if not StateConfig.duped_tokens and not StateConfig.quest_duped_tokens then
			Manager.EnabledTasks.dupedsmiley = nil
			Manager.EnabledTasks.dupedbear = nil
			Manager.EnabledTasks.dupedtokens = nil
		end

		if not enabled then
			if hooked then
				for _, func in { func_create, func_destroy, func_charge, func_uncharge } do
					restorefunction(func)
					Hooks[func] = nil
				end
			end

			table.clear(DupedIdMap)
			table.clear(DupedTokens)
			table.clear(DupedBear)
			table.clear(DupedSmiley)
		elseif not hooked then
			orig_create = hookfunction(func_create, newcclosure(on_create))
			Hooks[func_create] = true

			orig_destroy = hookfunction(func_destroy, newcclosure(on_destroy))
			Hooks[func_destroy] = true

			orig_charge = hookfunction(func_charge, newcclosure(on_charge))
			Hooks[func_charge] = true

			orig_uncharge = hookfunction(func_uncharge, newcclosure(on_uncharge))
			Hooks[func_uncharge] = true
		end
	end
end
end

__ATLAS_MODS["@s/listeners/functions/marks"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Player = __ATLAS_REQUIRE("@s/services").LocalPlayer

local StateHooks = __ATLAS_REQUIRE("@s/listeners/state")
local Hooks = StateHooks.List

local Marks = StateHooks.Items.Mark
local PreciseMarks = StateHooks.Items.PreciseMark

local PRECISE_MARK_TEXTURE = "http://www.roblox.com/asset/?id=8173559749"
local Events = __ATLAS_REQUIRE("@s/remotes").Events

local function first_conn_fn(signal)
	if type(getconnections) ~= "function" or not signal then
		return nil
	end
	local ok, conns = pcall(getconnections, signal)
	return if ok and type(conns) == "table" and conns[1] then conns[1].Function else nil
end

local func = first_conn_fn(if Events and Events.StationEvent then Events.StationEvent.OnClientEvent else nil)
local original

local function on_event(t, name, ...)
	if name == "Spawn" then
		if not StateConfig.hide_marks then
			original(t, name, ...)
		end

		local data = t
		local model = data.Model
		local id = data.Id

		if data.Targets then
			local mine = false
			for _, target in data.Targets do
				if target == Player then
					mine = true
					break
				end
			end

			if not mine then
				return
			end
		end

		local base = model:WaitForChild("Base", 1)
		if not base or not base:IsA("Part") or not State.Active then
			return
		end

		Marks[id] = {
			Position = base.Position,
			Radius = data.Radius,
		}

		local sign = model:WaitForChild("Sign", 1)
		local decal = if sign then sign:WaitForChild("FrontDecal", 1) else nil

		if not decal or not decal:IsA("Decal") or not State.Active then
			return
		end

		if decal.Texture == PRECISE_MARK_TEXTURE then
			PreciseMarks[id] = true
		end
	else
		if name == "AnimDestroy" then
			local data = t
			local id = data.Id

			Marks[id] = nil
			PreciseMarks[id] = nil
		end

		if name == "AnimDestroy" or not StateConfig.hide_marks then
			return original(t, name, ...)
		end
	end
end

return function(enabled)
	if func then
		local hooked = isfunctionhooked(func)

		if not enabled then
			if hooked then
				restorefunction(func)
				Hooks[func] = nil
			end

			table.clear(Marks)
			table.clear(PreciseMarks)
		elseif not hooked then
			original = hookfunction(func, newcclosure(on_event))
			Hooks[func] = true
		end
	end
end
end

__ATLAS_MODS["@s/listeners/functions/monsters"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local StateHooks = __ATLAS_REQUIRE("@s/listeners/state")
local Hooks = StateHooks.List
local KillTimes = StateHooks.Items.KillTime

local Events = __ATLAS_REQUIRE("@s/remotes").Events
local func = getconnections(Events.ServerMonsterEvent.OnClientEvent)[1].Function
local original

local function on_event(data, ...)
	local action = data.Action

	if action == "Kill" then
		--[[ if webhook then
			const mob_type = data.MonsterType
			const amount = data.Amount or 1

			if whilelist[mobtype] then
				webhook.stats["Total Bug Kills"] += amount
			elseif bosswhitelist[mobtype] then
				webhook.stats["Total Boss Kills"] += amount
			elseif mobtype == "Windy Bee" then
				webhook.stats["Total Windy Kills"] += amount
			elseif string.find(mobtype, "Vicious Bee", 1, true) then
				webhook.stats["Total Vicious Kills"] += amount
			end
		end ]]

		local spawner = data.Spawner
		local kill_time = data.KillTime

		if spawner and kill_time then
			KillTimes[spawner] = kill_time
		end
	elseif action == "Damage" and StateConfig.hide_main then
		return
	end

	return original(data, ...)
end

if func then
	original = hookfunction(func, newcclosure(on_event))
	Hooks[func] = true
end

return true
end

__ATLAS_MODS["@s/listeners/functions/movement"] = function()
local Context = __ATLAS_REQUIRE("@s/state").Context
local Hooks = __ATLAS_REQUIRE("@s/listeners/state").List

local func = __ATLAS_REQUIRE("@s/remotes").CameraTools.DisablePlayerMovement
local original

local function on_event()
	Context.Cancelled = true
	return original()
end

if func then
	original = hookfunction(func, newcclosure(on_event))
	Hooks[func] = true
end
return true
end

__ATLAS_MODS["@s/listeners/functions/particles"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Player = __ATLAS_REQUIRE("@s/services").LocalPlayer

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Field = __ATLAS_REQUIRE("@s/movement/field")
local FieldNames = Field.FieldNames
local FindField = Field.Find

local StateHooks = __ATLAS_REQUIRE("@s/listeners/state")
local Hooks = StateHooks.List
local Items = StateHooks.Items

local EnabledTasks = Manager.EnabledTasks
local CancelTask1 = Manager.CancelTask1
local CancelTask2 = Manager.CancelTask2

local Showers = Items.Shower
local Bubbles = Items.Bubble
local CogSaws = Items.CogSaw
local Flames = Items.Flame

local CrabCoconuts = Items.CrabCoconut
local ComboCoconuts = Items.ComboCoconut
local Coconuts = Items.Coconut

local Precise = Items.Precise
local PreciseGroup = Items.PreciseGroup

local Fields = Items.Field
local PetalsIdMap = Items.PetalsIdMap
local server_time = workspace.ServerTime
local clock = os.clock

local Events = __ATLAS_REQUIRE("@s/remotes").Events
local func = getconnections(Events.LocalFX.OnClientEvent)[1].Function
local original

local petal_collected_ev = (Events).PetalCollected
if petal_collected_ev and petal_collected_ev.OnClientEvent then
	Listeners.Add(
		"petal_collected",
		petal_collected_ev.OnClientEvent:Connect(function(petal_id)
			if petal_id == nil or not PetalsIdMap then
				return
			end
			local ref = PetalsIdMap[petal_id]
			if ref then
				PetalsIdMap[petal_id] = nil
				ref.Bucket[ref.Key] = nil
			end
		end)
	)
end

local FAST_IGNORED = {
	AquaWave = true,
	BeamShot = true,
	BubbleBloatCollect = true,
	CCRocket = true,
	CCRocketCrosshairs = true,
	CCRocketCrosshairsOld = true,
	DiamondDrain = true,
	EggShield = true,
	FallingCoal = true,
	FallingSnowflake = true,
	FieldRectPulses = true,
	GoldenRake = true,
	GummyStar = true,
	Gummyball = true,
	HoneyHammer = true,
	InspireStar = true,
	JellyBeanToss = true,
	KickableCoconut = true,
	KickedComboCoconut = true,
	MechsquitoShot = true,
	OrbExplode = true,
	PartyPopper = true,
	PetalShuriken = true,
	PopStar = true,
	PorcelainDipperAbility = true,
	RectPulse = true,
	RingPulse = true,
	ScorchingStar = true,
	SnowballThrow = true,
	SnowflakeBreeze = true,
	SpotlightBeam = true,
	StarSaw = true,
	StarShowerGuide = true,
	StickerTokenBeam = true,
	SweepArch = true,
	WaterRipple = true,
}
--FieldStar = true,
--IceCube = true,

local function is_hidden(name)
	return StateConfig.hide_particles and not StateConfig.hide_particles_bl[name]
end

local function on_event(name, t)
	if FAST_IGNORED[name] then
		return
	end

	if name == "FallingStar" or name == "BeesmasLightsFallingStar" then
		local data = t

		if data.Target == Player and StateConfig.showers then
			local now = clock()
			Showers[data.Pos] = {
				Start = now,
				End = now + 2,
			}

			EnabledTasks.showers = true
			CancelTask2("showers")
		end

		if is_hidden("Showers") then
			return
		end
	elseif name == "PluckedPetal" then
		local data = t

		if (StateConfig.petals or StateConfig.blooms or StateConfig.quest_petals) and data and data.GoalPos then
			local zone = if data.ZoneName and Fields[data.ZoneName] then data.ZoneName else FindField(data.GoalPos)
			if zone and FieldNames[zone] and Fields[zone] then
				local bucket = Fields[zone]
				local now = clock()
				local dur = if type(data.Duration) == "number" and data.Duration > 0 then data.Duration else 2
				local key = if data.ID ~= nil then data.ID else data.GoalPos

				bucket.Petal[key] = {
					Pos = data.GoalPos,
					Start = now,
					End = now + dur,
					Duration = dur,
					ID = data.ID,
				}
				if data.ID ~= nil and PetalsIdMap then
					PetalsIdMap[data.ID] = {
						Bucket = bucket.Petal,
						Key = key,
					}
				end

				EnabledTasks.petals = true
				CancelTask2("petals")
			end
		end

		if is_hidden("Petals") then
			return
		end
	elseif name == "Bubble" then
		local data = t
		local action = data.Action

		if action == "Pop" then
			Bubbles[data.ID] = nil
		elseif
			action == "Spawn"
			and (StateConfig.bubbles or StateConfig.pop_star or StateConfig.face_bubbles or StateConfig.face_gbubbles)
		then
			Bubbles[data.ID] = {
				Position = data.Pos,
				Gold = data.Gold,
			}

			EnabledTasks.bubbles = true
			CancelTask2("bubbles")
		end

		if is_hidden("Bubbles") then
			return
		end
	elseif name == "CogSawProjectile" then
		local data = t

		local cog_saw = {
			Start = data.Pos1,
			EndPos = data.Pos2,
			End = clock() + (data.EndTime - server_time.Value),
		}

		CogSaws[cog_saw] = true
		local t1 = State.Task1

		if State.Status == "farm" and t1 and t1.Name == "rbc" then
			Context.Cancelled2 = true
		end
	elseif name == "FallingCoconut" then
		local data = t
		local radius = data.Radius

		if data.Target == Player or data.Combo then
			if radius == 20 then
				local now = clock()
				CrabCoconuts[data.Pos] = {
					Start = now,
					End = now + data.FallDuration,
				}

				if State.Status == "farm" then
					Context.Cancelled2 = true
				end
			elseif radius == 13 and data.Friendly then
				if data.Points and StateConfig.combo then
					ComboCoconuts[data.Pos] = {
						End = clock() + data.Dur,
						Points = data.Points,
					}

					EnabledTasks.combo = true
					if StateConfig.combo_field then
						EnabledTasks.combococonutfield = true
						CancelTask1("combococonutfield")
					else
						CancelTask2("combo")
					end
				elseif StateConfig.coconuts or StateConfig.convert_coconut_stand then
					local now = clock()
					Coconuts[data.Pos] = {
						Start = now,
						End = now + data.Dur,
					}

					EnabledTasks.coconuts = true
					CancelTask2("coconuts")
				end
			end
		end

		if radius ~= 20 and is_hidden(data.Combo and "Combo Coconuts" or "Coconuts") then
			return
		end
	elseif name == "PrecisionPopUp" then
		local data = t

		if data.Player ~= Player or is_hidden("Precise Targets") then
			return
		end
	elseif name == "LocalTargetPracticeBeam" then
		local data = t
		local action = data.Action

		if action == "Make" then
			if
				data.Player == Player
				and (
					StateConfig.precise
					or StateConfig.precise_mark
					or StateConfig.convert_precise_stand
					or StateConfig.xflame
				)
			then
				local pos = data.Pos
				local field = FindField(pos)

				if field then
					local id = data.ID
					PreciseGroup[id] = data.FEID

					Precise[id] = {
						Field = field,
						Position = pos,
						End = clock() + 2.5,
						Mark = data.Mark,
					}

					EnabledTasks.precise = true
					EnabledTasks.preciseavoid = true
					CancelTask2("preciseavoid")
				end
			end

			if data.Player ~= Player or is_hidden("Precise Targets") then
				return
			end
		elseif action == "Touch" then
			local target = Precise[data.ID]
			if target then
				target.Touched = true
			end

			if is_hidden("Precise Targets") then
				return
			end
		elseif action == "TurnPurple" and is_hidden("Precise Targets") then
			return
		end
	elseif name == "LocalFlames" then
		local data = t

		if data.PID == Player.UserId and (StateConfig.flames or StateConfig.scorching or StateConfig.face_fires) then
			local id = data.P
			local flame = Flames[id]
			local end_time = clock() + math.min(data.T, 12)

			if not flame then
				Flames[id] = {
					Active = true,
					Position = id,

					Dark = data.D,
					End = end_time,
				}

				EnabledTasks.flames = true
				if StateConfig.scorching then
					CancelTask2("xflame")
				end
				CancelTask2("flames")
			else
				flame.Active = true
				flame.Dark = data.D
				flame.End = end_time
			end
		end

		if is_hidden("Flames") then
			return
		end
	elseif name == "PuffshroomSporeThrow" then
		if not StateConfig.puffs_enabled then
			return
		end
		local spore_data = t
		if spore_data and typeof(spore_data.Start) == "Vector3" and typeof(spore_data.End) == "Vector3" then
			local start_v = spore_data.Start
			local end_v = spore_data.End
			local dx, dy, dz = end_v.X - start_v.X, end_v.Y - start_v.Y, end_v.Z - start_v.Z
			local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
			local flight_sec = math.pow(math.max(1, dist), 0.7) / 6 + 0.35
			Items.PuffshroomSpore[end_v] = {
				End = clock() + flight_sec + 4,
				Field = nil,
			}
			EnabledTasks.puffshrooms = true
			CancelTask1("puffshrooms")
		end
	elseif name == "MythicMeteor" then
		--todo meteors
		--[[ local meteor = {
			Position = instance.Pos,
			Size = Vector2.new(instance.Radius, 0),
		}

		items.meteor[meteor] = true
		task.delay(instance.FallDuration, function()
			if items then
				items.meteor[meteor] = nil
			end
		end) ]]
	elseif name == "Triangulate" then
		--todo triangulate
	end

	return original(name, t)
end

if func then
	original = hookfunction(func, newcclosure(on_event))
	Hooks[func] = true
end
return true
end

__ATLAS_MODS["@s/listeners/functions/rbc_mobs"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local LocalAnimation = Remotes.LocalAnimation
local Events = Remotes.Events

local StateHooks = __ATLAS_REQUIRE("@s/listeners/state")
local Hooks = StateHooks.List
local Items = StateHooks.Items

local function first_conn_fn(signal)
	if type(getconnections) ~= "function" or not signal then
		return nil
	end
	local ok, conns = pcall(getconnections, signal)
	return if ok and type(conns) == "table" and conns[1] then conns[1].Function else nil
end

local func_move = first_conn_fn(if Events and Events.FlyingEntityMove then Events.FlyingEntityMove.OnClientEvent else nil)
local func_move_to_part = first_conn_fn(if Events and Events.FlyingEntityMoveToPart then Events.FlyingEntityMoveToPart.OnClientEvent else nil)
local func_create = first_conn_fn(if Events and Events.FlyingEntityCreate then Events.FlyingEntityCreate.OnClientEvent else nil)
local func_destroy = first_conn_fn(if Events and Events.FlyingEntityDestroy then Events.FlyingEntityDestroy.OnClientEvent else nil)

local RbcMobsIdToBucket = Items.RbcMobsIdToBucket
local GoldCog = Items.GoldCog

local Cog = Items.Cog
local CogTurret = Items.CogTurret
local Mech = Items.Mech
local MegaMech = Items.MegaMech
local PartyCog = Items.PartyCog
local PartyCogTurret = Items.PartyCogTurret
local PartyMech = Items.PartyMech
local PartyMegaMech = Items.PartyMegaMech

local function on_move(id, ...)
	local entity = Remotes.FlyingEntitiesByID[id]
	if entity then
		local type_name = entity.TypeName
		if type_name ~= "Bee" or not StateConfig.hide_bees then
			--original function
			(entity):MoveTo(...)
		end

		if (type_name == "Cogmower" or type_name == "Cogturret") and State.Status == "farm" then
			local task1 = State.Task1
			if task1 and task1.Name == "rbc" then
				Context.Cancelled2 = true
			end
		end
	end
end

local function on_move_to_part(id, ...)
	local entity = Remotes.FlyingEntitiesByID[id]
	if entity then
		local type_name = entity.TypeName
		if type_name ~= "Bee" or not StateConfig.hide_bees then
			--original function
			(entity):MoveToPart(...)
		end

		if (type_name == "Cogmower" or type_name == "Cogturret") and State.Status == "farm" then
			local task1 = State.Task1
			if task1 and task1.Name == "rbc" then
				Context.Cancelled2 = true
			end
		end
	end
end

local function on_create(id, pos, facing, data)
	--original function
	local instance = Remotes.CreateLocalFlyingEntity(id, pos, facing, data)
	local type_name = data.TypeName

	if type_name ~= "Bee" then
		local params = data.ClientParams
		-- stylua: ignore
		local bucket = (
			type_name == "Cogmower" and (params and (params.Gold and GoldCog or (params.Party and PartyCog)) or Cog)
			or type_name == "Cogturret" and (params and (params.Party and PartyCogTurret) or CogTurret)
			or type_name == "Mechsquito" and (params and (params.Party and PartyMech or Mech) or Mech)
			or type_name == "Mega Mechsquito" and (params and (params.Party and PartyMegaMech or MegaMech) or MegaMech)
		)

		if bucket then
			bucket[id] = instance
			RbcMobsIdToBucket[id] = bucket
		end
	end
end

local function on_destroy(id)
	local entity = Remotes.FlyingEntitiesByID[id]
	if entity then
		if entity.TypeName ~= "Bee" then
			local bucket = RbcMobsIdToBucket[id]
			if bucket then
				bucket[id] = nil
				RbcMobsIdToBucket[id] = nil
			end
		end

		--original function
		(entity):Destroy()
	end
end

-- stylua: ignore
local instances_map, modules = {}, {
	"LocalCogmowers",
	"LocalCogturrets",
	"LocalMechsquitos",
	"LocalMegaMechsquitos",
}

if LocalAnimation and type(debug) == "table" and type(debug.getupvalue) == "function" then
	for _, module in modules do
		local ok, m = pcall(require, (LocalAnimation)[module])
		if ok and type(m) == "table" and type(m.Init) == "function" then
			local uok, uval = pcall(debug.getupvalue, m.Init, 1)
			if uok and type(uval) == "table" then
				instances_map[module] = uval
			end
		end
	end
end

local function get_existing()
	for _, map in instances_map do
		for _, instance in map do
			local name = instance.Model.Name
			local party = string.find(name, "Party")
			local gold = string.find(name, "Gold")

			local bucket = (
				string.find(name, "Cogmower") and (gold and GoldCog or (party and PartyCog) or Cog)
				or string.find(name, "Cogturret") and (party and PartyCogTurret or CogTurret)
				or string.find(name, "Mechsquito") and (party and PartyMech or Mech)
				or string.find(name, "Mega Mechsquito") and (party and PartyMegaMech or MegaMech)
			)

			if bucket then
				local id = instance.Entity.ID
				bucket[id] = instance
				RbcMobsIdToBucket[id] = bucket
			end
		end
	end
end

return function(enabled)
	if func_move and func_move_to_part and func_create and func_destroy then
		local hooked = isfunctionhooked(func_move)

		if not enabled then
			if hooked then
				for _, func in { func_move, func_move_to_part, func_create, func_destroy } do
					restorefunction(func)
					Hooks[func] = nil
				end
			end

			table.clear(RbcMobsIdToBucket)
			table.clear(GoldCog)

			table.clear(Cog)
			table.clear(CogTurret)
			table.clear(Mech)
			table.clear(MegaMech)

			table.clear(PartyCog)
			table.clear(PartyCogTurret)
			table.clear(PartyMech)
			table.clear(PartyMegaMech)
		elseif not hooked then
			get_existing()

			hookfunction(func_move, newcclosure(on_move))
			Hooks[func_move] = true

			hookfunction(func_move_to_part, newcclosure(on_move_to_part))
			Hooks[func_move_to_part] = true

			hookfunction(func_create, newcclosure(on_create))
			Hooks[func_create] = true

			hookfunction(func_destroy, newcclosure(on_destroy))
			Hooks[func_destroy] = true
		end
	end
end
end

__ATLAS_MODS["@s/listeners/functions/tokens"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local FindField = __ATLAS_REQUIRE("@s/movement/field").Find

local StateHooks = __ATLAS_REQUIRE("@s/listeners/state")
local Hooks = StateHooks.List
local Items = StateHooks.Items

local Fields = Items.Field
local TokensIdMap = Items.TokensIdMap

local clock = os.clock
local strmatch = string.match

local PriorityTokenCatalog = __ATLAS_REQUIRE("@s/utils/constants/priority_tokens")

local ICON_TO_TOKEN_NAME = {}
for _, entry in PriorityTokenCatalog do
	local num = tonumber(entry.Icon)
	if num then
		ICON_TO_TOKEN_NAME[num] = entry.Name
	end
end







local function matches_priority(tbl, info)
	if type(tbl) ~= "table" then
		return false
	end
	if tbl[info.Id] == true or tbl[info.Str] == true then
		return true
	end
	local name = info.Name
	return name ~= nil and tbl[name] == true
end

local icon_info_cache

 = {}

local buff_tokens = {
	["rbxassetid://1629649299"] = "Focus",
	["rbxassetid://1472256444"] = "Baby Love",
	["rbxassetid://4097473201"] = "Dark Heat",
	["http://www.roblox.com/asset/?id=253828517"] = "Melody",
	["http://www.roblox.com/asset/?id=4528208186"] = "Flame Fuel",
	["rbxassetid://8173559749"] = "Precision",
	["rbxassetid://1442859163"] = "Red Boost",
	["rbxassetid://1442863423"] = "Blue Boost",
}

local Events = __ATLAS_REQUIRE("@s/remotes").Events
local func = getconnections(Events.CollectibleEvent.OnClientEvent)[1].Function
local original

local function on_event(name, t)
	if name == "Spawn" then
		local data = t
		local dur, pos, id, icon = data.Dur, data.Pos, data.ID, data.Icon
		local rainbow = data.Rainbow

		if not dur or not pos or not id or not icon then
			return original(name, data)
		end

		local field = FindField(pos) or "None"
		local field_bucket = Fields[field]

		if field_bucket then
			local bucket1
			local bucket2

			if icon == "rbxassetid://1472135114" or icon == "rbxassetid://2028574353" then
				local target_bucket = field_bucket.TreatToken
				target_bucket[id] = pos
				bucket1 = target_bucket
			elseif icon == "rbxassetid://1629547638" then
				local target_bucket = field_bucket.TokenLink
				target_bucket[id] = pos
				bucket1 = target_bucket
			else
				local buff_name = buff_tokens[icon]
				if buff_name then
					local target_bucket = field_bucket.BuffToken
					target_bucket[id] = { Pos = pos, Name = buff_name }
					bucket1 = target_bucket
				elseif rainbow then
					local prio_bucket = field_bucket.PriorityToken
					local loot_bucket = field_bucket.PriorityTokenLoot
					prio_bucket[id] = pos
					loot_bucket[id] = pos
					bucket1 = prio_bucket
					bucket2 = loot_bucket
				else
					local info = icon_info_cache[icon]
					if info == nil then
						local match = strmatch(icon, "%d+")
						local num = if match then tonumber(match) else nil
						if num then
							info = {
								Id = num,
								Str = tostring(num),
								Name = ICON_TO_TOKEN_NAME[num],
							}
							icon_info_cache[icon] = info
						else
							info = false
							icon_info_cache[icon] = false
						end
					end

					if info then
						local prio_autofarm = StateConfig.priority_autofarm_tokens
						local prio_loot = StateConfig.priority_loot_tokens
						if matches_priority(prio_autofarm, info) then
							local prio_bucket = field_bucket.PriorityToken
							prio_bucket[id] = pos
							bucket1 = prio_bucket
							if matches_priority(prio_loot, info) then
								local loot_bucket = field_bucket.PriorityTokenLoot
								loot_bucket[id] = pos
								bucket2 = loot_bucket
							end
						elseif matches_priority(prio_loot, info) then
							local loot_bucket = field_bucket.PriorityTokenLoot
							loot_bucket[id] = pos
							bucket1 = loot_bucket
						else
							local token_bucket = field_bucket.Token
							token_bucket[id] = pos
							bucket1 = token_bucket
						end
					else
						local token_bucket = field_bucket.Token
						token_bucket[id] = pos
						bucket1 = token_bucket
					end
				end
			end

			TokensIdMap[id] = {
				End = clock() + dur,
				Bucket1 = bucket1,
				Bucket2 = bucket2,
			}
		end

		if not StateConfig.hide_tokens or StateConfig.hide_honey_tokens and icon ~= "rbxassetid://1472135114" then
			return original(name, data)
		end
	elseif name == "Collect" or name == "Destroy" then
		local id = if type(t) == "table" then (t).ID else (t)
		local token = if id ~= nil then TokensIdMap[id] else nil

		if token then
			TokensIdMap[id] = nil
			token.Bucket1[id] = nil

			local bucket2 = token.Bucket2
			if bucket2 then
				bucket2[id] = nil
			end
		end
	end

	if name ~= "Spawn" then
		return original(name, t)
	end
end

if func then
	original = hookfunction(func, newcclosure(on_event))
	Hooks[func] = true
end
return true
end

__ATLAS_MODS["@s/listeners/hooks"] = function()
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")
local Tasks = __ATLAS_REQUIRE("@s/core/tasks")
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.State
local Webhook = __ATLAS_REQUIRE("@s/integrations/webhook")

local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer
local GuiService = Services.GuiService
local TeleportService = Services.TeleportService

local expire_buckets = {
	Items.Shower,
	Items.CrabCoconut,
	Items.ComboCoconut,
	Items.Coconut,
	Items.PuffshroomSpore,
}

-- stylua: ignore
Listeners.Add("antiafk", Player.Idled:Connect(function()
	Services.VirtualUser:ClickButton2(Vector2.new())
end))

-- Auto-rejoin & disconnect webhook alert on Roblox disconnect error prompt
local disconnect_handled = false
Listeners.Add("disconnect_watch", GuiService.ErrorMessageChanged:Connect(function()
	local err_msg = GuiService:GetErrorMessage()
	if type(err_msg) ~= "string" or err_msg == "" or disconnect_handled then
		return
	end
	disconnect_handled = true

	if StateConfig.webhook and StateConfig.webhook_disconnect then
		local ping_id = StateConfig.webhook_disconnect_id
		local ping = if type(ping_id) == "string" and ping_id:match("^%d+$") then `<@{ping_id}> ` else ""
		task.spawn(function()
			Webhook.SendEmbed("Disconnected from Bee Swarm Simulator", `{ping}{err_msg}`, nil, 0xC62828)
		end)
	end

	if StateConfig.auto_rejoin then
		task.delay(3, function()
			pcall(function()
				TeleportService:Teleport(game.PlaceId, Player)
			end)
		end)
	end
end))

Tasks.Add("items", function()
	local clock = os.clock
	local wait = task.wait
	local min = math.min
	local clamp = math.clamp

	local duped_id_map = Items.DupedIdMap
	local tokens_id_map = Items.TokensIdMap
	local petals_id_map = Items.PetalsIdMap
	local fields = Items.Field

	local precise = Items.Precise
	local precise_group = Items.PreciseGroup
	local precise_collected = Items.PreciseCollected

	local flames = Items.Flame
	local cog_saws = Items.CogSaw

	local petal_buckets = {}
	for _, data in fields do
		if data then
			petal_buckets[#petal_buckets + 1] = data.Petal
		end
	end
	local expire_count = #expire_buckets
	local petal_count = #petal_buckets

	while true do
		local now = clock()
		local nextwake = 1

		for pos, flame in flames do
			local remaining = flame.End - now

			if remaining <= 0 then
				flames[pos] = nil
			elseif remaining <= 1 then
				flame.Active = false
				nextwake = min(nextwake, remaining)
			else
				nextwake = min(nextwake, remaining - 1)
			end
		end

		for id, data in tokens_id_map do
			local remaining = data.End - now

			if remaining <= 0 then
				tokens_id_map[id] = nil
				data.Bucket1[id] = nil

				local bucket2 = data.Bucket2
				if bucket2 then
					bucket2[id] = nil
				end
			else
				nextwake = min(nextwake, remaining)
			end
		end

		for id, data in precise do
			local remaining = data.End - now

			if remaining <= 0 then
				precise[id] = nil
				precise_group[id] = nil
				precise_collected[id] = nil
			else
				nextwake = min(nextwake, remaining)
			end
		end

		for id, token in duped_id_map do
			local remaining = token.End - now

			if remaining <= 0 then
				duped_id_map[id] = nil
				token.Bucket[id] = nil
			else
				nextwake = min(nextwake, remaining)
			end
		end

		for i = 1, expire_count do
			local bucket = expire_buckets[i]
			for pos, data in bucket do
				local remaining = data.End - now

				if remaining <= 0 then
					bucket[pos] = nil
				else
					nextwake = min(nextwake, remaining)
				end
			end
		end

		for data in cog_saws do
			local remaining = data.End - now

			if remaining <= 0 then
				cog_saws[data] = nil
			else
				nextwake = min(nextwake, remaining)
			end
		end

		for i = 1, petal_count do
			local petals = petal_buckets[i]
			for key, entry in petals do
				local end_time = if type(entry) == "table" then (entry).End else (entry)
				local remaining = end_time - now

				if remaining <= -0.25 then
					petals[key] = nil
					if type(entry) == "table" and (entry).ID ~= nil and petals_id_map then
						petals_id_map[(entry).ID] = nil
					end
				elseif remaining > 0 then
					nextwake = min(nextwake, remaining)
				else
					nextwake = min(nextwake, 0.25)
				end
			end
		end

		wait(clamp(nextwake, 0.05, 1))
	end
end)

__ATLAS_REQUIRE("@s/listeners/events/monsters")
__ATLAS_REQUIRE("@s/listeners/events/particles")

__ATLAS_REQUIRE("@s/listeners/functions/alerts")
__ATLAS_REQUIRE("@s/listeners/functions/monsters")
__ATLAS_REQUIRE("@s/listeners/functions/movement")
__ATLAS_REQUIRE("@s/listeners/functions/particles")
__ATLAS_REQUIRE("@s/listeners/functions/tokens")
return true
end

__ATLAS_MODS["@s/listeners/state"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Hooks = setmetatable({}, { __mode = "k" })
















local Items = {}

--darklua breaks if I do require()()
local list = {
	__ATLAS_REQUIRE("@s/listeners/state/alerts"),
	__ATLAS_REQUIRE("@s/listeners/state/balloons"),
	__ATLAS_REQUIRE("@s/listeners/state/blooms"),
	__ATLAS_REQUIRE("@s/listeners/state/clouds"),
	__ATLAS_REQUIRE("@s/listeners/state/duped"),
	__ATLAS_REQUIRE("@s/listeners/state/flowers"),
	__ATLAS_REQUIRE("@s/listeners/state/marks"),
	__ATLAS_REQUIRE("@s/listeners/state/monsters"),
	__ATLAS_REQUIRE("@s/listeners/state/particles"),
	__ATLAS_REQUIRE("@s/listeners/state/passives"),
	__ATLAS_REQUIRE("@s/listeners/state/rbc_mobs"),
	__ATLAS_REQUIRE("@s/listeners/state/sprouts"),
	__ATLAS_REQUIRE("@s/listeners/state/tokens"),
}

for _, fn in list do
	fn(Items)
end

return {
	Items = Items,
	List = Hooks,
}
end

__ATLAS_MODS["@s/listeners/state/alerts"] = function()





return nil
end

__ATLAS_MODS["@s/listeners/state/balloons"] = function()
local Types = __ATLAS_REQUIRE("@s/types")










return function(items)
	items.Balloon = {}
end
end

__ATLAS_MODS["@s/listeners/state/blooms"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
















return function(items)
	items.Bloom = {}
end
end

__ATLAS_MODS["@s/listeners/state/clouds"] = function()
local Types = __ATLAS_REQUIRE("@s/types")










return function(items)
	items.Cloud = {}
end
end

__ATLAS_MODS["@s/listeners/state/duped"] = function()
local Types = __ATLAS_REQUIRE("@s/types")































return function(items)
	items.DupedIdMap = {}
	items.DupedTokens = {}
	items.DupedBear = {}
	items.DupedSmiley = {}
end
end

__ATLAS_MODS["@s/listeners/state/flowers"] = function()
local Types = __ATLAS_REQUIRE("@s/types")











return function(items)
	items.Leaves = {}
	items.Sparkles = {}
	items.AntFire = {}
end
end

__ATLAS_MODS["@s/listeners/state/marks"] = function()
local Types = __ATLAS_REQUIRE("@s/types")





























return function(items)
	items.Mark = {}
	items.PreciseMark = {}
end
end

__ATLAS_MODS["@s/listeners/state/monsters"] = function()
local Types = __ATLAS_REQUIRE("@s/types")













































return function(items)
	items.KillTime = {}
	items.Mob = {}

	items.Aphid = {}
	items.StickBug = {}
	items.Snowbear = {}
	items.WindyMob = {}
	items.Commando = {}
end
end

__ATLAS_MODS["@s/listeners/state/particles"] = function()
local Types = __ATLAS_REQUIRE("@s/types")

--FX






































































































--Events


































return function(items)
	items.Avoid = {}

	--FX
	items.Shower = {}
	items.Bubble = {}
	items.CogSaw = {}
	items.Flame = {}

	items.CrabCoconut = {}
	items.ComboCoconut = {}
	items.Coconut = {}
	items.PuffshroomSpore = {}

	items.Precise = {}
	items.PreciseGroup = {}
	items.PreciseCollected = {}

	--Events
	items.Guiding = {}
	items.Fuzzbomb = {}
end
end

__ATLAS_MODS["@s/listeners/state/passives"] = function()













return nil
end

__ATLAS_MODS["@s/listeners/state/rbc_mobs"] = function()
local Types = __ATLAS_REQUIRE("@s/types")



























local function weak_values()
	return setmetatable({}, { __mode = "v" })
end

return function(items)
	items.RbcMobsIdToBucket = weak_values()
	items.GoldCog = weak_values()

	items.Cog = weak_values()
	items.CogTurret = weak_values()
	items.Mech = weak_values()
	items.MegaMech = weak_values()

	items.PartyCog = weak_values()
	items.PartyCogTurret = weak_values()
	items.PartyMech = weak_values()
	items.PartyMegaMech = weak_values()
end
end

__ATLAS_MODS["@s/listeners/state/sprouts"] = function()
local Types = __ATLAS_REQUIRE("@s/types")















return function(items)
	items.Sprout = {}
end
end

__ATLAS_MODS["@s/listeners/state/tokens"] = function()
local Types = __ATLAS_REQUIRE("@s/types")






















































local function create_field_bucket()
	return {
		Token = {},
		PriorityToken = {},
		PriorityTokenLoot = {},
		TreatToken = {},
		TokenLink = {},

		BuffToken = {},
		Petal = {},
	}
end

return function(items)
	local fields = { None = create_field_bucket() }
	for _, field in workspace.FlowerZones:GetChildren() do
		fields[field.Name] = create_field_bucket()
	end

	items.Field = fields
	items.TokensIdMap = {}
	items.PetalsIdMap = {}
	items.Rare = {}
end
end

__ATLAS_MODS["@s/movement"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local Services = __ATLAS_REQUIRE("@s/services")
local RunService = Services.RunService
local Heartbeat = RunService.Heartbeat
local PreRender = RunService.PreRender
local Player = Services.LocalPlayer
local WaitWhile = Services.WaitWhile

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Shops = __ATLAS_REQUIRE("@s/movement/shops")

local Pathfind = __ATLAS_REQUIRE("@s/movement/pathfinding").Pathfind
local Kinematics = __ATLAS_REQUIRE("@s/movement/pathfinding/kinematics")
local Tween = __ATLAS_REQUIRE("@s/movement/tween")
local TweenTo = Tween.TweenTo
local GlideTo = Tween.GlideTo
local HoldAt = Tween.HoldAt
local Walk = __ATLAS_REQUIRE("@s/movement/walk")
local Stopped = Walk.Stopped

local MenuTask = __ATLAS_REQUIRE("@s/tasks/main/2.menus")
local DoDialog = MenuTask.DoDialog
local Dialog = MenuTask.Dialog

local CAVE_RANGE = 500
local CAVE_RANGE_SQ = CAVE_RANGE * CAVE_RANGE
local LAIR_MIN_Y = 10000
local GUMMY_TOUCH_WINDOW = 1.75
local JUMP_POS = Vector3.new(-2, 0, 8)

local params = RaycastParams.new()
params.FilterDescendantsInstances = { workspace.Cave }
params.FilterType = Enum.RaycastFilterType.Include

local GummyLeave
local MoveToGlueDispenser

local function is_lair_destination(waypoint, name)
	return waypoint.Y > LAIR_MIN_Y
		or name == "Glue Dispenser"
		or name == "Gummy Mask"
		or name == "Gummyballer"
		or name == "Gummy Boots"
		or name == "Gummy Bear"
end

local function is_gummy_touch_fresh(now)
	local ts = Items.GummyBee
	if type(ts) ~= "number" then
		return false
	end
	return ((now or os.clock()) - ts) < GUMMY_TOUCH_WINDOW
end

local function get_gummy_statue_target(claimer, platform)
	local best_pos = nil
	local best_y = platform.Position.Y
	if type(claimer.GetDescendants) == "function" then
		for _, desc in claimer:GetDescendants() do
			if desc ~= platform and desc:IsA("BasePart") and desc.Position.Y > best_y + 1.5 then
				best_y = desc.Position.Y
				best_pos = desc.Position
			end
		end
	end
	if best_pos then
		return best_pos
	end
	if claimer:IsA("Model") and type(claimer.GetBoundingBox) == "function" then
		local ok, cf, size = pcall(claimer.GetBoundingBox, claimer)
		if ok and cf and size then
			return cf.Position + Vector3.new(0, size.Y * 0.35, 0)
		end
	end
	return platform.Position + Vector3.new(0, 7, 0)
end

local function Move(waypoint, name, waypoints, skip_cave_exit)
	if not skip_cave_exit and is_lair_destination(waypoint, name) then
		return MoveToGlueDispenser(waypoint)
	end

	if not skip_cave_exit and (State.Root.Position - waypoint).Magnitude > 9 and not GummyLeave() then
		return false
	end

	local root = State.Root
	if (root.Position - waypoint).Magnitude > 9 then
		if StateConfig["tween_enabled"] == true then
			if not TweenTo(waypoint, StateConfig["tween_speed"]) then
				return false
			end
		else
			if not Pathfind(waypoint, name, waypoints) then
				return false
			end

			WaitWhile(function()
				return root.AssemblyLinearVelocity.Magnitude > 0.1
			end, 2)

			if (root.Position - waypoint).Magnitude > 9 then
				return false
			end
		end
	end
	return true
end

MoveToGlueDispenser = function(waypoint)
	local character = State.Character
	local humanoid = State.Humanoid
	local root = State.Root

	if root.Position.Y < LAIR_MIN_Y and (root.Position - waypoint).Magnitude > CAVE_RANGE then
		local ok_c, cache = pcall(Remotes.Cache)
		local gumdrops = if ok_c and type(cache) == "table" and type(cache.Eggs) == "table"
			then (cache.Eggs.Gumdrops or 0)
			else 1
		if gumdrops <= 0 then
			if State.Console then
				State.Console.Warn("Gummy Lair: No Gumdrops available to enter")
			end
			return false
		end

		local toys = workspace:FindFirstChild("Toys")
		local claimer = if toys then toys:FindFirstChild("Gummy Bee Claimer") else nil
		local platform = if claimer then claimer:FindFirstChild("Platform") else nil

		if not claimer or not platform or not platform:IsA("BasePart") then
			return false
		end

		local approach_pos = platform.Position + JUMP_POS
		if not Move(approach_pos, "Gummy Bee Claimer", nil, true) then
			return false
		end

		-- Wait out Gumdrops 2s cooldown BEFORE jumping so Gumdrops fires immediately inside the 2s touch window
		local now_srv = workspace:GetServerTimeNow()
		local last = if ok_c and type(cache) == "table" and type(cache.PlayerActiveTimes) == "table"
			then cache.PlayerActiveTimes.Gumdrops
			else nil
		local cooldown = if type(last) == "number" then math.clamp(2.1 - (now_srv - last), 0, 2.1) else 0

		while cooldown > 0 and not Stopped(humanoid) do
			cooldown -= Heartbeat:Wait()
		end
		if Stopped(humanoid) then
			return false
		end

		-- Backup GUI Alerts listener in case ReceiveAlert hook missed the alert callback
		local alert_conn = nil
		local pgui = if Player and type(Player.FindFirstChild) == "function"
			then Player:FindFirstChild("PlayerGui")
			else (if Player then (Player).PlayerGui else nil)
		local sgui = if pgui and type(pgui.FindFirstChild) == "function" then pgui:FindFirstChild("ScreenGui") else nil
		local alerts_gui = if sgui and type(sgui.FindFirstChild) == "function" then sgui:FindFirstChild("Alerts") else nil
		if alerts_gui and alerts_gui.ChildAdded then
			alert_conn = alerts_gui.ChildAdded:Connect(function(child)
				if child:IsA("TextLabel") then
					task.defer(function()
						if child.Parent and string.find(child.Text, "The Gummy Bee wants", 1, true) then
							Items.GummyBee = os.clock()
						end
					end)
				end
			end)
		end

		local statue_pos = get_gummy_statue_target(claimer, platform)
		local plat_pos = platform.Position
		Items.GummyBee = nil

		-- Actively jump and walk onto the Gummy Bee statue (up to 4 attempts) until fresh server touch alert fires
		local triggered = false
		for attempt = 1, 4 do
			if Stopped(humanoid) then
				break
			end
			if not Walk.WaitUntilLanded(character, humanoid) then
				break
			end

			local climb_target = if attempt % 2 == 1 then statue_pos else plat_pos + Vector3.new(0, 6, 0)
			if attempt > 1 then
				Walk.WalkTo(humanoid, root, approach_pos, 4, false, nil, nil, false, true)
			end

			Walk.Jump()
			local attempt_end = os.clock() + 1.15
			local cx, cz = climb_target.X, climb_target.Z

			while os.clock() < attempt_end and not Stopped(humanoid) do
				if is_gummy_touch_fresh() then
					triggered = true
					break
				end
				local p = root.Position
				local dx, dz = cx - p.X, cz - p.Z
				local dsq = dx * dx + dz * dz
				if dsq > 1 then
					local inv = 1 / math.sqrt(dsq)
					humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
				else
					humanoid:Move(Vector3.zero, false)
				end
				PreRender:Wait()
			end

			if triggered then
				break
			end
			task.wait(0.15)
		end

		if alert_conn then
			pcall(alert_conn.Disconnect, alert_conn)
		end

		-- Never waste Gumdrops if the Gummy Bee statue did not ask for them within the 2s BSS server window
		if not triggered and not is_gummy_touch_fresh() then
			if State.Console then
				State.Console.Warn("Gummy Lair: Gummy Bee prompt did not trigger — skipped Gumdrops")
			end
			return false
		end

		humanoid:Move(Vector3.zero, false)
		Remotes.Event.PlayerActivesCommand({
			Name = "Gumdrops",
		})
		Items.GummyBee = nil

		local wx, wy, wz = waypoint.X, waypoint.Y, waypoint.Z
		if
			not WaitWhile(function()
				if Stopped(humanoid) then
					return false
				end
				local p = root.Position
				if p.Y > LAIR_MIN_Y then
					return false
				end
				local dx, dy, dz = p.X - wx, p.Y - wy, p.Z - wz
				return dx * dx + dy * dy + dz * dz > CAVE_RANGE_SQ
			end, 4) or Stopped(humanoid)
		then
			return false
		end

		if root.Position.Y < LAIR_MIN_Y and (root.Position - waypoint).Magnitude > CAVE_RANGE then
			return false
		end

		if not Walk.WaitUntilLanded(character, humanoid) then
			return false
		end
	end

	return Walk.WalkTo(humanoid, root, waypoint, 8, true)
end

GummyLeave = function()
	if (State.Root.Position - Shops.GummyBearShop).Magnitude >= CAVE_RANGE then
		return true
	end

	if table.find(Remotes.Cache().Accessories, "Gummy Mask") then
		local npc = workspace.NPCs["Gummy Bear"]
		if not Move(npc.Platform.Position, "Gummy Bear", nil, true) then
			return false
		end

		-- stylua: ignore start
		Remotes.Button("NPCs", nil, Player, npc)
		local visible = WaitWhile(function() return not Dialog.Visible end, 4)
		-- stylua: ignore end

		if not visible then
			return false
		end

		local root = State.Root
		local ok = DoDialog()

		if not ok then
			return false
		end

		local ppos = npc.Platform.Position
		local px, py, pz = ppos.X, ppos.Y, ppos.Z
		if
			not WaitWhile(function()
				local p = root.Position
				local dx, dy, dz = p.X - px, p.Y - py, p.Z - pz
				return dx * dx + dy * dy + dz * dz < CAVE_RANGE_SQ
			end, 4)
		then
			return false
		end
	else
		State.Humanoid.Health = 0
		Player.CharacterAdded:Wait()
		task.wait(1)
	end

	return not Context.Cancelled
end

local CLOUD_BOOSTS = {
	"Cloud Boost",
	"Cloud Boost+",
}
local TOKEN_CONFIRM_TIMEOUT = 0.18
local WALK_TOKEN_CONFIRM_TIMEOUT = 0.08
local TWEEN_TOKEN_ARRIVE_XZ_SQ = 4.0 -- 2.0 studs XZ
local TWEEN_TOKEN_ARRIVE_3D_SQ = 16.0 -- < 4.0 studs 3D (strictly inside BSS < 5.0 stud sphere)
local WALK_TOKEN_ARRIVE_XZ_SQ = 12.25 -- 3.5 studs XZ (inside BSS < 5.0 stud sphere for normal |dy|)
local WALK_TOKEN_ARRIVE_3D_SQ = 21.16 -- 4.6 studs 3D (strictly inside BSS < 5.0 stud sphere)
local WALK_HOLD_RECENTER_XZ_SQ = 12.25 -- only steer back if momentum exited 3.5-stud pickup zone

local function walk_move_scaled(humanoid, dx, dz, dist_sq, ws)
	if dist_sq <= 1e-4 then
		humanoid:Move(Vector3.zero, false)
		return 0
	end
	local dist = math.sqrt(dist_sq)
	-- Only trim speed above 65 WS in the final 3..6 studs (floor 58 studs/s) so tokens stay >=100ms
	-- inside BSS's 5-stud sphere without crawling at 20 studs/s and letting other tokens expire
	local scale = 1.0
	if ws > 65 then
		local brake_d = math.clamp((ws - 55) * 0.1, 3.0, 6.0)
		if dist < brake_d then
			local min_scale = math.clamp(58 / ws, 0.35, 1.0)
			local t = math.clamp((dist - 2.0) / math.max(brake_d - 2.0, 1.0), 0, 1)
			scale = min_scale + (1.0 - min_scale) * t
		end
	end
	local inv = scale / dist
	humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
	return scale
end

local function resolve_tween_y(ty, player_y, has_bucket, is_cloud)
	local field_pos = State.FieldPosition
	if field_pos then
		local stand_y = field_pos.Y + 3.0
		if math.abs(stand_y - player_y) <= 12 and (is_cloud or not has_bucket or ty == 0 or math.abs(ty - stand_y) <= 10) then
			-- Keep a flat glide across the field plane; only dip if a token sits >3.5 studs below it
			if ty > 0 and has_bucket and not is_cloud and (stand_y - ty) > 3.5 then
				return ty + 3.0
			end
			return stand_y
		end
	end
	return player_y
end

local function FarmParticle(
	target,
	range,
	bucket,
	id,
	remove,
	collect,
	moving,
	cloud
)
	local root = State.Root
	local humanoid = State.Humanoid

	local range_sq = range * range
	local start = os.clock()
	local static_pos = if moving then nil else target
	local static_x = if static_pos then static_pos.X else 0
	local static_y = if static_pos then static_pos.Y else 0
	local static_z = if static_pos then static_pos.Z else 0
	local tokens_id_map = Items.TokensIdMap
	local max_glide_hops = if moving then 6 else 3

	local walking = nil
	local win_dt = 0
	local win_start_dist = nil
	local glide_hops = 0
	local last_move_scale = 1.0
	local player_pos = root.Position

	while true do
		if Context.Cancelled or Context.Cancelled2 or bucket and id and not bucket[id] then
			return false
		end
		if bucket and id and tokens_id_map then
			local entry = (tokens_id_map)[id]
			if entry and entry.End and entry.End <= os.clock() then
				(tokens_id_map)[id] = nil
				local b_any = bucket
				b_any[id] = nil
				if entry.Bucket2 then
					entry.Bucket2[id] = nil
				end
				return false
			end
		end

		local tx, ty, tz
		if moving then
			local pos = (target).Position
			tx, ty, tz = pos.X, pos.Y, pos.Z
		else
			tx, ty, tz = static_x, static_y, static_z
		end

		local dx = tx - player_pos.X
		local dz = tz - player_pos.Z
		local distance = dx * dx + dz * dz

		local use_tween = StateConfig["tween_enabled"] == true and StateConfig["tween_farm"] == true
		local is_tracked_token = remove == true
			and bucket ~= nil
			and id ~= nil
			and tokens_id_map ~= nil
			and (tokens_id_map)[id] ~= nil

		if use_tween and is_tracked_token then
			local target_y = resolve_tween_y(ty, player_pos.Y, true, cloud)
			local dy_tok = ty - player_pos.Y
			local dy_goal = math.abs(target_y - player_pos.Y)

			if
				distance <= TWEEN_TOKEN_ARRIVE_XZ_SQ
				and dy_goal <= 1.5
				and (distance + dy_tok * dy_tok) < TWEEN_TOKEN_ARRIVE_3D_SQ
			then
				local hold_pos = Vector3.new(tx, target_y, tz)
				local is_collected = function()
					return Context.Cancelled == true
						or Context.Cancelled2 == true
						or (bucket)[id] == nil
						or (tokens_id_map)[id] == nil
				end

				if HoldAt then
					HoldAt(hold_pos, TOKEN_CONFIRM_TIMEOUT, is_collected, true)
				else
					Heartbeat:Wait()
				end

				local b_any = bucket
				if b_any[id] ~= nil then
					b_any[id] = nil
				end
				-- Return false just like walking when BSS server collects a token so run_fallback()
				-- immediately chains to the next token instead of detouring to 34.flower
				return false
			end
		elseif not use_tween and is_tracked_token then
			local dy_tok = ty - player_pos.Y
			local inside_3d = (distance + dy_tok * dy_tok) < WALK_TOKEN_ARRIVE_3D_SQ
				or (distance <= 4.0 and math.abs(dy_tok) > 4.0)
			if distance <= WALK_TOKEN_ARRIVE_XZ_SQ and inside_3d then
				local hold_end = os.clock() + WALK_TOKEN_CONFIRM_TIMEOUT
				local cur_p = player_pos
				while os.clock() < hold_end do
					if
						Context.Cancelled
						or Context.Cancelled2
						or (bucket)[id] == nil
						or (tokens_id_map)[id] == nil
					then
						break
					end
					local cx, cz = static_x, static_z
					if moving then
						local mp = (target).Position
						cx, cz = mp.X, mp.Z
					end
					local cdx, cdz = cx - cur_p.X, cz - cur_p.Z
					local cd_sq = cdx * cdx + cdz * cdz
					if cd_sq > WALK_HOLD_RECENTER_XZ_SQ then
						local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
						walk_move_scaled(humanoid, cdx, cdz, cd_sq, ws)
					else
						humanoid:Move(Vector3.zero, false)
					end
					PreRender:Wait()
					cur_p = root.Position
				end
				local b_any = bucket
				if b_any[id] ~= nil then
					b_any[id] = nil
				end
				return false
			end
		elseif distance < range_sq then
			if cloud then
				local now = os.time()
				for _, v in CLOUD_BOOSTS do
					local started = Remotes.GetBuffInfo(v)
					if started and now - started < 1 then
						cloud = nil
						break
					end
				end

				if not (walking and distance > 9) then
					walking = nil
					win_dt = 0
					win_start_dist = nil
					Heartbeat:Wait()
					player_pos = root.Position
					continue
				end
			else
				if use_tween and remove and bucket and id then
					Heartbeat:Wait()
				end
				if collect and id then
					Items.PreciseCollected[id] = true
				elseif remove and bucket and id then
					bucket[id] = nil
				end

				return true
			end
		end

		if use_tween then
			glide_hops += 1
			if glide_hops > max_glide_hops then
				if remove and bucket and id then
					local b_any = bucket
					b_any[id] = nil
				end
				return false
			end

			local target_y = resolve_tween_y(ty, player_pos.Y, bucket ~= nil, cloud)
			local should_abort = if bucket ~= nil and id ~= nil
				then function()
					if not (bucket)[id] then
						return true
					end
					if is_tracked_token and (tokens_id_map)[id] == nil then
						return true
					end
					return false
				end
				else nil
			local dyn_target = if moving
				then function()
					return (target).Position
				end
				else nil

			local goal = Vector3.new(tx, target_y, tz)
			local ok = if GlideTo
				then GlideTo(goal, StateConfig["tween_speed"], should_abort, dyn_target, true)
				else TweenTo(goal, StateConfig["tween_speed"], false, true, should_abort)
			if not ok then
				return false
			end
			walking = true
			player_pos = root.Position
			continue
		end

		walking = true
		local cur_ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		if is_tracked_token or (not cloud and range <= 4.5) then
			last_move_scale = walk_move_scaled(humanoid, dx, dz, distance, cur_ws)
		elseif distance > 1e-4 then
			local inv = 1 / math.sqrt(distance)
			humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
			last_move_scale = 1.0
		else
			humanoid:Move(Vector3.zero, false)
			last_move_scale = 0
		end
		local dt = PreRender:Wait()

		player_pos = root.Position
		if os.clock() - start > 0.2 then
			if win_start_dist == nil then
				local ctx, ctz
				if moving then
					local cur_target = (target).Position
					ctx, ctz = cur_target.X, cur_target.Z
				else
					ctx, ctz = static_x, static_z
				end
				local cdx = ctx - player_pos.X
				local cdz = ctz - player_pos.Z
				win_start_dist = math.sqrt(cdx * cdx + cdz * cdz)
				win_dt = 0
			else
				win_dt += dt
				if win_dt >= 0.35 then
					local ctx, ctz
					if moving then
						local cur_target = (target).Position
						ctx, ctz = cur_target.X, cur_target.Z
					else
						ctx, ctz = static_x, static_z
					end
					local cdx = ctx - player_pos.X
					local cdz = ctz - player_pos.Z
					local cur_dist = math.sqrt(cdx * cdx + cdz * cdz)
					local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
					local expected = math.max(1.0, ws * math.max(last_move_scale, 0.2) * 0.12) * win_dt
					if (win_start_dist - cur_dist) < expected then
						return false
					end
					win_start_dist = cur_dist
					win_dt = 0
				end
			end
		else
			win_start_dist = nil
			win_dt = 0
		end
	end
end

return {
	Move = Move,
	TweenTo = TweenTo,
	GummyLeave = GummyLeave,
	FarmParticle = FarmParticle,
	IsLairDestination = is_lair_destination,
	IsGummyTouchFresh = is_gummy_touch_fresh,
	GetGummyStatueTarget = get_gummy_statue_target,
	ResolveTweenY = resolve_tween_y,
}
end

__ATLAS_MODS["@s/movement/face"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Stopped = __ATLAS_REQUIRE("@s/movement/walk").Stopped

local Services = __ATLAS_REQUIRE("@s/services")
local UserInputService = Services.UserInputService
local Heartbeat = Services.RunService.Heartbeat
local Player = Services.LocalPlayer

local function is_enabled()
	return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
end

local function lock_button()
	local gui = Player.PlayerGui
	--ShiftLockButton is mobile
	--BottomLeftControl is desktop

	for _, name in { "ShiftLockButton", "BottomLeftControl" } do
		local container = gui:FindFirstChild(name)

		if container then
			-- stylua: ignore start
			local button = container:FindFirstChild("ShiftLockButton")
			if button and button:IsA("GuiButton") then return button end
		end
	end

	return nil
end

local function ShiftLock(enabled)
	if enabled == is_enabled() then
		return true
	end

	local humanoid = State.Humanoid
	local button = lock_button()

	if not button then
		UserSettings().GameSettings.ControlMode = Enum.ControlMode.MouseLockSwitch
		local end_time = os.clock() + 1

		while not button and os.clock() < end_time and Heartbeat:Wait() do
			if Stopped(humanoid) then
				return false
			end

			button = lock_button()
		end
	end

	if button then
		firesignal(button.MouseButton1Click)
	end

	return false
end

return {
	ShiftLock = ShiftLock,
}
end

__ATLAS_MODS["@s/movement/field"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Remotes = __ATLAS_REQUIRE("@s/remotes")

local flower_zones = workspace.FlowerZones
local FieldNames = {}

local FieldSearch





 = {}

local AllFields = {}
local BlueFields = {}
local RedFields = {}
local WhiteFields = {}

local DEFAULT_SIZE_OFFSET = Vector3.new(-5, 0, -5)
local SIZE_OFFSETS = {
	["Ant Field"] = Vector3.new(1, 0, 9),
	["Bamboo Field"] = Vector3.new(-11, 0, -13),
	["Clover Field"] = Vector3.new(-10, 0, -10),
	["Coconut Field"] = Vector3.new(-10, 0, -10),
	["Dandelion Field"] = Vector3.new(-10, 0, -10),
	["Mountain Top Field"] = Vector3.new(-10, 0, -10),
	["Mushroom Field"] = Vector3.new(-10, 0, -10),
	["Pine Tree Forest"] = Vector3.new(-10, 0, -10),
	["Pineapple Patch"] = Vector3.new(-10, 0, -10),
	["Pumpkin Patch"] = Vector3.new(-10, 0, -10),
	["Rose Field"] = Vector3.new(-10, 0, -10),
	["Spider Field"] = Vector3.new(-10, 0, -10),
	["Strawberry Field"] = Vector3.new(-10, 0, -10),
	["Stump Field"] = Vector3.new(-25, 0, -25),
	["Sunflower Field"] = Vector3.new(-10, 0, -10),
}

local DEFAULT_HALF = Vector3.new(5, 100, 5)
local HALF = {
	["Clover Field"] = Vector3.new(0, 100, 5),
	["Blue Flower Field"] = Vector3.new(5, 100, 0),
	["Stump Field"] = Vector3.new(-5, 100, -5),
	["Pepper Patch"] = Vector3.new(5, 100, 15),
}

local SKIP_COLOR_GROUP = {
	["Clover Field"] = true,
	["Cactus Field"] = true,
	["Mountain Top Field"] = true,
}

-- stylua: ignore
local BEE_ZONES = {
	{ req = 0, fields = { "Blue Flower Field", "Clover Field", "Dandelion Field", "Sunflower Field", "Mushroom Field" } },
	{ req = 5, fields = { "Bamboo Field", "Spider Field", "Strawberry Field" } },
	{ req = 10, fields = { "Pineapple Patch", "Stump Field" } },
	{ req = 15, fields = { "Pine Tree Forest", "Rose Field", "Cactus Field", "Pumpkin Patch" } },
	{ req = 25, fields = { "Mountain Top Field" } },
	{ req = 35, fields = { "Coconut Field", "Pepper Patch" } },
}

local function Set(name, farming, follow)
	local offset = SIZE_OFFSETS[name] or DEFAULT_SIZE_OFFSET
	local field = flower_zones[name]
	local size = field.Size

	State.Field = field
	State.FieldPosition = field.Position
	State.FieldName = name
	State.FieldSize = Vector3.new(size.X + offset.X, 0, size.Z + offset.Z)

	if farming then
		State.FarmingField = field
		State.FarmingFieldName = name
	end
end

local function Find(pos)
	local px, py, pz = pos.X, pos.Y, pos.Z
	for _, f in FieldSearch do
		local min, max = f.min, f.max
		if px >= min.X and px <= max.X and py >= min.Y and py <= max.Y and pz >= min.Z and pz <= max.Z then
			return f.name
		end
	end
	return nil
end

local function Load()
	table.clear(FieldSearch)
	table.clear(FieldNames)
	table.clear(AllFields)

	table.clear(BlueFields)
	table.clear(RedFields)
	table.clear(WhiteFields)

	local bees = Remotes.StatTools.CountBees() or 0
	State.Bees = bees

	for _, zone in BEE_ZONES do
		table.move(zone.fields, 1, #zone.fields, #AllFields + 1, AllFields)
		local req = zone.req

		if bees < req then
			continue
		end

		for _, name in zone.fields do
			FieldNames[name] = true

			if not SKIP_COLOR_GROUP[name] then
				local color = flower_zones[name]:FindFirstChild("ColorGroup")
				local group = if color then color.Value else nil

				if group == "Blue" then
					table.insert(BlueFields, name)
				elseif group == "Red" then
					table.insert(RedFields, name)
				else
					table.insert(WhiteFields, name)
				end
			end
		end
	end

	for name in FieldNames do
		local field = flower_zones[name]
		local half = field.Size * 0.5 + (HALF[name] or DEFAULT_HALF)
		local pos = field.Position

		-- stylua: ignore
		table.insert(FieldSearch, {
			name = name,
			min = pos - half,
			max = pos + half,
		})
	end
end

return {
	FieldSearch = FieldSearch,
	FieldNames = FieldNames,
	AllFields = AllFields,

	Set = Set,
	Find = Find,
	Load = Load,

	-- stylua: ignore start
	List = function() return FieldNames end,
	ListBlue = function() return BlueFields end,
	ListRed = function() return RedFields end,
	ListWhite = function() return WhiteFields end,
}
end

__ATLAS_MODS["@s/movement/pathfinding"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local Search = __ATLAS_REQUIRE("@s/movement/pathfinding/search")
local Kinematics = __ATLAS_REQUIRE("@s/movement/pathfinding/kinematics")
local CannonCosts = __ATLAS_REQUIRE("@s/movement/pathfinding/paths/cannon_costs")
local LosFilter = __ATLAS_REQUIRE("@s/movement/pathfinding/los_filter")
local Blocked = __ATLAS_REQUIRE("@s/movement/pathfinding/route_rules")
local FindNodes = __ATLAS_REQUIRE("@s/movement/pathfinding/find_nodes")
local RunCustomPath = __ATLAS_REQUIRE("@s/movement/pathfinding/paths")

local ConfigValues = __ATLAS_REQUIRE("@s/core/config").Values
local TweenTo = __ATLAS_REQUIRE("@s/movement/tween").TweenTo

local Walk = __ATLAS_REQUIRE("@s/movement/walk")
local DistanceSq = Walk.HorizontalDistanceSquared
local Stopped = Walk.Stopped
local InAir = Walk.InAir
local Jump = Walk.Jump
local WalkTo = Walk.WalkTo

local Services = __ATLAS_REQUIRE("@s/services")
local WaitWhile = Services.WaitWhile
local Player = Services.LocalPlayer











local Waypoints = __ATLAS_REQUIRE("@s/movement/pathfinding/mesh_data/waypoints")
local Connections = __ATLAS_REQUIRE("@s/movement/pathfinding/mesh_data/connections")
local EdgeRules = __ATLAS_REQUIRE("@s/movement/pathfinding/mesh_data/edge_rules")
local NodeRules = __ATLAS_REQUIRE("@s/movement/pathfinding/mesh_data/node_rules")
local CannonLinks = __ATLAS_REQUIRE("@s/movement/pathfinding/mesh_data/cannonlinks")
local JumpLinks = __ATLAS_REQUIRE("@s/movement/pathfinding/mesh_data/jumplinks")

local cannon_enabled = false
local jumps_enabled = false

local MAX_REPATHS = 2
local LOS_OFFSET = Vector3.new(0, 2.5, 0)

local function can_merge_los(a, b)
	if not workspace or type(workspace.Raycast) ~= "function" then
		return true
	end
	local p = LosFilter.GetParams()
	if not p then
		return true
	end
	local ok, hit = pcall(workspace.Raycast, workspace, a + LOS_OFFSET, b - a, p)
	return not ok or hit == nil
end

local function apply_links(links, enabled)
	for from, edges in links do
		local neighbors = Connections[from]
		if not neighbors then
			continue
		end

		for to, label in edges do
			neighbors[to] = if enabled then label else nil
		end
	end
end

local function GetPath(
	start,
	destination,
	cannon,
	custom_waypoints,
	custom_connections
)
	if not custom_connections then
		local use_cannon = cannon == true
		if cannon_enabled ~= use_cannon then
			cannon_enabled = use_cannon
			apply_links(CannonLinks, use_cannon)
		end

		local use_jumps = StateConfig.jump_shortcuts == true
		if jumps_enabled ~= use_jumps then
			jumps_enabled = use_jumps
			apply_links(JumpLinks, use_jumps)
		end
	end

	local waypoints = custom_waypoints or Waypoints
	local connections = custom_connections or Connections
	local blocked = if not custom_connections then Blocked(EdgeRules, NodeRules) else nil

	-- stylua: ignore start
	local from, to = FindNodes(start, destination, waypoints, blocked and blocked.Nodes)
	if not from or not to then return nil end
	-- stylua: ignore end

	local cannon_links = if cannon and not custom_connections then CannonLinks else nil
	if not custom_connections then
		local ok_g, raw_g = pcall(function()
			return if workspace then (workspace).Gravity else nil
		end)
		local ws, jump_vel, gravity = Kinematics.ReadHumanoidKinematics(
			State.Humanoid,
			if ok_g then raw_g else nil
		)
		local search_opts = {
			WalkSpeed = ws,
			JumpVelocity = jump_vel,
			Gravity = gravity,
			CannonCosts = if cannon then CannonCosts.Costs else nil,
			JumpLinks = if jumps_enabled then JumpLinks else nil,
		}
		return Search(waypoints, connections, from, to, start, destination, cannon_links, blocked, search_opts)
	end
	return Search(waypoints, connections, from, to, start, destination, cannon_links, blocked)
end

local function Pathfind(waypoint, name, waypoints)
	if ConfigValues["tween_enabled"] == true then
		return TweenTo(waypoint, ConfigValues["tween_speed"])
	end

	local character = State.Character
	local humanoid = State.Humanoid
	local root = State.Root

	local draw_route = if _G.dev and StateConfig.dev_draw_paths
		then __ATLAS_REQUIRE("@s/movement/pathfinding/draw_route")
		else nil

	local max_attempts = if waypoints == nil then MAX_REPATHS else 0

	for attempt = 0, max_attempts do
		-- stylua: ignore start
		Walk.WaitUntilLanded(character, humanoid)
		if Stopped(humanoid) then return false end
		-- stylua: ignore end

		if attempt > 0 and DistanceSq(root.Position, waypoint) <= 25 then
			return true
		end

		local raw_path = if attempt == 0 and waypoints
			then waypoints
			else GetPath(root.Position, waypoint, StateConfig.cannon)

		if not raw_path then
			if attempt == 0 then
				local notify = State.Notify
				if notify then
					notify("No path found", name or "<no name>", { Type = "error" })
				else
					warn("No path found:", name or "<no name>")
				end

				if DistanceSq(root.Position, Player.SpawnPos.Value.Position) > 81 then
					humanoid.Health = 0
					local wait_end = os.clock() + 10
					while State.Active and os.clock() < wait_end and (not State.Humanoid or State.Humanoid.Health <= 0) do
						task.wait(0.25)
					end
				end

				task.wait(1)
			end
			return false
		end

		local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		local path = if waypoints == nil
			then Kinematics.SmoothCollinear(raw_path, math.clamp(ws * 0.85, 32, 65), can_merge_los)
			else raw_path

		local overlay = if draw_route then draw_route.Draw(root.Position, path) else nil
		local success = true

		for i, point in path do
			if Stopped(humanoid) then
				success = false
				break
			end

			local label = point.Label
			local should_jump = label == "Jump" or label == "Jump1"

			if label ~= "" and not should_jump then
				if RunCustomPath(label, point.Position) == false then
					success = false
					break
				end
			else
				local target = point.Position
				local start_y = root.Position.Y

				if should_jump then
					local ok_v, vel = pcall(function()
						return root.AssemblyLinearVelocity
					end)
					local horiz_vel = if ok_v and vel then math.sqrt(vel.X * vel.X + vel.Z * vel.Z) else 0
					local settle = Kinematics.JumpSettleDelay(humanoid.WalkSpeed, horiz_vel, label == "Jump1")
					if settle > 0 then
						task.wait(settle)
					end

					local distance

					WaitWhile(function()
						distance = DistanceSq(root.Position, target)
						return distance > 16 and not Stopped(humanoid) and InAir(character, humanoid)
					end, 4)

					if Stopped(humanoid) then
						success = false
						break
					end

					if distance > 16 or math.abs(start_y - target.Y) > 2 then
						Jump()
					end
				end

				local next_point = path[i + 1]
				local precision = next_point == nil or next_point.Label ~= "" or should_jump
				if not WalkTo(humanoid, root, target, 4, false, next_point and next_point.Position, start_y, false, precision) then
					success = false
					break
				end
			end
		end

		if draw_route then
			draw_route.Clear(overlay)
		end

		if success then
			return true
		end
		if Stopped(humanoid) or attempt >= max_attempts then
			return false
		end
	end

	return false
end

return {
	GetPath = GetPath,
	Pathfind = Pathfind,
}
end

__ATLAS_MODS["@s/movement/pathfinding/draw_route"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local folder

local PATH_COLOR = Color3.fromRGB(170, 195, 235)
local WAYPOINT_COLOR = Color3.fromRGB(170, 195, 235)
local WAYPOINT_SIZE = Vector3.new(1.6, 1.6, 1.6)
local ENDPOINT_SIZE = Vector3.new(2.2, 2.2, 2.2)

local function Clear(route)
	if route then
		folder = nil
		route:Destroy()
	end
end

local function Destroy()
	Clear(folder)
end

local function part(parent, name, frame, size, color)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.CFrame = frame
	part.Size = size
	part.Color = color
	part.Parent = parent
	return part
end

local function label(parent, position, text, color)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(100, 20)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 1.8, 0)
	billboard.MaxDistance = 90
	billboard.AlwaysOnTop = true
	billboard.Parent = part(parent, text, CFrame.new(position), ENDPOINT_SIZE, color)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.TextSize = 14
	label.Text = text
	label.Parent = billboard
end

local function Draw(start, path)
	Clear(folder)
	local last = path[#path]

	if not last then
		return nil
	end

	local route = Instance.new("Folder")
	folder = route

	local goal = last.Position
	local from = start

	for _, point in path do
		local to = point.Position
		local old_from = from
		from = to

		if to ~= start and to ~= goal and to ~= old_from then
			local marker = part(route, "Waypoint", CFrame.new(to), WAYPOINT_SIZE, WAYPOINT_COLOR)
			marker.Shape = Enum.PartType.Ball
		end

		local delta = to - old_from
		local length = delta.Magnitude

		if length > 0 then
			local direction = delta / length
			local axis = if math.abs(direction.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis

			local right = direction:Cross(axis).Unit
			local up = right:Cross(direction)

			local frame = CFrame.fromMatrix((old_from + to) / 2, right, up, -direction)
			part(route, "Segment", frame, Vector3.new(0.32, 0.32, length), PATH_COLOR)
		end
	end

	if start == goal then
		label(route, start, "Start / End", WAYPOINT_COLOR)
	else
		label(route, start, "Start", WAYPOINT_COLOR)
		label(route, goal, "End", WAYPOINT_COLOR)
	end

	route.Parent = workspace
	return route
end

return {
	Draw = Draw,
	Clear = Clear,
	Destroy = Destroy,
}
end

__ATLAS_MODS["@s/movement/pathfinding/find_nodes"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local BuildNearestIndex = __ATLAS_REQUIRE("@s/movement/pathfinding/nearest")
local LosFilter = __ATLAS_REQUIRE("@s/movement/pathfinding/los_filter")

local Waypoints = __ATLAS_REQUIRE("@s/movement/pathfinding/mesh_data/waypoints")
local nearest_index

local START_LIMIT = 100
local START_LIMIT_SQ = START_LIMIT * START_LIMIT

local function FindNodes(
	start,
	destination,
	points,
	blocked_nodes
)
	local params = LosFilter.GetParams()
	if points == Waypoints then
		local nearest = nearest_index or BuildNearestIndex(Waypoints)
		nearest_index = nearest

		local from = nearest(start, START_LIMIT, params, blocked_nodes)
		return from, if from and destination then nearest(destination, nil, nil, blocked_nodes) else nil
	end

	local start_serial
	local start_best = START_LIMIT_SQ

	local goal_serial
	local goal_best = math.huge

	local sx, sy, sz = start.X, start.Y, start.Z
	local has_dest = destination ~= nil
	local gx = if destination then destination.X else 0
	local gy = if destination then destination.Y else 0
	local gz = if destination then destination.Z else 0

	for serial, position in points do
		if blocked_nodes and blocked_nodes[serial] then
			continue
		end

		local px, py, pz = position.X, position.Y, position.Z
		local dx, dy, dz = px - sx, py - sy, pz - sz
		local start_dist = dx * dx + dy * dy + dz * dz

		if start_dist < start_best and not workspace:Raycast(start, Vector3.new(dx, dy, dz), params) then
			start_serial = serial
			start_best = start_dist
		end

		if has_dest then
			local gdx, gdy, gdz = gx - px, gy - py, gz - pz
			local goal_dist = gdx * gdx + gdy * gdy + gdz * gdz

			if goal_dist < goal_best then
				goal_serial = serial
				goal_best = goal_dist
			end
		end
	end

	return start_serial, goal_serial
end

return FindNodes
end

__ATLAS_MODS["@s/movement/pathfinding/kinematics"] = function()
local Types = __ATLAS_REQUIRE("@s/types")

local DEFAULT_WALK_SPEED = 28
local MIN_WALK_SPEED = 16
local MAX_WALK_SPEED = 120
local DEFAULT_JUMP_VEL = 70
local DEFAULT_GRAVITY = 196.2

local JUMP_CLEARANCE_MARGIN = 0.85
local JUMP_LEDGE_PAD = 3.0
local JUMP_STEP_PAD = 3.5

local LABEL_OVERHEAD = {
	Jump = 0.2,
	Jump1 = 0.25,
	MultiJump = 0.5,
	CoconutJump = 0.5,
	DropWait = 0.6,
	TunnelBearDrop = 0.5,
	Night = 0.6,
	KingBeetle = 0.7,
}

local function ClampSpeed(ws)
	if type(ws) ~= "number" or ws ~= ws then
		return DEFAULT_WALK_SPEED
	end
	return math.clamp(ws, MIN_WALK_SPEED, MAX_WALK_SPEED)
end

local function ReadHumanoidKinematics(humanoid, gravity)
	local g = if type(gravity) == "number" and gravity > 10 then gravity else DEFAULT_GRAVITY
	if not humanoid then
		return DEFAULT_WALK_SPEED, DEFAULT_JUMP_VEL, g
	end

	local ok_ws, raw_ws = pcall(function()
		return humanoid.WalkSpeed
	end)
	local ws = ClampSpeed(if ok_ws then raw_ws else nil)

	local jump_vel = DEFAULT_JUMP_VEL
	local ok_use, use_jp = pcall(function()
		return humanoid.UseJumpPower
	end)
	if ok_use and use_jp == false then
		local ok_jh, jh = pcall(function()
			return humanoid.JumpHeight
		end)
		if ok_jh and type(jh) == "number" and jh > 0 then
			jump_vel = math.sqrt(2 * g * jh)
		end
	else
		local ok_jp, jp = pcall(function()
			return humanoid.JumpPower
		end)
		if ok_jp and type(jp) == "number" and jp > 0 then
			jump_vel = jp
		end
	end

	return ws, jump_vel, g
end

local function JumpAirTime(jump_vel, dy, gravity)
	local vy = if type(jump_vel) == "number" and jump_vel > 0 then jump_vel else DEFAULT_JUMP_VEL
	local g = if type(gravity) == "number" and gravity > 10 then gravity else DEFAULT_GRAVITY
	local eff_dy = math.max(dy - JUMP_STEP_PAD, -1000)
	local disc = vy * vy - 2 * g * eff_dy
	if disc < 0 then
		return nil
	end
	return (vy + math.sqrt(disc)) / g
end

local function MaxJumpHorizontal(
	walk_speed,
	jump_vel,
	dy,
	margin,
	gravity
)
	local t_air = JumpAirTime(jump_vel, dy, gravity)
	if not t_air then
		return 0
	end
	local ws = ClampSpeed(walk_speed)
	local eff_margin = if type(margin) == "number" then margin else JUMP_CLEARANCE_MARGIN
	return ws * t_air * eff_margin + JUMP_LEDGE_PAD
end

local function CanClearJumpLink(
	from_pos,
	to_pos,
	walk_speed,
	jump_vel,
	gravity
)
	local dx = to_pos.X - from_pos.X
	local dz = to_pos.Z - from_pos.Z
	local dh = math.sqrt(dx * dx + dz * dz)
	local dy = to_pos.Y - from_pos.Y
	local max_dh = MaxJumpHorizontal(walk_speed, jump_vel, dy, JUMP_CLEARANCE_MARGIN, gravity)
	return max_dh > 0 and dh <= max_dh
end

local function EdgeTimeCost(
	from_pos,
	to_pos,
	label,
	walk_speed,
	cannon_time
)
	if type(cannon_time) == "number" and cannon_time > 0 then
		return cannon_time
	end
	local ws = ClampSpeed(walk_speed)
	local dist = (to_pos - from_pos).Magnitude
	local overhead = LABEL_OVERHEAD[label] or 0
	return dist / ws + overhead
end

local function TurnCosine(prev_pos, target, next_target)
	local ax, az = target.X - prev_pos.X, target.Z - prev_pos.Z
	local bx, bz = next_target.X - target.X, next_target.Z - target.Z
	local alen = math.sqrt(ax * ax + az * az)
	local blen = math.sqrt(bx * bx + bz * bz)
	if alen < 1e-3 or blen < 1e-3 then
		return nil
	end
	return (ax * bx + az * bz) / (alen * blen)
end

local function ArrivalRadius(
	base_radius,
	walk_speed,
	turn_cos,
	precision
)
	if precision or turn_cos == nil or turn_cos < 0.35 then
		return base_radius
	end
	local ws = ClampSpeed(walk_speed)
	local speed_bonus = math.clamp((ws - DEFAULT_WALK_SPEED) * 0.06, 0, 3.5)
	local straight_factor = math.clamp((turn_cos - 0.35) / 0.65, 0, 1)
	return base_radius + speed_bonus * straight_factor
end

local function HasOvershot(start_pos, target, pos, lateral_limit)
	local sx, sz = target.X - start_pos.X, target.Z - start_pos.Z
	local seg_len = math.sqrt(sx * sx + sz * sz)
	if seg_len < 1.0 then
		return false
	end
	local ux, uz = sx / seg_len, sz / seg_len
	local ox, oz = pos.X - target.X, pos.Z - target.Z
	local along = ox * ux + oz * uz
	if along <= 0 then
		return false
	end
	local lateral = math.abs(ox * uz - oz * ux)
	return lateral <= lateral_limit
end

local function EdgeTimeout(distance, walk_speed, min_t, max_t)
	local ws = ClampSpeed(walk_speed)
	local raw = (math.max(distance, 0) / ws) * 2.2 + 2.5
	return math.clamp(raw, min_t or 2.5, max_t or 15.0)
end

local function JumpSettleDelay(walk_speed, horiz_vel, is_jump1)
	if not is_jump1 then
		return 0
	end
	local speed = math.max(ClampSpeed(walk_speed), math.max(horiz_vel, 0))
	if speed <= 46 then
		return 0
	end
	local t = math.clamp((speed - 46) / 39, 0, 1)
	return 0.03 + t * 0.08
end

local function SmoothCollinear(
	path,
	max_segment,
	can_merge
)
	local n = #path
	if n <= 2 then
		return path
	end

	local seg_cap = math.clamp(max_segment or 48, 20, 75)
	local out = { path[1] }
	local anchor = path[1].Position
	local pending = path[2]

	for i = 3, n do
		local candidate = path[i]
		local merged = false

		if pending.Label == "" and candidate.Label == "" then
			local p_pos = pending.Position
			local c_pos = candidate.Position

			if math.abs(p_pos.Y - anchor.Y) <= 1.5 and math.abs(c_pos.Y - anchor.Y) <= 1.5 then
				local cx, cz = c_pos.X - anchor.X, c_pos.Z - anchor.Z
				local chord = math.sqrt(cx * cx + cz * cz)

				if chord <= seg_cap and chord > 1e-3 then
					local cos_ang = TurnCosine(anchor, p_pos, c_pos)
					local ux, uz = cx / chord, cz / chord
					local px, pz = p_pos.X - anchor.X, p_pos.Z - anchor.Z
					local lateral = math.abs(px * uz - pz * ux)

					if cos_ang and cos_ang >= 0.992 and lateral <= 1.5 then
						if not can_merge or can_merge(anchor, c_pos) then
							pending = candidate
							merged = true
						end
					end
				end
			end
		end

		if not merged then
			out[#out + 1] = pending
			anchor = pending.Position
			pending = candidate
		end
	end

	out[#out + 1] = pending
	return out
end

return {
	DEFAULT_WALK_SPEED = DEFAULT_WALK_SPEED,
	MIN_WALK_SPEED = MIN_WALK_SPEED,
	MAX_WALK_SPEED = MAX_WALK_SPEED,
	DEFAULT_JUMP_VEL = DEFAULT_JUMP_VEL,
	DEFAULT_GRAVITY = DEFAULT_GRAVITY,
	LabelOverhead = LABEL_OVERHEAD,

	ClampSpeed = ClampSpeed,
	ReadHumanoidKinematics = ReadHumanoidKinematics,
	JumpAirTime = JumpAirTime,
	MaxJumpHorizontal = MaxJumpHorizontal,
	CanClearJumpLink = CanClearJumpLink,
	EdgeTimeCost = EdgeTimeCost,
	TurnCosine = TurnCosine,
	ArrivalRadius = ArrivalRadius,
	HasOvershot = HasOvershot,
	EdgeTimeout = EdgeTimeout,
	JumpSettleDelay = JumpSettleDelay,
	SmoothCollinear = SmoothCollinear,
}
end

__ATLAS_MODS["@s/movement/pathfinding/los_filter"] = function()
local cached_params = nil

local function GetParams()
	if cached_params then
		return cached_params
	end
	if not workspace or type(workspace.FindFirstChild) ~= "function" then
		return nil
	end

	local ok, params = pcall(function()
		local filter = {}
		for _, folder_name in { "Map", "Gates", "Leaderboards" } do
			local found = workspace:FindFirstChild(folder_name)
			if found then
				table.insert(filter, found)
			end
		end

		local decos = workspace:FindFirstChild("Decorations")
		if decos and type(decos.GetDescendants) == "function" then
			for _, v in decos:GetDescendants() do
				if v:IsA("Model") then
					table.insert(filter, v)
				end
			end
		end

		local p = RaycastParams.new()
		p.FilterDescendantsInstances = filter
		p.FilterType = Enum.RaycastFilterType.Include
		return p
	end)

	if ok and params then
		cached_params = params
		return params
	end
	return nil
end

local function Reset()
	cached_params = nil
end

return {
	GetParams = GetParams,
	Reset = Reset,
}
end

__ATLAS_MODS["@s/movement/pathfinding/mesh"] = function()
local Types = __ATLAS_REQUIRE("@s/types")

local SPACING = 3
local BOUNDARY_DIST_SQUARED = (SPACING * 2) ^ 2
local FLOOR_OFFSET = 1








local function connect_waypoints(connections, serial1, serial2)
	connections[serial1][serial2] = ""
	connections[serial2][serial1] = ""
end

local function get_axis_bounds(center, size)
	local span = if size > SPACING then size - SPACING else size
	local steps = math.floor(span / SPACING)
	local start = center - (steps * SPACING) * 0.5
	return start, steps + 1
end

local function hit(zones, point)
	local px, py, pz = point.X, point.Y, point.Z

	for _, zone in zones do
		local dx = zone.X - px
		local dy = zone.Y - py
		local dz = zone.Z - pz

		if dx * dx + dy * dy + dz * dz < zone.RadiusSquared then
			return true
		end
	end

	return false
end

local cached_field_pos = nil
local cached_field_size = nil
local cached_cols = 0
local cached_rows = 0
local cached_base_points = {}

local function get_base_points(field_pos, field_size)
	if cached_field_pos == field_pos and cached_field_size == field_size then
		return cached_cols, cached_rows, cached_base_points
	end

	local start_x, cols = get_axis_bounds(field_pos.X, field_size.X)
	local start_z, rows = get_axis_bounds(field_pos.Z, field_size.Z)
	local floor_y = math.floor(field_pos.Y - field_size.Y * 0.5 + FLOOR_OFFSET)
	local pts = {}

	for x = 1, cols do
		local pos_x = math.floor(start_x + SPACING * (x - 1))
		local col = {}
		for z = 1, rows do
			local pos_z = math.floor(start_z + SPACING * (z - 1))
			col[z] = Vector3.new(pos_x, floor_y, pos_z)
		end
		pts[x] = col
	end

	cached_field_pos = field_pos
	cached_field_size = field_size
	cached_cols = cols
	cached_rows = rows
	cached_base_points = pts
	return cols, rows, pts
end

return function(field_pos, field_size, avoid)
	local cols, rows, base_points = get_base_points(field_pos, field_size)

	local waypoints = {}
	local connections = {}

	local grid = {}
	local avoid_zones = {}

	if avoid then
		for target, radius in avoid do
			local pos = if typeof(target) == "Vector3" then target else target.Position

			table.insert(avoid_zones, {
				X = pos.X,
				Y = pos.Y,
				Z = pos.Z,
				RadiusSquared = radius * radius,
			})
		end
	end

	local has_avoid_zones = #avoid_zones > 0
	local next_serial = 1

	for x = 1, cols do
		local base_col = base_points[x]
		local col = {}

		for z = 1, rows do
			local pos = base_col[z]

			if not has_avoid_zones or not hit(avoid_zones, pos) then
				local serial = next_serial
				next_serial += 1

				waypoints[serial] = pos
				connections[serial] = {}
				col[z] = serial
			end
		end

		grid[x] = col
	end

	for x = 1, cols do
		local prev_col = grid[x - 1]
		local col = grid[x]
		local next_col = grid[x + 1]

		for z = 1, rows do
			-- stylua: ignore start
			local serial = col[z]
			if not serial then continue end
			-- stylua: ignore end

			local bottom = col[z + 1]
			if bottom then
				connect_waypoints(connections, serial, bottom)
			end

			if next_col then
				local right = next_col[z]
				if right then
					connect_waypoints(connections, serial, right)
				end

				local right_bottom = next_col[z + 1]
				if right_bottom then
					connect_waypoints(connections, serial, right_bottom)
				end
			end

			if prev_col then
				local left_bottom = prev_col[z + 1]
				if left_bottom then
					connect_waypoints(connections, serial, left_bottom)
				end
			end
		end
	end

	local boundary_nodes = {}
	local boundary_count = 0

	for x = 1, cols do
		local col = grid[x]
		local is_x_edge = x == 1 or x == cols

		for z = 1, rows do
			-- stylua: ignore start
			local serial = col[z]
			if not serial then continue end
			-- stylua: ignore end

			if not next(connections[serial]) then
				waypoints[serial] = nil
				connections[serial] = nil
			elseif is_x_edge or z == 1 or z == rows then
				boundary_count += 1
				boundary_nodes[boundary_count] = serial
			end
		end
	end

	for i = 1, boundary_count - 1 do
		local serial_a = boundary_nodes[i]
		local adj_a = connections[serial_a]
		local pos_a = waypoints[serial_a]
		local ax, ay, az = pos_a.X, pos_a.Y, pos_a.Z

		for j = i + 1, boundary_count do
			local serial_b = boundary_nodes[j]

			if not adj_a[serial_b] then
				local pos_b = waypoints[serial_b]
				local dx = pos_b.X - ax
				local dy = pos_b.Y - ay
				local dz = pos_b.Z - az

				if dx * dx + dy * dy + dz * dz < BOUNDARY_DIST_SQUARED then
					connect_waypoints(connections, serial_a, serial_b)
				end
			end
		end
	end

	return waypoints, connections
end
end

__ATLAS_MODS["@s/movement/pathfinding/mesh_cache"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local GenerateMesh = __ATLAS_REQUIRE("@s/movement/pathfinding/mesh")












local cached
local HYSTERESIS_SQ = 1.5 * 1.5

local function matches(mesh, field_pos, field_size, avoid)
	if mesh.FieldPosition ~= field_pos or mesh.FieldSize ~= field_size then
		return false
	end

	local count = 0

	if avoid then
		for target, radius in avoid do
			count += 1

			if mesh.Avoid[target] ~= radius then
				return false
			end
			if typeof(target) ~= "Vector3" then
				local old_pos = mesh.Positions[target]
				if not old_pos then
					return false
				end
				local cur_pos = target.Position
				local dx, dy, dz = cur_pos.X - old_pos.X, cur_pos.Y - old_pos.Y, cur_pos.Z - old_pos.Z
				if dx * dx + dy * dy + dz * dz > HYSTERESIS_SQ then
					return false
				end
			end
		end
	end

	return count == mesh.AvoidCount
end

return function(field_pos, field_size, avoid)
	local old = cached
	if old and matches(old, field_pos, field_size, avoid) then
		return old
	end

	local positions = {}
	local count = 0

	if avoid then
		for target in avoid do
			count += 1
			if typeof(target) ~= "Vector3" then
				positions[target] = target.Position
			end
		end
	end

	local waypoints, connections = GenerateMesh(field_pos, field_size, avoid)
	local point_ids = {}

	for id in waypoints do
		table.insert(point_ids, id)
	end

	local mesh = {
		FieldPosition = field_pos,
		FieldSize = field_size,
		Avoid = if avoid then table.clone(avoid) else {},
		Positions = positions,
		AvoidCount = count,
		Waypoints = waypoints,
		Connections = connections,
		PointIds = point_ids,
	}

	cached = mesh
	return mesh
end
end

__ATLAS_MODS["@s/movement/pathfinding/mesh_data/cannonlinks"] = function()
return {
	[2799] = {
		[1792] = "Treat Dispenser",
		[2743] = "20BeeGate",
		[3367] = "Mythic Meteor Shower",
		[577] = "Cactus Field",
		[685] = "Clover Field",
		[973] = "Mountain Top Field",
		[1737] = "Pineapple Patch",
		[1876] = "Rose Field",
		[570] = "Pumpkin Patch",
		[70] = "Bamboo Field",
		[777] = "Brown Bear",
		[2489] = "Star Hall",
		[361] = "Blue HQ",
		[2524] = "Strawberry Field",
		[411] = "Badge Guild",
		[326] = "Blue Flower Field",
		[1617] = "Honey Bee",
		[438] = "Pine Tree Forest",
		[3176] = "Polar Bear",
		[2426] = "Spider Field",
		[2584] = "Stump Field",
	},
	[2800] = {
		[1792] = "Treat Dispenser",
		[2743] = "20BeeGate",
		[3367] = "Mythic Meteor Shower",
		[577] = "Cactus Field",
		[685] = "Clover Field",
		[973] = "Mountain Top Field",
		[1737] = "Pineapple Patch",
		[1876] = "Rose Field",
		[570] = "Pumpkin Patch",
		[70] = "Bamboo Field",
		[777] = "Brown Bear",
		[2489] = "Star Hall",
		[361] = "Blue HQ",
		[2524] = "Strawberry Field",
		[411] = "Badge Guild",
		[326] = "Blue Flower Field",
		[1617] = "Honey Bee",
		[438] = "Pine Tree Forest",
		[3176] = "Polar Bear",
		[2426] = "Spider Field",
		[2584] = "Stump Field",
	},
	[2726] = { [1916] = "RedPortal" },
	[2801] = {
		[1792] = "Treat Dispenser",
		[2743] = "20BeeGate",
		[3367] = "Mythic Meteor Shower",
		[577] = "Cactus Field",
		[685] = "Clover Field",
		[973] = "Mountain Top Field",
		[1737] = "Pineapple Patch",
		[1876] = "Rose Field",
		[570] = "Pumpkin Patch",
		[70] = "Bamboo Field",
		[777] = "Brown Bear",
		[2489] = "Star Hall",
		[361] = "Blue HQ",
		[2524] = "Strawberry Field",
		[411] = "Badge Guild",
		[326] = "Blue Flower Field",
		[1617] = "Honey Bee",
		[438] = "Pine Tree Forest",
		[3176] = "Polar Bear",
		[2426] = "Spider Field",
		[2584] = "Stump Field",
	},
	[2798] = {
		[1792] = "Treat Dispenser",
		[2743] = "20BeeGate",
		[3367] = "Mythic Meteor Shower",
		[577] = "Cactus Field",
		[685] = "Clover Field",
		[973] = "Mountain Top Field",
		[1737] = "Pineapple Patch",
		[1876] = "Rose Field",
		[570] = "Pumpkin Patch",
		[70] = "Bamboo Field",
		[777] = "Brown Bear",
		[2489] = "Star Hall",
		[361] = "Blue HQ",
		[2524] = "Strawberry Field",
		[411] = "Badge Guild",
		[326] = "Blue Flower Field",
		[1617] = "Honey Bee",
		[438] = "Pine Tree Forest",
		[3176] = "Polar Bear",
		[2426] = "Spider Field",
		[2584] = "Stump Field",
	},
	[3075] = { [2252] = "YellowCannon" },
	[2861] = { [1782] = "Slingshot" },
	[3288] = { [714] = "BlueCannon" },
	[2725] = { [382] = "BluePortal" },
}
end

__ATLAS_MODS["@s/movement/pathfinding/mesh_data/connections"] = function()
-- Packed navmesh connections (lossless VLQ-64 symmetric+directed encoding; generated by scripts/pack_navmesh.py)
local NODE_RUNS = { 1, 28, 31, 35, 38, 110, 112, 119, 121, 128, 130, 137, 139, 144, 146, 149, 151, 169, 171, 174, 176, 186, 188, 190, 192, 507, 509, 512, 514, 566, 568, 635, 637, 638, 640, 738, 740, 748, 750, 758, 760, 783, 786, 800, 802, 925, 929, 1001, 1003, 1012, 1015, 1023, 1027, 1041, 1048, 1102, 1110, 1113, 1121, 1124, 1132, 1135, 1143, 1211, 1213, 1228, 1231, 1292, 1294, 1435, 1437, 1439, 1442, 1445, 1448, 1453, 1456, 1515, 1517, 1523, 1526, 1534, 1536, 1571, 1573, 1574, 1576, 1577, 1580, 1580, 1583, 1583, 1585, 1641, 1644, 1646, 1649, 1652, 1655, 1665, 1667, 1669, 1671, 1671, 1675, 1676, 1680, 1790, 1792, 1795, 1797, 1833, 1838, 1900, 1906, 1940, 1943, 1959, 1961, 1963, 1965, 1967, 1969, 1971, 1973, 1975, 1977, 1982, 1984, 1999, 2005, 2006, 2010, 2013, 2017, 2024, 2026, 2031, 2033, 2057, 2059, 2082, 2084, 2085, 2087, 2088, 2090, 2091, 2093, 2094, 2096, 2097, 2099, 2100, 2103, 2103, 2105, 2107, 2120, 2131, 2144, 2159, 2168, 2208, 2210, 2215, 2217, 2222, 2224, 2229, 2231, 2236, 2238, 2243, 2245, 2250, 2252, 2257, 2259, 2264, 2267, 2271, 2273, 2278, 2280, 2280, 2282, 2285, 2287, 2287, 2289, 2292, 2294, 2299, 2302, 2306, 2309, 2313, 2315, 2326, 2329, 2333, 2336, 2340, 2343, 2344, 2346, 2364, 2366, 2386, 2388, 2468, 2470, 2471, 2473, 2491, 2493, 2633, 2635, 3317, 3320, 3326, 3328, 3368, 3370, 3390, 3392, 3566, 3568, 3574, 3576, 3581, 3583, 3679 }
local LABELS = { "CoconutJump", "Diamond1", "Diamond2", "Diamond3", "DiamondGlider", "DropWait", "Jump", "Jump1", "KingBeetle", "MultiJump", "Night", "Reset", "TunnelBearDrop" }
local UNDIR_DATA = [=[?B?D?ns@?B?C???B?C???B?C???B?C???B?C???@D??C?D?gs@U?B?C???B?C???B?C???B?C???B?C???@D??C?D?`s@U?B?C???B?C???B?C???B?C???B?C???@D??B?qs@?C?A?Ejs@?A?D??B?C???B?C???B?C???@D?AB?D?bs@?B?C???B?C???B?C???@D?AD?bs@??W??B?cs@W??B?bs@U@?B?ws@?@?@ws@??A?C??D?C?m@G??F?B??l@G???E?B??u@???E?B??u@???CC?v@???A?Dly@?A?C??B?B???B?B???B?B???CC?p@???A?C??B?B???B?B???B?B???B?B???@C??A?C??B?B???B?B???B?B???B?B???@C??A?C??B?B???B?B???B?B???B?B???@C??A?C??B?B???B?B???B?B???B?B???AC?m@?A?C??B?B???B?B???B?B???B?B???BC?g@B?@?C?A?C??B?B???B?B???B?B???CC?a@BB?@?C?A?C??B?B???B?B???B?B???BC?_@B??????????@?ru@?????c@?D?F?ig@???E?E??ig@???E?E??ig@???E?E??ig@???E?E??ig@???E?E??ig@???E?E??ig@???CF?jg@?gN@A?F??B?E???B?E???B?E???B?E???B?E???B?E???@F?@A?F??B?E???B?E???B?E???B?E???B?E???B?E???@F?@A?F??B?E???B?E???B?E???B?E???A?E??@?EA??????????????AA?rv@B?@rv@B?E?B?{h@??iK?DB?|h@??|J@C?B?sh@G?CB?sh@GdU?F?B?xc@|B??iK?C?A??vu@?C?A??uu@?B?A???AB?wh@?C?wc@??hP?B?wc@???B?wc@???C?wc@?GpM?@xc@yM?A?A??B?@???B?@?ms@?@Ams@?A?A??B?@???BA??hs@@????????AA?A??B?@???@A??A?A??B?@???B?@???@A??@?B?A?A??B?@???@A?@A?A??B?@???@A?@A?A??B?@???@A????????@?pr@@B?E?vl@?B?D???B?D???B?D???B?D???B?D???B?D???@E??B?E?nl@?B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??B?E?}j@?C?D??|j@?B?D???B?D???B?D???B?D???B?D???@E??B?E?uj@?C?D??tj@?B?D???B?D???B?D???B?D???B?D???@E??????????????????????@A?B??B?A???B?A???B?A???BB?w^@@?A?B??B?A???B?A???B?A???CB?r^@@iM?A?B??B?A???B?A???B?A???BB?o^@iM?A?B??B?A???B?A???B?A???AB?um@?A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B?????@?ul@?A?sl@??A?rl@???rl@?B?A?nl@?D?@??ml@??D?@??ll@??AA?nl@?A?A??B?@???B?@???BA?jl@??A?A??C?@??il@?B?@???BA?gl@??A?A??B?@???B?@???AA?dl@?B?A?dl@?B?@???A?@?@A?cl@???????@A?@??B?????C@?al@@@?A?@??B?????@@??A?@??B?????@@???????@D?I?m_??A?C?H??m_??B?H???B?H???B?H???B?H???B?H???C?H??mb??D?H??lb???E?H??kb????F?H??ka?\@??DI?ka??^?dp??D?I?b_?AA?B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???DI?_a?eq??D?D?I?y^?AA?B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???AI?at@?D?I?p^?AA?B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???AI?ts@?D?I?g^?AA?B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???BI?hs@@?D?I?^^?AA?B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???BI?aq@{??D?I?u]AA?B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???AI?up@?D?I?l]AA?B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???AI?ip@?C?Jc]AA?A?I??B?H???B?H???A?H??A?H@?A?I??B?H???A?I??B?H???B?H???@I?@B?H???B?H???B?H???@I?@B?H???@I??B?H???B?H???B?H???AI?vs@?D?I?q\@??B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???BI?js@V?B?I?h\?B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???BI?^s@V?A?I??B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???A?H???I?A?I??B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???AI??@A?I??B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???@I??A?I??B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???@I??A?I??B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???@I??A?I??B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???@I??A?I??B?H???B?H???B?H???B?H???B?H???B?H???A?H??A?H@?A?I??A?H???I?????????????????????A??AA?G??B?F???B?F???C?F??|b@?C?F??{b@?B?F???B?F???B?F???B?F???@G??A?G??B?F???B?F???C?F??rb@?C?F??qb@?B?F???B?F???B?F???B?F???@G??A?G??B?F???B?F???B?F???B?F???B?F???B?F???B?F???B?F???@G??A?G??B?F???B?F???B?F???B?F???B?F???B?F???B?F???B?F???@G??A?G??B?F???B?F???B?F???B?F???B?F???B?F???B?F???B?F???@G??A?G??B?F???B?F???B?F???B?F???B?F???B?F???B?F???B?F???@G??A?G??B?F???B?F???B?F???B?F???B?F???B?F???B?F???B?F???@G??A?G??B?F???B?F???B?F???B?F???B?F???B?F???B?F???B?F???@G??A?G??B?F???B?F???B?F???B?F???B?F???B?F???B?F???A?F???G?A?G??B?F???B?F???B?F???B?F???B?F???B?F???B?F???@G?@A?G??A?F??A?G??B?F???B?F???B?F???B?F???B?F???@G?@???A?Ft_@?B?E?s_@?A?Et_@?@?z_@?????????AB???q_@?C??q_@???A????A??q_@?A????@???A????@???A????@???A????@???A????@?????@A????B??m_@B?A????A??o_@?A????@?????BA????@???A????@???A????@?????@A?@??B?????@@??@?@?A??@??A?@A?@?A??????@A?D??B?C???B?C???B?C???B?C???B?C???@D??A?D??B?C???B?C???B?C???B?C???B?C???@D??A?D??B?C???B?C???B?C???B?C???B?C???@D??A?D??B?C???B?C???B?C???B?C???B?C???@D??A?D??B?C???B?C???B?C???B?C???B?C???@D??A?D??B?C???B?C???B?C???B?C???B?C???@D??A?D??B?C???B?C???B?C???B?C???B?C???@D??A?D??B?C???B?C???B?C???B?C???B?C???@D???????????@?ms@?A?ls@??A?ks@??@ks@??E?A?fIIIqn??D?@??mz???D?@??lz???EA?ph?EEkO??D?A?mIII?B?@???B?@???BA?sh?E?D?A?tIII?B?@???B?@???@A??D?A?{III?B?@???B?@???@A??D?A?bJII?B?@???B?@???@A??D?A?iJII?B?@???B?@???CA?_i?EE?D?A?pJII?B?@???B?@???CA?bi?EE?D?A?wJIzX?B?@???B?@???BA?ei?E?D?A?^KzXB?B?@???B?@???@A??D?A?ve?BB?B?@???B?@???@A??D?A?ve?BB?B?@???B?@???@A??D?A?ve?BB?B?@???B?@???@A??D?A?ve?BB?B?@???B?@???@A??B?ze?BoR?@?nz????@BI?vl@?BD?G??uj@@?C?G??tj@?B?G???B?G???B?G???B?G???@H??C?H?kl@??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??D?H?ek@Y??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???BH?_b@??@?I?A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???BH?ta@?@@?I?A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???BH?ia@?A???????????????????????CB?B???B?B???@C??A?C??B?B???B?B???B?B???B?B???@C??@?ug@????????????FA?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H????????????????????@?I?A?H??B?G???B?G???AH?nf@FA?H??B?G???B?G???BH?af@@FA?H??B?G???B?G???BH?ve@@FA?H??B?G???B?G???BH?ke@@FB?G???B?G???B?G???AH?`e@?A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???AH?ud@?A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H???????????????????????????????@A?H??B?G???B?G???B?G???B?G???B?G???D?G??vl???E?G??ul????D?G??ul???AH??@A?H??B?G???B?G???B?G???A?G??@?G?@?I?A?H??B?G???B?G???@H??A?H??B?G???B?G???B?G???AH??AB?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???A?G??@?I?A?H??B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???AH??@B?G???B?G???B?G???B?G???B?G???B?G???@H??A?H??B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H???????????????????????B?yX?^R?B?xX???B?xX???@yX??D?H?^e@???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??E?H?td@????B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??D?H?kd@???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??E?H?ad@????B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??E?H?wc@????B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??E?H?nc@????B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??E?H?dc@????B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???B?G???@H??A?fc@????????????????????????????@A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??@?E?A?D@?A?E??B?D???A?D??@?D?@?F??F?@F?@B?D?oa@?A?Doa@?@Gla@A@E??A?E??B?D???AE?ga@AB?E?ca@?B?D???@E??A?E??B?D???BE??^a@AC?D??{`@?B?D???@E??A?E??B?D???C?D??v`@?C?D??u`@?C?D??t`@?C?D??s`@?B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??????????????????????@A?@??B?????@@??A?@??B?????@@??A?@??B?????@@??A?@??B?????@@??A?@??B?????@@??A?@??B?????@@??A?@??B?????@@??A?@??B?????@@??A?@??B?????@@??A?@??B?????@@?????@?rq???rq?@B?F???B?F???B?F???D?F??|q???D?F??{q???B?F???AG??AA?G??B?F???B?F???B?F???B?F???B?F???B?F???B?F???AG??@A?G??B?F???B?F???B?F???B?F???B?F???B?F???B?F???B?F???@G??A?G??B?F???B?F???B?F???B?F???B?F???B?F???B?F???B?F???@G??@?dq??@?cq??????????????????????@A?@??B?????@@??A?Abo??A?@??@@?@B?@?^o??@@?@B?A{n????AA@Ayn?AB@?tn?@@D????pn???@@??@?qn????@A????@???A????@???A????@???A????@???A????@???B???I?@???D???F?G?A??G?B?GF???P?C?F?cn???D?E??bn???F?E??|m?@A??F?E??{m?@?A?B?E???B?E???B?E???B?E???@F?????????????????????????@A?A??B?@???B?@???AA?H?A?A??B?@???B?@???BA??H?@?xm??@?wm??A?vm???ADHgm??@?B?@?A?@?C?A?B??@B???CAA?B??@B??AC?gm?A@?C??C?C?B?bm???AB??A@B??C?B?}l???B?A???B?A???B?A???@B??@?^m??????????A@?A?????D@?CB?C?@C?B@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??@?{l??A?zl???A?yl???@?yl???yl??A?D??B?C???B?C???B?C???B?C???B?C???@D??A?D??B?C???B?C???B?C???B?C???B?C???AD?`f??A?D??B?C???B?C???B?C???B?C???B?C???BD?ye???A?D??B?C???B?C???B?C???B?C???B?C???CD?re????A?D??B?C???B?C???B?C???B?C???B?C???CD?le????A?D??B?C???B?C???B?C???B?C???B?C???CD?fe????A?D??B?C???B?C???B?C???B?C???B?C???CD?`e????A?D??B?C???B?C???B?C???B?C???B?C???CD?zd????A?D??B?C???B?C???B?C???B?C???B?C???CD?td?????????????@?dg??A?bg???@?ag??@ud???A?B??B?A???B?A???B?A???AB?dd??A?B??B?A???B?A???B?A???BB?^d???A?B??B?A???B?A???B?A???BB?yc???B?B?vc??B?A???B?A???B?A???BB?tc??????A?B??B?A???B?A???BB?oc??@A?B??B?A???B?A???AB?jc?@B?A???B?A???B?A???AB?z`??C?B?ec???B?A???B?A???B?A???BB?t`???D?B?`c????B?A???B?A???B?A???CB?j`?C??D?B?|b????B?A???B?A???B?A???BB?e`?C?D?B?xb????B?A???B?A???B?A???BB?fc?D?D?B?tb????B?A???B?A???B?A???BB?ac?D?D?ub???BA?A?}b???A?}b???A?}b???Bfb?V?@?B?D?{h??D?C??yh???BD??xh?CB?D?th??D?C??rh???C?C??qh??B?C???B?C???B?C???@D??B?D?jh??B?C???B?C???B?C???B?C???B?C???@D??C?D?`h?A?B?C???B?C???B?C???B?C???B?C???@D??C?D?yg?A?B?C???B?C???B?C???B?C???B?C???@D??B?D?rg??B?C???B?C???B?C???B?C???B?C???@D??A?D??B?C???B?C???B?C???B?C???B?C???@D??A?D??B?C???B?C???B?C???B?C???B?C???@D??A?D??B?C???B?C???B?C???B?C???B?C???BD?}g?G????????????????@?{g??A{g???DA?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???AB?^??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???B?A???@B?????A?fg???A?eg???A?dg??@@?A????@?B??B?@B?A@A??A?A??B?@???B?@???@A??A?A??B?@???B?@???@A??A?A??B?@???B?@???@A??B?Bog?M?A?A??B?@???@A?@C?A?jg?M?B?@???@A?@D?A?fg??K?B?@???@A?@B?A?cg??B?@???@A?@B?A?_g??B?@???@A?@?????@@??????@@?@A????@???A????@???A????@???A????@???A????A??}k??A????B??kXnQ?@?eW?@eWd??A?D??@D?DA?D??@D?BA?D??@D??A?D??@D?BB?C?re??@Dre??A?D??B?C???B?C???B?C???B?C???AD?ke?@A?D??B?C???B?C???B?C???B?C???BD??ce?@A?D??B?C???B?C???B?C???B?C???C?C??|d??AD?|d???????????????????@A?A??C?@??r??D?@??q???CA?q????A?A??B?@???A?@???A?A?A??B?@???AA??@B?A?zi??B?@???B?@???@A??A?A??B?@???B?@???@A??A?A??B?@???B?@???@A??????????@A?@??B?????@@??A?@??B???ei??A@d?_h??A?@??A@?bi?@A?@??A@?_i?@A?@??A@?|h?@A?@??@@?@A?@??A@?zh?@A?@??A@?wh?@A?Awh??BAsh??AAC@??oh?B@@?th??A?oh?B??oh?K@?^h???????????????????????????????LA?A??B?@???B?@???@A??C?A?cg???B?@???B?@???@A??A?A??B?@???B?@???@A?????A?^g???A?}f???@}f??GD????vj???B@?vj???A?@??B?????@@??B?@?ak??B?????@@??@?ak????@C?A?yQ??B?@???B?@???@A??C?A?tQ??B?@???B?@???@A??C?A?pQ??B?@???B?@???@A??C?A?dC@?B?@???B?@???@A??D?A?`C@@?B?@???B?@???@A??A?bC@??????@C?D?qB`L?E?C??pB?_L?F?C??lBA???E?C??nB???G?C??lB@?mM??CD?oBdMH@A?D??B?C???B?C???B?C???B?C???AD?nQAB?C???B?C???B?C???B?C???@D?@B?D?bP?B?C???B?C???B?C???B?C???@D?@C?D?{O@?B?C???B?C???B?C???B?C???@D?@C?D?qOA?B?C???B?C???B?C???B?C???@D?@B?D?jO?B?C???B?C???B?C???B?C???@D?@A?D??B?C???B?C???B?C???B?C???@D?@@?E?A?D??B?C???B?C???B?C???@D?AA?D??B?C???B?C???B?C???@D?@A?DvO?B?C@tO?A?D??B?C???B?C???@D?@AEoO?@B?D?kO?B?C???B?C???@D?@BE?gO?@C?C??dO?B?C???B?C???@D?@A?EaO?B?D?`O?B?C???B?C???B?C???@D?AA?D??B?C???B?C???B?C???@D?AB?C???B?C???B?C???B?C???AD??@A?D??B?C???B?C???B?C???A?C??@?C@A?D??B?C???B?C???B?C???@D?AA?D??B?C???B?C???B?C???@D?A??????@?fL???BA?@??A@??@A?@??B?????@@??B?@?bL?B?????@@??B?@?_L?B?????B@?lME?D?@?|K@??B?????B@?iME?A?^L?????BrKt?CA?A????@???A?@fM?@@fM@?fM?A?D??B?C???B?C???B?C???E?A@??A{L?B?C???@D??A?D??B?C???B?C???B?C???B?C???A?C???D?@?kM?@?{L?@?jM??????AA?F??B?E???B?E???B?E???C?E??`P?C?E??_P?B?E???B?E???BF?oM??A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???BF?fM??A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???AF?}L?A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???AF?tL?A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???AF?kL?A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???@F??A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???BF?xI@?A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???CF?nI?@?????????????????????????@nI?@B?B???AC??@A?C??@C??A?C??B?B???B?B???B?B???B?B???@C??A?C??B?B???B?B???B?B???A?B???C?A?{a?B?D?za?@??T?C?ya?@???@?za???za?@A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???@F??A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???@F??A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???@F??A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???@F??A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???@F??A?F??B?E???B?E???B?E???B?E???B?E???B?E???B?E???@F?????????????????????????@B?E?cN?C?D??bN?C?D??aN?B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??????????????????????@A?L??B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???AL??@A?L??B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???BL?lB??A?L??B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???CL?}A???A?L??B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???BL?oA??A?L??B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???@L??A?L??B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???B?K???@L???????????????????????????????????????????@Am@b?A?@|H?BC?A@@??@E?????@???@?B????@?@?@???@?CA??@A????@???@?T?@S??@?B?A?@???@?A?A??B?????@??????????I?@?@????A????@???@?D?@?C?A?B??@?@?A?W??APE?@??@@?K?@?L?@?K???????????????@@?A?@?@??@AA?C@?A?B@????@?@????@????????DB?s?CzU?C?Bi?C_V?E???i??JxU?@???@?i??B?g????B?f?@dV@Bd?@F??@????????@A?@??B???B?@@B?A????@???????????@A?@??B?????@@??A?@??B?????@@??A?@??B?????@@??A?@??B?????@@??A?@??B?????@@??A?@??B???@?@@??????@???@B?????@?nQ?B???kQ?@????G??dV@@?????@?F??E???IB?CA??ACA??A?B??B?A???B?A???A?A???B?????????E@????????@?????@@??@?????????@?@?@@@@?@F??A??????@???A?@C?????D?A?B??A?B??B?A???B?A???BB??????????@?A?@?@?@???????????@???@???@??@A?E??B?C???B?A???B?????@???A?D??B?B???B?@???A???????A?C??B?A???B?????@???B??C??B?B???B?@???A????A??D?A?C??C?@????B?????@???????????@?????@@???A????@?????@A????@?????AA?C??B?A???B?????@???????@???@?????C?B?@?????A??@A?W?A??A??@??????????????????@?A?A?@??B?????@@??A?@W?@?Y?@O@?????????????????F?@?C?@?B@@?A??????CA????@???@??????B?????????????@A????@???A????@???A????@???A????@???A????@???A????@???D?E?A???@E??@???@?A?A?????????@A????C??????A?@?@??????A?@??B?????@@??@?@?B?????@@???????@B?????A?????@???B??@??@??@@?C?@?B?A?A??B?@???A?@??@A?????????????@@?A?@?@?A????@?????@?????????????????AA?BB?ABB??A?A??@?A???@B??B??@?B?BA?@?@?@?AA?C???@B???A?@???B??@??@@??A??????A???????????B???@?????@A{?q@A???B@?A?@?@?@?????@A????A????B?????@??@??@A????@?????@??@??@??????@?@?@?????????@@H?B??GE?C??CAE?BDF???B?@???@?????????@????HB@????????@@?????@??@??????@?????AB???A?@@A?@q@A????@?A?@@???????@@D@???@@U?@@Tv??@@A??D??A?B?@v@???x@@@u@???????@@?@??@A?C?????????@?A?????v?@??@@?Q?A????A??E?A????B??C??A????C??A???A????B??@??A?B??AA?C??????@@?B@@?????A???@BM?C?ICO??@NP??^??A?L??@?L?C?L??O?C?K??O?@???A?LA?@LA?A?K?@@?T?@T??????????@A????@????????A??A@????KA?????@??A?????@@??A?C@?????AA?E??B?D???B?D???B?D???B?D???AE??AA?E??B?D???B?D???B?D???B?D???B?D???AE??@A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?E??B?D???B?D???B?D???B?D???B?D???B?D???@E??A?EV?C?D@T??B?E?T?B?D???B?D???B?D???B?D???@E??BF?M?@C?D??L?B?D???B?D???B?D???B?D???@E??B?E?E?C?D??D?B?D???B?D???B?D???B?D???A?D???E??????????????????A?@???AA??O?@P???O?@?A?B?????@???@?????A??@??@??@??A??@??@??@CB?????@??AA????@?@?@?????@B@@U???@?@W?@??@??@??@??@??@??@??@??@??@????????A??@??@@?????F??AA?B??B?A???B?A???B?A???AB???A?C??B?B???B?B???B?B???B?B???AC?q??A?C??B?B???B?B???B?B???B?B???AC?k??A?C??B?B???B?B???B?B???B?B???AC?e??A?C??B?B???B?B???B?B???B?B???AC?_??A?C??B?B???B?B???B?B???A?B??ACCU?A?B??B?A???B?A???B?A???@B??A?B??B?A???B?A???A?A??ABBB?A?A??B?@???B?@???@A??A?A??B?@???B?@???@A??A?A??B?@???A?@??@AA?A?@??B?????@@??A?@??A????@@@?A????@?????AA?I??B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???B?H???A?H???I?@?H?A?G??B?F???A?F??A?F@?A?G??B?F???B?F???B?F???B?F?Z??c??@?F?A?E??@E?@A?E??B?D???B?D???B?D???AE?R?@?E??E@A?D??B?C???B?C???B?C???AD?K??E@B?B???B?B???B?B???A?B?@@?B?A?A??B?@???B?@???@A??@?A?A?@??@?@@@?????A@?????@??A????????????????????????????????A??@B?@???B?????@?@??????@?????@?@@??BD??@??R?@@??AA?R???@D?????N?C????N?A????@?????@A????@?????@A????@?????@A????@?????@@?????A???@?C?A??A?@?A?@?@?@??@@@@?A@@A??C??C??@??A??@???]=]
local DIR_DATA = [=[qBA`GCCC@{c?ICAfd?IICAqd?IIBEgH?B?B?CFEmHB?B?B?@@eBI?BgBG?mB?CqBrBCCC?@n?DAAoGCC?At?DDAAtGCCBAyGCCBA^HCC?Ff@DJg@??@??Ex@g@??@???BbC??@?DcC?AzBCCsJCxl@GG?HJAam@GGJBam@GF?KArGCC@@kh@^M?@kh@??@lh@??@mh@??@nh@??@oh@???ph@@AwGCCHA|GCCHAaHCCHAfHCCHAkHCCHApHCC\?}w@HB^ICDrl@H@iIrl@XBwU@@p_@??mw@?@{U@@@}U@@@_V@BAgV@@@AiV@@@@kV@@?mV@CpV???@?@qV@@DqV????@ACsV????AAuV????wVU@vv@AE@vv@AEAvv@AfVEAvv@AfVE?aoAE?aoAg@?ahAo@?^iA?@}hA??@|hA@??ciA?@`iAAsC?iiA{C?}lA?@|lA??A{lA???CylA?????BxlA????BwlA????BvlA????AtlA???@slA?@Dfa@?C}h????Dfa@?bi?????Cga@`i?C?X?BblAc????AfmA???AemA???AdmA???@dmA??@bmA@?@cmAG?A`mA?HF?ig?F@ig?IFAig?IIFAtg?IIFA_h?IIFAjh?IIFAuh?IIFA`i?II?AnjA}B??@u_@wh??Cu_@@?ph?B?Du_@@??oh?B?Fu_@@??g??eg?B?Dx_@h??BC|f??Dy_@k???@@?Gki?IaTl????@?kA?|n?@?_o?B?l`A@?k`A@?j`A??i`A@@tJ??AuJ?yb?H@il???@jl???@nJ{_??@nJ??@oJ??@pJ??@qJ??@rJ??@sJ?G@u`A?@?q`A@?yp?B@to?@??}p?B@vo?@??aq?B@xo?@C@zo?@C@|o?@?@hp???@ip???@jp???@kp???A^p?@J`G@|{?@BA|{?@@BA^|?@@BA`|?@@BAb|?@@BAd|?@@@@wcAA?@eg@??Bh|?@yH?O@ig@?@@qw?EEAqw?EED@^{?B?Axw?EED@b{?C?A_x?EEEAfx?EEEAmx?EED@o{?B?@tx?ED@s{?BD?qoAE?ijAF?hjAB?xv@k@@jjA?B@y_@oh?B@`^@p?R@dW??@eW??@fW?{C@ub@??@vb@??@wb@??@wZ_f??@wZ??@xZ??@yZ?_AAwf@???Bwf@???@Ayf@???Azf@?oJ?ByZgk??DC@ls@D?Abh@?DC@ks@E?BfRHws?Dc@?p^A??f^A?@f^A??A}{@g@??@}{@g@??`|@?@`|@Q?@`|@Q??p^AF@p^A?F@q^A?F@q^A?F?r^AF?s^AF@s^A?pA@d^A?AAmf@EE?@of@vJ?Aof@vL?A?gs@??gs@CAjs@@??Ams@?B?@ms@???os@@?os@??xs@E@ot@?KAd?bs@@HAB???AB???C@???rt@??{t@?Aos@Ec???vs@?BF???IAnf@?J??of@@@|v@HFCig@A?@?L@mb@hC@?dg??@yF}^@@@wf?@?AxF?}^@@@wf???AxF?|^@@@vf???@wF@@@uf???@vF?C?tf?Q?|v@BA}g@EEB?tU?@sU??ArU???AqU???ApU??CAuw@??B?ww@H@{I?C?hx@??hx@?CdJAA|k@B@AaI?B?AaI???AbI???ChI?xIG??AaI???Age?II?A|d?II@A}@?i@?@x@m@?EeCkCCCCCnm@@BwHCCC?A|HCCKAcy@???@cy@??Ezx@@??C?D?Bzx@@??@B`IDtm@DZ@eI?A@kz@?C@pz@??@pz@?BAth@???@`{@??@_{@??Bsm@??hK?@sm@?A@th@??BrBC|h@???b{@??b{@D@eGC@B`GCCCGFc@C?C?C?D?F}?C?C?C?DZ?n|@?@zv?lc?HAa|@???@}{@A?@}{@A?Ab|@???@c|@?A@d|@??@e|@?D?`}@??_}@A@r|@@?Aq|@?@NAs}@???Ap|@`????p|@?@u}@?@Ao}@B???e^A?Cf}@K?BHA?h^AA?i^AD@h^A?C?o^A?@m^A??@l^A??@k^A?A?y^A@?z^AC?a_A??b_A@Aw^A?A?A}^A???A^_A???A__A???Av^A??@@v^A?ABq^A?Ba?A@j_AD?@j_AME@q^A??@q^A?A?^`A??_`A??``AH@e`A?@?fo???g`A?Amo?wn?@F?t`A?@r`A???r`A@@w`A??@o`A@??z`A?@gp??KBl?DDq@?BgAGGG@Boi@GGGB?daA??oaA@BaQ?I?F@ax?E?Elw??LFC?sg???^bAIDkbAO???BA@ibA?@?lbA?CibA?A@R?@lbA???vbA??pbA?AhbAAA?AobAD??@sbAB?@xbAA?@ybA@?@ybA?C@kbAU?A|bACA?@dcA???fcA@?bcA?@ew?ci??@gw?`i?BBbp@K?wP?Bbp@?L?@Dbp@??K??@Dcp@??K??@Ddp@??K??@Cfp@?L??EAucA?B?Ckg@AgGzB??Bvp@?{B`LAA^y?lUoQ?A}o@MM?B{p@MMdP??^m@DAbbA@AB@mdA??Bgl@???C?}cAAApx?EE?Aix?EE@@fdAL?@ddA@?@cbAAB?gw???e}???d}???c}??@^m@G@?fl@E?pbAD?g`A?Afo?_o???Bfo?Exn???Cfo?E@?vn??Boo??tn?@?CvJK??_s@GCwJJ??IGBdKJKJFDqKJJxs@@?FDqKJJxs@?@FA}KJys@F?dbAFAhx?rg?FFAhx?rg?KC@tw?E?Btw?D?ah??B{w?Krg?@GB_aA??@??vhA??xhA?Bg[??lk@@?whA?BehA??@??khA@EfKJJJJe^?AG?{Z?@h[??Cu]di@@A??@i]?B?_iA@Aou?CC?@lv?gc??Bdt?@?me?A@diA@@@diA@R?^jA@?{iA??_jAA?`jA?AcjA??BFg`??JIIIG?A?hjADDlW???jh?A?AnW???@oW??AoW???@pW??Cya@@?@?DAya@AADBva@A@?DAya@@uj?D@va@AD@va@zj?C@ka@ek?C?la@??rnAA@ha@BB@ha@BBAda@BBAA`a@BBAA`a@BB@@`a@BLAllAA@I?mlAG?glAL?{kA?BzkAB?AC?{kAA?qkA?CjkA?CCCADyjAC?CDD?GalA?A?A?@?@B@ljA??@ljA?MEdWE^e?BBB`V?EdWEE|d?B`VA?@va@{j??Bva@@?@?Bxa@AAbk??Bg^@BBB?Ak^@?A??joA?@f^@j?@Aa^@?A?Da^@?j??yh?`C?Fa|?z?o??AAvm?A??a|??Bxz?BB?@@moA?BCzRHHHH?DfRHHHH`s?E?}oA??|oAA?`pA??apAA?epA??dpAA?hpA??ipA??mpAH?upA@?wpA@?ypA]=]
local LABEL_DATA = [=[dI?es@G^??mx@FA?mx@FA?mx@FxJA^b@Fbk?E?E?@^b@F?F?@_b@F?F??`b@FB@boAE?EE?coAEgA?whAEK?xhAE??xhAEj@?yhAE}@?fjAEI?fjAEI?fjAEI?fjAEhD?`k?FI?hk?FI@hk?FFFI@pk?FFFI@xk?FFFyC?k`AEE?m`AEj??bq?EB?gq?EB?lq?EdD@ccAFv?EzC?^eAF??}dAF??|dAFoB@doAF?F@@eoAF?F??eoAF@@eoAF?FA?foAFoB@hs@H?HC?gs@EE?gs@E`??kw@EE?kw@EE?kw@EqB@_dAF^?FG?_eAEL?_{@EoC?|GE??hs@En??xt@FB?yt@EJ?is@E??is@Er?@ju@E{?EH?ju@EN?xw@F??|w@FB?iw@JO?mx@F\?ky@E`??mz@EQ@yz@E?E?@xz@E?E@@`{@E?E??vx@JH?n{@K??o{@DM@}m@H?H`??i}@E??h}@EP?^^AF?@}}@E?E??}}@E?@}}@EAE?@cy@E{BEA@by@E?EAB|x@EDE?EHEEAqy@E?E?E@Apy@E?E?E?B{m@H?H?H?H?@|m@H?H??g^AH??j^AED?u^AH?Azm@EFEFE?Ajn@EFEFE?Arn@EFEFE?@jo@EFE??ro@ED?}^AHE?b_AE??c_AEL?q_AEG@n_AEBEC?}_AE??^`AE??_`AEC?i`AE?@i`AEBE??l`AE??m`AE??`p?E??_p?E??}o?E??{o?ED@v`AE?E??v`AE??u`AEA?y`AE??y`AE@?{`AEH?paAFG?naAD@?qaAFCBbQE?E?E?E?ErBEbd@EFE?EiBEIE?E?Avh@EFE?EF?hbAEI@kbAFVF?@kbAFUF?@hbAHRE?@mbAF@H??nbAH@@nbAFCF??qbAFC?sbAF?@pbAFAF??tbAF??ubAF??vbAF??wbAF?@ubAF?F?@hbAHSF??hbAF??hbAF??hbAF@?}bAF?@|bAFCF@@}bAF?F??^cAF??_cAFM?wcAF?@wcAF@FB?wcAFC?^dAEC?vdAE@@udAE?E@?idAEC?idAE??idAED?udAES?heAJ??ieAJu@?gaADF?khAE@?lhAE@?nhAC@?phA@??ohAB??rhA@??qhAB??thA@??shAA@?fhAE??hhAE??ghAEB?x]E??w]E@?^iAEC?eiAE@?giAEA@oc?Eyc@I??iiAI??liAI??kiAI??niAI??miAI??piAI??oiAI??riAI??qiAI??tiAI??siAI??viAI??uiAI??xiAI??wiAI??ziAI??yiAID?ajAFC?bjAEA?ijAF??i^@F??ba@???ba@??@rnAF?F?@rnAF?Fb??inAFH@`nAFDFJ?rmAFD?imAFD?ti?F?@si?F?F??si?F?@ri?F?F?@qi?F?F?Api?F?F?F?Boi?F?F?F?F?Aoi?F?F?F?Ani?F?F?F?Ami?F?F?F?Bli?F?F?F?Fs?ArkAFCFDF??doAFU?ioAF@?moAF??noAFB?b^@FI?_pAF??^pAFA?bpAF??cpAFA?gpAF??fpAFA?jpAF??kpAFJ?vpAF@?xpAF@?zpAF]=]

local byte = string.byte
local clone = table.clone
local row_tmpl = { [100001] = "", [100002] = "", [100003] = "", [100004] = "", [100005] = "", [100006] = "", [100007] = "", [100008] = "" }
table.clear(row_tmpl)

local connections = table.create(3679)
for i = 1, #NODE_RUNS, 2 do
	for id = NODE_RUNS[i], NODE_RUNS[i + 1] do
		connections[id] = clone(row_tmpl)
	end
end

local function read_more(s, pos, first)
	local v, mul = first - 32, 32
	while true do
		local b = byte(s, pos) - 62
		pos += 1
		if b < 32 then
			return v + b * mul, pos
		end
		v += (b - 32) * mul
		mul *= 32
	end
end

do
	local pos, len = 1, #UNDIR_DATA
	local from = 0
	while pos <= len do
		local b = byte(UNDIR_DATA, pos) - 62
		pos += 1
		if b >= 32 then
			b, pos = read_more(UNDIR_DATA, pos, b)
		end
		from += b

		local count = byte(UNDIR_DATA, pos) - 62
		pos += 1
		if count >= 32 then
			count, pos = read_more(UNDIR_DATA, pos, count)
		end

		local row = connections[from]
		local to = from
		for _ = 1, count do
			b = byte(UNDIR_DATA, pos) - 62
			pos += 1
			if b >= 32 then
				b, pos = read_more(UNDIR_DATA, pos, b)
			end
			to += b
			row[to] = ""
			connections[to][from] = ""
		end
	end
end

do
	local pos, len = 1, #DIR_DATA
	local from = 0
	while pos <= len do
		local b = byte(DIR_DATA, pos) - 62
		pos += 1
		if b >= 32 then
			b, pos = read_more(DIR_DATA, pos, b)
		end
		from += b

		local count = byte(DIR_DATA, pos) - 62
		pos += 1
		if count >= 32 then
			count, pos = read_more(DIR_DATA, pos, count)
		end

		local row = connections[from]
		local to = 0
		for _ = 1, count do
			b = byte(DIR_DATA, pos) - 62
			pos += 1
			if b >= 32 then
				b, pos = read_more(DIR_DATA, pos, b)
			end
			to += b
			row[to] = ""
		end
	end
end

do
	local pos, len = 1, #LABEL_DATA
	local from = 0
	while pos <= len do
		local b = byte(LABEL_DATA, pos) - 62
		pos += 1
		if b >= 32 then
			b, pos = read_more(LABEL_DATA, pos, b)
		end
		from += b

		local count = byte(LABEL_DATA, pos) - 62
		pos += 1
		if count >= 32 then
			count, pos = read_more(LABEL_DATA, pos, count)
		end

		local row = connections[from]
		local to = 0
		for _ = 1, count do
			b = byte(LABEL_DATA, pos) - 62
			pos += 1
			if b >= 32 then
				b, pos = read_more(LABEL_DATA, pos, b)
			end
			to += b

			local li = byte(LABEL_DATA, pos) - 62
			pos += 1
			if li >= 32 then
				li, pos = read_more(LABEL_DATA, pos, li)
			end
			row[to] = LABELS[li]
		end
	end
end

return connections
end

__ATLAS_MODS["@s/movement/pathfinding/mesh_data/edge_rules"] = function()
return {
	Requires35Bees = {
		{ From = 2048, To = 2105 },
		{ From = 2054, To = 2050 },
		{ From = 2053, To = 2050 },
		{ From = 2049, To = 2106 },
		{ From = 2049, To = 2050 },
		{ From = 2049, To = 2105 },
		{ From = 2059, To = 3468 },
	},
}
end

__ATLAS_MODS["@s/movement/pathfinding/mesh_data/jumplinks"] = function()
return {
	[334] = { [166] = "Jump1" },
	[1301] = { [2423] = "Jump1", [2441] = "Jump1", [2432] = "Jump1" },
	[2629] = { [3244] = "Jump1" },
	[2792] = { [2743] = "Jump" },
	[1213] = { [152] = "Jump1" },
	[2632] = { [3248] = "Jump1", [3250] = "Jump1" },
	[2631] = { [3246] = "Jump1", [3248] = "Jump1" },
	[1257] = { [162] = "Jump1", [2903] = "Jump1", [2902] = "Jump1" },
	[2737] = { [2792] = "Jump1" },
	[2201] = { [2368] = "Jump1", [2369] = "Jump1" },
	[1268] = { [2903] = "Jump1", [2902] = "Jump1" },
	[2633] = { [3243] = "Jump1", [3250] = "Jump1" },
	[1235] = { [162] = "Jump1", [157] = "Jump1", [152] = "Jump1" },
	[1224] = { [152] = "Jump1", [157] = "Jump1" },
	[1290] = { [2423] = "Jump1", [2414] = "Jump1", [2432] = "Jump1" },
	[1246] = { [162] = "Jump1", [157] = "Jump1", [2903] = "Jump1" },
	[2628] = { [3242] = "Jump1" },
	[2200] = { [2368] = "Jump1", [2367] = "Jump1" },
	[2381] = { [642] = "Jump1", [643] = "Jump1" },
	[2630] = { [3244] = "Jump1", [3246] = "Jump1" },
	[2383] = { [645] = "Jump1", [644] = "Jump1" },
	[344] = { [174] = "Jump1" },
	[1279] = { [2902] = "Jump1" },
}
end

__ATLAS_MODS["@s/movement/pathfinding/mesh_data/node_rules"] = function()
return {
	DecorationsDestroyed = { 3263, 3264, 3265 },
}
end

__ATLAS_MODS["@s/movement/pathfinding/mesh_data/waypoints"] = function()
-- Packed navmesh waypoints (lossless VLQ-64 delta encoding; generated by scripts/pack_navmesh.py)
local DATA = [=[?|@z?|[?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>XAX>eA?>>X?>>X?>>X?>>XAX>eA?>>X?>>X?>>X?>>X?k?Uqd??>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>X?_I>eA?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>sC?>>X?>>X?>>X?>>X?>>X@>>r??>>X?gK>eA?>>X@>>r??>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?dO>e@?>>X?>>X?>>X?X>k@?>>X?>>X@X>q??>>X?>>X?>>X@kD^?k??>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X@X>q??>>X?>>X@X>q??>>X?>>X?X>k@?>>X?>>X?>>X?e@}?lC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?_K>uH?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?d@>i@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?aAjAqA?>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?qi?R{P?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>aF?>>X?>>X?>>X@>>r??>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>{F?>>X?>>X?>>X?>>X?>>X?>>X?>>X@>>r??>>X@pLc@xK?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X@h?>aC?>>X?X>W?>>X?X>W?>>X?X>W?>>X?X>W?>>X?X>W?>>X?X>W?>>X?X>W?>>X?mBb?X?>>X?X>W?>>X?X>W?>>X?X>W?>>XAy?RT?>>X?X>W?>>X?X>W?>>X?X>W?>>X?{?VJ?>>X?>>X?X>q??>>X?>>X?X>q?@>>r??X>q??>>X?>>X?_g?A^I?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?nCcBiP?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?{?vHy\B>>fA?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>XAX>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>XBmH>a??>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>XE}?nAm\?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>XFX>k@?>>X?>>X?>>XFX>k@?>>X?>>X?>>XFX>k@?>>X?>>X?>>XFX>k@?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?eOgLf_??>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>XA>>l@?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X@>>r??>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?u]nExN?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>aF?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?eD\kL?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC@>>r??>>X?>>XA>>l@?X>sC?>>X?>>XA>>l@?>>X?>>X?X>sC?>>X?>>XA>>l@?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?fBiBmj??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X@_J>bI?>>X?>>X?>>X?>>X?>>X?>>XAX>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>gE?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?sC>iH?>>X?>>X?X>q??>>X?>>X@X>W?>>X@X>W?>>XAX>>AX>>@X>W?>>X?X>q??>>X?>>X?sCj?w@?>>X?X>W?>>X?X>W?>>X?X>W?>>X?X>W?>>X?X>W?>>X?X>W?>>X?X>W?>>X?W>_F?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?oCZqD?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?m?Lf??>>X?>>X?>>X?>>X?X>eAA>>l@?>>X?X>eAA>>l@?>>X?X>eA?>>XA>>l@?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X@yEs@zE?>>X?>>X@X>k@B>>fA?X>eAB>>fA?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?lg?>eO?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?mI>z??>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X@X>k@?>>X?>>X?>>X@X>k@?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?ch?}@`I?>>X?>>XCX>q??>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>XDsD>f??>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?X>eA?>>X?>>X?>>X?>>X?wDr?n??>>X?>>X?>>X?X>k@A>>l@?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X@X>q??>>X?>>X@X>q??>>X?>>X@X>q??>>X?>>X@X>q??>>X?>>X@X>q??>>X?>>X?uCq?Z?>>X?X>W@X>>?>>X?X>W?>>X?X>W?>>X?X>W?>>X?X>W?>>X?X>W?>>X?X>W?>>X?gD^AsG?>>XDX>W?>>XB>>fA?>>X?X>yB?>>XB>>fA?>>X?X>yB?>>X?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?sBa?rD?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X@X>q??>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?yK>Y?>>X?>>X?X>q??>>X?>>X?X>q??>>X@X>W?>>X@X>W?>>X@X>W?>>X@X>W?>>X@X>W?>>X@X>W?>>XAX>>@X>W?>>X?>>XKkD>`??>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>XK^Bj?}F?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>XGd@R]?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?`QyBuP?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?X>k@?>>X?>>X?>>X?kM>bB?>>X?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>XAX>eA?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>X@X>_B@>>r??>>X?>>X?>>X@X>_B@>>r??>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>XAX>eA?>>X?>>X?>>X?>>XAX>eA?>>X?>>X?>>X?>>X@X>_B?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>XAX>eA?>>X?>>X?>>X?>>XAX>eA?>>X?>>X?>>X?>>XAeR>{??>>X@X>W?>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?X>q??>>X?>>X?pL>gI?>>X?X>W?>>X@X>>?^?\h??>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X?>>X?X>yB?>>X?>>X?>>X?>>X?>>X@sI@gP?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X@jAx@hL?>>X@>>r??>>X?X>_B?>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X?>>X?X>_B?>>X?>>X?>>X?>>X@_Rw@eU?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>mD?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?j^?vBmN?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>sC?>>X?>>X?>>X?>>X?>>X?>>X?>>X?sj?uCpJ?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X@X>oH?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>iI?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>iI?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>iI?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>iI?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?X>iI?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?>>X?cE\|E?hc?hEmT?{CeFbF?}C>Q?oCFfJ?CNZ?W>R?hBAu??a?>D?QBN?B>Z?S>^??k?>n??i?>P?n?>}??hATq??M@d??S?`??k?Nr@?g@?M?`A>n@?^?>I?zGXx??e?>_??e?>c??a@>A?`?>b??h?>l??g?>d??g?>k??_?>a??PWoA?T>V?i?@f??[>S?a??Z?T>`??U>T?@>f??p?@L?^?>`??a?Ru@?i@Sg??G>d??pC>lA?T>n??I>v??E>hF?sA>G?mC>O?Cb?_B?A^?oB?>>c??>Je??>@{??I?k??[O??l@P^@?bEm@d@?F>z??^?>@?{?>??U>???>U?T>>?S@Y?R?>?cDQeE?ISaB?S>H?tAIuA?}ON^A?OFR?S@A?E>Q?Q>B?B>R?V?Z?>@j??u??wA?x?W}@??>W?T>H?X>C?zB@W?>>[?>>U?W>r??>>[?W?\?B@[?D?c??T@F?nGDwB?U>>?W>>?p?DY?U>>?W>>?p?D[?U>>?W>>?p?D[?U>>?W>>?p?D[?U>>?W>>?p?>[?U>>?Q>D?h?>_??U>??c?>X?J>W?qNC`Q?OBS?P>M?f?Ah??B>i??h?>Z?j@Sc??pG?aA?G>O?R>>?cIP`B?EQm??{?Xb??O>J?^R[kK?gNDdJ?FAH?c?Vf??HSw??^O@gD?^Ax?i@?q?S{??bITL?D?v??l?>??g?VhB?>>U?>>W?>>U?>GW?`?HbA?>@U?>>W?FIk??RN\?yIw?y@?>>X?q@[^@?fLt@]?o@s@{C?>>W?\>>?>>X?`?>r??V>>?X>>?p@>mA?Y>S?ZPd@??Tz??kAn?@?k?R??B>W?dA>\?_@>g??b?FK?{?Ee??_?>M?>>Z?>>n??>>^??OOu??cRw?{@?c?>>?jN>G?j@Nw@?@Nr??DHd??N>A??>J?b?>>?_?Lu??>Ja??>Lk??>Lk??>>k??d?c?lC?@Hc??@Nm??@Ji??B>o??m?>a??`@>x@?@>h??>>x??>LR?>ET?HE`??ICR?VJF?X>>?Z>>?Z>>?Z>>?>ZZ?Y?>?Y>>?Y>>?W>>?XPX?Z>>?Z>>?Z>>?>>l??Y>>?Y>>?Y>>?WOV?X>>?Z>>?Z>>?Z>>?>WZ?Y>>?Y>>?Y>>?m?aA_C?@>U?B>U?FP??N>@?>>V?X>>?>>U?\NV?>>U?f?>V?>>U?iY_?_??b?Xs@?O>>?K>>?M>>?@>S?L>>?L>>?P>>?k?Gh??TA??J?@??GP?fO>jA?mABaE?i@C^E?K>F?F>R?Y>I?f?>H?c@>A?I>I?xM|@wE?>j?h??>>H?>aC>?lE>P?wLxAoE?>?rC?a?>>?tB>iC?T>>?X>>?X>>?X>>?X>>?X>>?X>>?X>>?X>>?u?>V?^?>>?^?>>?y@>P?>>X?>>X?>>X?>>X?>>P?m?>>?>>R?L>>?l?>t??c?>>?i?>??>>_??p@>O?O^?`??k?>>?nB]_C?>>Z?`?>Y?>>Z?\>J?>>j??h?>X?l?>C?XFK?oEFk@?^?>>?>H^??]>>?>HZ?^?>>?>H\?]>>?>H\?^?>>?>H\?]>>?>F`??^?>>?RU}@?>>Y?X@J?\?N??@Y?Y?M?k?V^C?]>>?>>X?^?>>?k@>e??>>T?>>V?U>B?U>>?j?>V?Q>>?U>>?h?>Z?O>>?U>>?VJe@?>@e??S>>?@?d???@Q?bAl?p??>Bt??a?Wc??>>t??`@gA{K?>D[?f@h?]?HMo??BDQ?B>c??b?>A?d?>A?d?>A?`?>??gA>`??d?>>?l?>>?r@>J?P>X?u@X}@?i?>B?g?>B?W>@?\>c??a?>g??f?^?L?[?[?G?O?`?@a??^?@]?\>[?^?>]?LJM?JLH?@>t??uA>|@?\>c??\>c??\>c??y?>fB?J@Q?N?d??jA>uC?u?>bA?UDhA??Cc@?D>J?XLV?@>L?`@@}??R>h??M>o@?t?>`A?|?F{@?c?Eg??kBMpC?T>J?l@>X?^A>m??|@>m??FKM?ESM?OMU??>Q?b?>Q?Y>Q?sv?i@xQ?uC>q@?I>T?w@BK?p?>V?`?Tc??I>>?W>>?W>>?h?>N?PPmD?S>>?T>W?S>>?Q@I?T>M?B>W?ML???>V?K>??A>O?MLV?H>t??FLR?r?>>?fKk?u??hAl?>?p?N>??>j@?>>`??j?>D?N>d??>>fA?N>P?m?@H?nEx?A?dBv?B?\@R?iA]>?u?W>?cAk?>?dAl?T?>uA>?oDz?_B?OPj??>>c??M@N?W?>?HM`@?>>R?R>>?{SgA|A?>>Z?pCBmB?H>T?B>zD?>>b??e?>C?e@GT?lCHkG?m?>@?b@>F?SYl@?>a?|@?>]nA?i?b@kD?>a?|@?>]nA?{Cj?b@?hAi?>?>>Y?s?HJ??AdA?>BY?[^?O??Er??m?Fo??UJA?AXa??p?c?|??u?L>?|?S`??]>A?g?>F?h@KR?a?>E?s?>F?d@>K?t?>iB?QLE?S>G?Y>>?c?>C?pAKB?VEH?L>f@?{?F{@?e?>B?Q>>?xJUzB?>>\?[>>?\>\?[>>?\>\?[>>?\>\?[>>?\>\?[>>?K>w@?>>\?>>`??`?>r??J>A?IP`??d?>N?A>_??{?KM?d?R{D?>f?y@?p?]S?^@>>?VGY?sBj?L?I>U?a?>I?c?>>?>b?]?C?{??L>>?v?JG?V>>?`?c???l?>>?}?QcA?>>x??>>r??@>f??MJrA?O>K?S>??S>L?W>>?H`?wC?NJ`??X>b??}?I}@?i?m?pP?b?>>?a?j?a??qAi@wE?v@x@zC?>>O?>>O?pHw@kG?w@LC?B`@mD?sC_?dD?T>??D@N?e@IvJ?P>D?c?>>?gE@iF?E>>?U>>?>>H?J>D?P>@?ChBwJ?\>>?\>>?\>>?\>>?\>>AsB>\?\>>?\>>?\>>?\>>?\>>?\>>@qC>\?\>>?\>>?\>>?\>>?\>>?\>>?\>>?oD>\?\>>?\>>?\>>?\>>?\>>?\>>?\>>?oD>\?\>>?\>>?\>>?\>>?\>>?\>>?\>>?oD>\?\>>?\>>?\>>?\>>?\>>?\>>?\>>?oD>\?\>>?\>>?\>>?\>>?\>>?\>>?\>>?oD>\@z?>>?\>>?\>>?\>>?\>>?\>>?oD>\?\>>?\>>?\>>?\>>?\>>?\>>?\>>?oD>\?\>>?\>>?\>>?\>>?\>>?\>>@aC>m??V>U?I>H?p[vAoE?_@>sC?i?@Q?d@?>?{@Ng??j?>>?t?>>?>>Y?}?>C?l?>S?u?RC?@VO?uCr?>?aKaD>?>A[?>>s??>>O?>>g@?>>S?>>{??^Rv@^J?G>Q?d@Da@?>>n??fFDS?_?>W?vBe?`@?gBNf??>>M?V?H?POC?R>|??h@>M?p?>a@?yB>b@?aDhBiM?GDQ?g?CP?ADO?pBCI?z@>{??VBH?T>J?RR\?P>L?HLn??>>T??Nd???>Z??LZ?G>T?KRT?O>P?OJZ?Q>J?WJV?U>??w?p?I?mAIY?eAJ\?@DX?dAOkA?@oDG?YKz??QD??oA>A?m@Ue??I>t??^@>O?xChA{J?{^?mIrw??bJc@cB?m?^?J?oC`?|A?g?>G?jAj?dA??>U?o?i?sA?jCx@fC?>>R?>>R?>>R?>>R?M>m@?>>R?>>R?>>R?>>R?>>R?M>aA?>>R?>>R?>>R?>>R?>>R?M>aA?>>R?>>R?>>R?>>R?>>R?M>aA?>>R?>>R?>>R?>>R?>>R?M>aA?>>R?>>R?>>R?>>R?>>R?M>aA?>>R?>>R?>>R?>>R?M>m@?>>R?>>R?>>R?>>R?M>m@?>>R?>>R?>>R?M>y??>>R?>>R?>>R?M>y??>>R?>>R?>>R?M>y??>>R?>>R?M>e??>>R?>>R?M>e??>>R?M>Q?>>R?nC>|@?oCZvB?>>Q?>>Q?>>Q?>>Q?>>Q?>>Q?>>Q?>>Q?>>Q?>>Q?>>Q?R>zD?>>Q?>>Q?>>Q?>>Q?>>Q?>>Q?>>Q?>>Q?>>Q?>>Q?R>rC?>>Q?>>Q@>>e??>>Q?>>Q?>>Q?>>Q?R>jB?>>Q@>>e??>>Q?>>Q?>>Q?>>Q?R>vA@>>e??>>Q?>>Q?>>Q?>>Q?R>bA?>>Q?>>Q?>>Q?>>Q?R>z??>>Q?>>Q?>>Q?R>f??>>Q?R>>?uA>y??hLg@H?z@>Q?m@@b@?yINqB?>>Q?cExAi@?uAc?dA?P>>?P>>?P>>?P>>?P>>?P>>?P>>?P>>?P>>?P>>?P>>?^MqDuC?{D`Bx@?z?C@?gCPf??b?@G?b?>M???_??[>H?g??P?KIQ?O>[?I>g??GTW?UPU?^?Q??>?m@?p@u@r@?oDvBC?xb?oAaB?T>S?u?>r??j@>g@?{?>>?J>fA?d?>Y?_?>j@?v@@q??B?f??a?>^??NJN?`?>[?R>X?[>X?f?JK?Y>X?h?>h??V>Q?HLJ?U>R?t?>R?M>L?ZH>?M>J?b?B\?yCq?uD?jEbdo?a_@?NBM?KBK?IBH?MAG?KAL?NAP?L^@sE?>PK?WKA?HLA?j?KB?GLA?JAa??u?>>?XB>]=]
local byte = string.byte
local new_vec3 = Vector3.new
local waypoints = table.create(3679)
local pos, len = 1, #DATA
local id, x, y, z = 0, 0, 0, 0

local function read_more(first)
	local v, mul = first - 32, 32
	while true do
		local b = byte(DATA, pos) - 62
		pos += 1
		if b < 32 then
			return v + b * mul
		end
		v += (b - 32) * mul
		mul *= 32
	end
end

while pos <= len do
	local b = byte(DATA, pos) - 62
	pos += 1
	if b >= 32 then
		b = read_more(b)
	end
	id += b

	b = byte(DATA, pos) - 62
	pos += 1
	if b >= 32 then
		b = read_more(b)
	end
	x += if b % 2 == 0 then b * 0.5 else -(b + 1) * 0.5

	b = byte(DATA, pos) - 62
	pos += 1
	if b >= 32 then
		b = read_more(b)
	end
	y += if b % 2 == 0 then b * 0.5 else -(b + 1) * 0.5

	b = byte(DATA, pos) - 62
	pos += 1
	if b >= 32 then
		b = read_more(b)
	end
	z += if b % 2 == 0 then b * 0.5 else -(b + 1) * 0.5

	waypoints[id] = new_vec3(x, y, z)
end

return waypoints
end

__ATLAS_MODS["@s/movement/pathfinding/nearest"] = function()
local Types = __ATLAS_REQUIRE("@s/types")

local LEAF_MAX = 6

return function(points)
	local e_id = {}
	local e_x = {}
	local e_y = {}
	local e_z = {}
	local n = 0

	for id, position in points do
		n += 1
		e_id[n] = id
		e_x[n] = position.X
		e_y[n] = position.Y
		e_z[n] = position.Z
	end

	if n == 0 then
		return function(
			_point,
			_limit,
			_params,
			_blocked
		)
			return nil
		end
	end

	local t_axis = {}
	local t_split = {}
	local t_left = {}
	local t_right = {}
	local next_idx = 0

	local function swap(i, j)
		e_id[i], e_id[j] = e_id[j], e_id[i]
		e_x[i], e_x[j] = e_x[j], e_x[i]
		e_y[i], e_y[j] = e_y[j], e_y[i]
		e_z[i], e_z[j] = e_z[j], e_z[i]
	end

	local function nth_element(arr, lo, hi, k)
		while lo < hi do
			local mid = (lo + hi) // 2
			if arr[mid] < arr[lo] then
				swap(lo, mid)
			end
			if arr[hi] < arr[lo] then
				swap(lo, hi)
			end
			if arr[mid] < arr[hi] then
				swap(mid, hi)
			end

			local pivot = arr[hi]
			local lt = lo
			local i = lo
			local gt = hi

			while i <= gt do
				local v = arr[i]
				if v < pivot then
					if i ~= lt then
						swap(i, lt)
					end
					lt += 1
					i += 1
				elseif v > pivot then
					swap(i, gt)
					gt -= 1
				else
					i += 1
				end
			end

			if k < lt then
				hi = lt - 1
			elseif k > gt then
				lo = gt + 1
			else
				return
			end
		end
	end

	local function build(lo, hi)
		next_idx += 1
		local idx = next_idx

		if hi - lo < LEAF_MAX then
			t_axis[idx] = 0
			t_left[idx] = lo
			t_right[idx] = hi
			return idx
		end

		local min_x = e_x[lo]
		local max_x = min_x
		local min_y = e_y[lo]
		local max_y = min_y
		local min_z = e_z[lo]
		local max_z = min_z

		for i = lo + 1, hi do
			local px = e_x[i]
			local py = e_y[i]
			local pz = e_z[i]
			if px < min_x then
				min_x = px
			elseif px > max_x then
				max_x = px
			end
			if py < min_y then
				min_y = py
			elseif py > max_y then
				max_y = py
			end
			if pz < min_z then
				min_z = pz
			elseif pz > max_z then
				max_z = pz
			end
		end

		local sx = max_x - min_x
		local sy = max_y - min_y
		local sz = max_z - min_z
		if sx == 0 and sy == 0 and sz == 0 then
			t_axis[idx] = 0
			t_left[idx] = lo
			t_right[idx] = hi
			return idx
		end

		local axis
		local arr
		if sx >= sy and sx >= sz then
			axis = 1
			arr = e_x
		elseif sy >= sz then
			axis = 2
			arr = e_y
		else
			axis = 3
			arr = e_z
		end

		local mid = (lo + hi) // 2
		nth_element(arr, lo, hi, mid)

		t_axis[idx] = axis
		t_split[idx] = arr[mid]
		t_left[idx] = build(lo, mid)
		t_right[idx] = build(mid + 1, hi)
		return idx
	end

	local root = build(1, n)
	local st_node = table.create(32, 0)
	local st_sq = table.create(32, 0)

	return function(point, limit, params, blocked)
		local px = point.X
		local py = point.Y
		local pz = point.Z
		local radius = limit or math.huge
		local best = nil
		local best_sq = radius * radius

		local top = 1
		st_node[1] = root
		st_sq[1] = 0

		while top > 0 do
			local idx = st_node[top]
			local min_sq = st_sq[top]
			top -= 1
			if not (min_sq < best_sq) then
				continue
			end

			local axis = t_axis[idx]
			while axis ~= 0 do
				local offset = (if axis == 1 then px elseif axis == 2 then py else pz) - t_split[idx]
				local split_sq = offset * offset
				local near, far = t_left[idx], t_right[idx]
				if offset > 0 then
					near, far = far, near
				end
				if split_sq < best_sq then
					top += 1
					st_node[top] = far
					st_sq[top] = split_sq
				end
				idx = near
				axis = t_axis[idx]
			end

			for i = t_left[idx], t_right[idx] do
				local dx = e_x[i] - px
				local dy = e_y[i] - py
				local dz = e_z[i] - pz
				local dist_sq = dx * dx + dy * dy + dz * dz
				if dist_sq < best_sq then
					local id = e_id[i]
					if
						not (blocked and blocked[id])
						and not (params and workspace:Raycast(point, Vector3.new(dx, dy, dz), params))
					then
						best = id
						best_sq = dist_sq
					end
				end
			end
		end

		return best
	end
end
end

__ATLAS_MODS["@s/movement/pathfinding/paths"] = function()
local Cannon = __ATLAS_REQUIRE("@s/movement/pathfinding/paths/cannon")
local CannonCosts = __ATLAS_REQUIRE("@s/movement/pathfinding/paths/cannon_costs")
local UseToy = __ATLAS_REQUIRE("@s/movement/pathfinding/paths/toys")



local handlers = {
	KingBeetle = __ATLAS_REQUIRE("@s/movement/pathfinding/paths/kingbeetle"),
}

local groups = {
	__ATLAS_REQUIRE("@s/movement/pathfinding/paths/diamond"),
	__ATLAS_REQUIRE("@s/movement/pathfinding/paths/drop"),
	__ATLAS_REQUIRE("@s/movement/pathfinding/paths/jump"),
}

for _, group in groups do
	for label, handler in group do
		handlers[label] = handler
	end
end

local toy_names = CannonCosts.ToyNames
local cannon_times = CannonCosts.CannonTimes

--- nil   = no handler,
--- false = handler failed
return function(label, target)
	local handler = handlers[label]
	if handler then
		return handler(target)
	end

	local timing = cannon_times[label]
	if timing then
		return Cannon(target, timing.Delay, timing.Duration)
	end

	local toy = toy_names[label]
	if toy then
		return UseToy(toy)
	end

	return nil
end
end

__ATLAS_MODS["@s/movement/pathfinding/paths/cannon"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Services = __ATLAS_REQUIRE("@s/services")
local PreRender = Services.RunService.PreRender
local WaitWhile = Services.WaitWhile
local UseToy = __ATLAS_REQUIRE("@s/movement/pathfinding/paths/toys")
local Kinematics = __ATLAS_REQUIRE("@s/movement/pathfinding/kinematics")

local Walk = __ATLAS_REQUIRE("@s/movement/walk")
local DistanceSq = Walk.HorizontalDistanceSquared
local Stopped = Walk.Stopped
local InAir = Walk.InAir
local WaitUntilLanded = Walk.WaitUntilLanded

return function(target, delay, duration)
	if not UseToy("Red Cannon") then
		return false
	end

	local character = State.Character
	local humanoid = State.Humanoid
	local root = State.Root

	if duration == 0 then
		-- stylua: ignore
		WaitWhile(function()
			return DistanceSq(root.Position, target) > 16
				and not Stopped(humanoid)
		end, delay)
	else
		task.wait(delay)

		if Stopped(humanoid) then
			return false
		end

		humanoid.Jump = true
		humanoid.Jump = false
		humanoid.Jump = true
		humanoid.Jump = false

		local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		local remaining = duration * math.clamp(36 / ws, 0.85, 1.35)
		local tx, ty, tz = target.X, target.Y, target.Z

		while not Stopped(humanoid) and remaining > 0 do
			local pos = root.Position
			local dx, dz = tx - pos.X, tz - pos.Z
			local dist_sq = dx * dx + dz * dz
			local cur_ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
			local arrive_r = 4 + math.clamp((cur_ws - 40) * 0.05, 0, 2.5)

			if dist_sq < arrive_r * arrive_r or (pos.Y <= ty + 4 and dist_sq < 196) or not InAir(character, humanoid) then
				break
			end

			humanoid:Move(Vector3.new(dx, 0, dz).Unit, false)
			remaining -= PreRender:Wait()
		end

		if Stopped(humanoid) then
			return false
		end

		humanoid.Jump = true
	end

	return WaitUntilLanded(character, humanoid)
end
end

__ATLAS_MODS["@s/movement/pathfinding/paths/cannon_costs"] = function()


local CANNON_OVERHEAD = 1.2

local ToyNames = {
	BluePortal = "Blue Portal",
	RedPortal = "Red Portal",
	BlueCannon = "Blue Cannon",
	YellowCannon = "Yellow Cannon",
	Slingshot = "Slingshot",
}

local CannonTimes = {
	["20BeeGate"] = { Delay = 0.6, Duration = 5 },
	["Badge Guild"] = { Delay = 0.95, Duration = 4.7 },
	["Bamboo Field"] = { Delay = 1.25, Duration = 2 },
	["Blue Flower Field"] = { Delay = 0.7, Duration = 3.3 },
	["Blue HQ"] = { Delay = 0.4, Duration = 4.4 },
	["Brown Bear"] = { Delay = 1.4, Duration = 6 },
	["Cactus Field"] = { Delay = 0.95, Duration = 2.7 },
	["Clover Field"] = { Delay = 0.5, Duration = 4 },
	["Honey Bee"] = { Delay = 1.15, Duration = 6 },
	["Mountain Top Field"] = { Delay = 2.25, Duration = 0 },
	["Mythic Meteor Shower"] = { Delay = 0.95, Duration = 6 },
	["Pine Tree Forest"] = { Delay = 0.925, Duration = 5 },
	["Pineapple Patch"] = { Delay = 1.85, Duration = 3 },
	["Polar Bear"] = { Delay = 1.2, Duration = 1.4 },
	["Pumpkin Patch"] = { Delay = 0.95, Duration = 3.5 },
	["Rose Field"] = { Delay = 0.55, Duration = 3 },
	["Spider Field"] = { Delay = 0.9, Duration = 0.3 },
	["Star Hall"] = { Delay = 0.75, Duration = 4.15 },
	["Strawberry Field"] = { Delay = 0.7, Duration = 1.8 },
	["Stump Field"] = { Delay = 1.85, Duration = 5.4 },
	["Treat Dispenser"] = { Delay = 1.6, Duration = 2.3 },
}

local Costs = {
	BluePortal = 2.2,
	RedPortal = 2.2,
	BlueCannon = 3.0,
	YellowCannon = 3.0,
	Slingshot = 3.0,
}

for label, timing in CannonTimes do
	Costs[label] = timing.Delay + timing.Duration + CANNON_OVERHEAD
end

return {
	ToyNames = ToyNames,
	CannonTimes = CannonTimes,
	Costs = Costs,
}
end

__ATLAS_MODS["@s/movement/pathfinding/paths/diamond"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Services = __ATLAS_REQUIRE("@s/services")
local Heartbeat = Services.RunService.Heartbeat
local PreRender = Services.RunService.PreRender
local Kinematics = __ATLAS_REQUIRE("@s/movement/pathfinding/kinematics")

local Movement = __ATLAS_REQUIRE("@s/movement/walk")
local Stopped = Movement.Stopped

local Face = __ATLAS_REQUIRE("@s/movement/face")
local ShiftLock = Face.ShiftLock

local RIGHT = Vector3.new(1, 0, 0)
local UP = Vector3.new(0, 1, -0.5)
local DOWN = Vector3.new(0, -1, -0.5)
local START = Vector3.new(-340, 132, -378)

local function glide(target, duration)
	local character, humanoid, root = State.Character, State.Humanoid, State.Root
	task.wait(0.3)

	local end_time = os.clock() + 1
	while not character:FindFirstChild("Glider") and not Stopped(humanoid) and os.clock() < end_time do
		humanoid.Jump = true
		Heartbeat:Wait()
		humanoid.Jump = false
		Heartbeat:Wait()
	end

	if character:FindFirstChild("Glider") then
		local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		local remaining = duration * math.clamp(36 / ws, 0.85, 1.25)
		local tx, tz = target.X, target.Z

		while not Stopped(humanoid) and remaining > 0 do
			local pos = root.Position
			local dx, dz = tx - pos.X, tz - pos.Z
			local cur_ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
			local arrive_r = 4 + math.clamp((cur_ws - 40) * 0.05, 0, 2.5)

			if dx * dx + dz * dz < arrive_r * arrive_r or not Movement.InAir(character, humanoid) then
				break
			end

			humanoid:Move(Vector3.new(dx, 0, dz).Unit, false)
			remaining -= PreRender:Wait()
		end

		if Stopped(humanoid) then
			return false
		end

		humanoid.Jump = true
		humanoid.Jump = false
		return Movement.WaitUntilLanded(character, humanoid)
	end

	return false
end

local function aimed_glide(target, up)
	local humanoid = State.Humanoid
	local camera = workspace.CurrentCamera

	if ShiftLock(true) then
		camera.CFrame = CFrame.fromMatrix(camera.CFrame.Position, RIGHT, up)
		task.wait(0.2)

		if not Stopped(humanoid) and ShiftLock(false) then
			return glide(target, 0.8)
		end
	end

	return false
end

return {
	DiamondGlider = function(target)
		return glide(target, 2.6)
	end,
	Diamond1 = function(target)
		return aimed_glide(target, UP)
	end,
	Diamond2 = function(target)
		return Movement.WalkTo(State.Humanoid, State.Root, START, 5) and aimed_glide(target, DOWN)
	end,
	Diamond3 = function(target)
		return aimed_glide(target, DOWN)
	end,
}
end

__ATLAS_MODS["@s/movement/pathfinding/paths/drop"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local WAIT_OFFSET = Vector3.new(0, 0, 2)

local Walk = __ATLAS_REQUIRE("@s/movement/walk")
local Stopped = Walk.Stopped
local MoveTowardFor = Walk.MoveTowardFor
local Jump = Walk.Jump
local WaitUntilLanded = Walk.WaitUntilLanded
local Kinematics = __ATLAS_REQUIRE("@s/movement/pathfinding/kinematics")

local function DropWait(_target)
	task.wait(0.5)
	return WaitUntilLanded(State.Character, State.Humanoid)
end

local function TunnelBearDrop(target)
	task.wait(0.2)
	local humanoid, root = State.Humanoid, State.Root
	local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
	local leg = math.clamp(0.2 * (32 / ws), 0.1, 0.35)
	return MoveTowardFor(humanoid, root, target, leg) and MoveTowardFor(humanoid, root, target + WAIT_OFFSET, leg)
end

local function Night(target)
	local character, humanoid, root = State.Character, State.Humanoid, State.Root
	task.wait(0.25)

	if Stopped(humanoid) then
		return false
	end

	local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
	local hold = math.clamp(32 / ws, 0.45, 1.35)
	Jump()
	return MoveTowardFor(humanoid, root, target, hold) and WaitUntilLanded(character, humanoid)
end

return {
	DropWait = DropWait,
	TunnelBearDrop = TunnelBearDrop,
	Night = Night,
}
end

__ATLAS_MODS["@s/movement/pathfinding/paths/jump"] = function()
local State = __ATLAS_REQUIRE("@s/state")

local Services = __ATLAS_REQUIRE("@s/services")
local RunService = Services.RunService
local Player = Services.LocalPlayer

local Movement = __ATLAS_REQUIRE("@s/movement/walk")
local Stopped = Movement.Stopped
local Jump = Movement.Jump
local Kinematics = __ATLAS_REQUIRE("@s/movement/pathfinding/kinematics")

local function Reset(_target)
	State.Humanoid.Health = 0
	Player.CharacterAdded:Wait()

	task.wait(1)
	return not Stopped(State.Humanoid)
end

local function jump_to(target, coconut)
	local humanoid, root = State.Humanoid, State.Root
	local x, y, z = target.X, target.Y, target.Z + (if coconut then 10 else 0)
	local start_pos = root.Position
	local init_dist = math.sqrt((x - start_pos.X) ^ 2 + (z - start_pos.Z) ^ 2)
	local timeout = Kinematics.EdgeTimeout(init_dist, humanoid.WalkSpeed, 2.0, 5.0)
	local end_time = os.clock() + timeout

	while not Stopped(humanoid) and os.clock() < end_time do
		local pos = root.Position
		local height = math.abs(pos.Y - y)

		local dx = x - pos.X
		local dz = z - pos.Z
		local distance = dx * dx + dz * dz
		local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		local arrive_r = 4 + math.clamp((ws - 40) * 0.04, 0, 2)

		if
			coconut and height < 2 and humanoid:GetState() == Enum.HumanoidStateType.Landed
			or not coconut and distance < arrive_r * arrive_r
		then
			return true
		end

		if coconut or height > 2 then
			Jump()
		end

		humanoid:Move(Vector3.new(dx, 0, dz).Unit, false)
		RunService.PreRender:Wait()
	end

	return false
end

local function MultiJump(target)
	return jump_to(target, false)
end

local function CoconutJump(target)
	return jump_to(target, true)
end

return {
	Reset = Reset,
	MultiJump = MultiJump,
	CoconutJump = CoconutJump,
}
end

__ATLAS_MODS["@s/movement/pathfinding/paths/kingbeetle"] = function()
local State = __ATLAS_REQUIRE("@s/state")

local Walk = __ATLAS_REQUIRE("@s/movement/walk")
local Stopped = Walk.Stopped
local WalkTo = Walk.WalkTo
local Jump = Walk.Jump
local Kinematics = __ATLAS_REQUIRE("@s/movement/pathfinding/kinematics")

local START = Vector3.new(219, 4, 125)
local FLOWER_START = Vector3.new(227, 4, 120)
local FLOWER_EDGE = Vector3.new(219, 18, 132)

return function(target)
	local humanoid, root = State.Humanoid, State.Root
	local flower = workspace.Decorations.Misc:FindFirstChild("Blue Flower 5")

	if not WalkTo(humanoid, root, if flower then FLOWER_START else START, 2, false, nil, nil, false, true) then
		return false
	end

	-- stylua: ignore start
	local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
	task.wait(math.clamp(0.25 + (ws - 30) * 0.003, 0.2, 0.45))
	if Stopped(humanoid) then return false end
	Jump()
	-- stylua: ignore end

	if flower and not WalkTo(humanoid, root, FLOWER_EDGE, 2, false, nil, nil, false, true) then
		return false
	end

	return WalkTo(humanoid, root, target, 2, false, nil, nil, false, true)
end
end

__ATLAS_MODS["@s/movement/pathfinding/paths/toys"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Player = __ATLAS_REQUIRE("@s/services").LocalPlayer

local Button = __ATLAS_REQUIRE("@s/remotes").Button
local WalkTo = __ATLAS_REQUIRE("@s/movement/walk").WalkTo

return function(name)
	local humanoid = State.Humanoid
	local root = State.Root

	local toy = workspace.Toys:FindFirstChild(name)
	local platform = if toy then toy:FindFirstChild("Platform") else nil

	if not toy or not platform or not platform:IsA("BasePart") then
		return false
	end

	local target = platform.Position
	local delta = root.Position - target

	if delta:Dot(delta) > 12 * 12 and not WalkTo(humanoid, root, target, 8, true) then
		return false
	end

	local _text, color = Button("Toys", true, Player, toy)
	if color == "Red" then
		return false
	end

	Button("Toys", nil, Player, toy)
	task.wait(if name == "Red Cannon" then 0.1 else 1)
	return true
end
end

__ATLAS_MODS["@s/movement/pathfinding/route_rules"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Config = __ATLAS_REQUIRE("@s/core/config")


















local decorations_destroyed = Config.State.hide_decorations == true
Config.Subscribe("hide_decorations", function(value)
	if value == true then
		decorations_destroyed = true
	end
end)

local is_blocked_fns = {
	Requires35Bees = function()
		return State.Bees < 35
	end,
	DecorationsDestroyed = function()
		return decorations_destroyed or Config.State.hide_decorations == true
	end,
}

local function block_edge(blocked, from, to)
	local row = blocked[from]

	if not row then
		row = {}
		blocked[from] = row
	end

	row[to] = true
end

return function(edge_rules, node_rules)
	local blocked_edges = {}
	local blocked_nodes = {}
	local checked = {}

	local function check_condition(condition)
		local previous = checked[condition]
		if previous ~= nil then
			return previous
		end

		local is_blocked_fn = is_blocked_fns[condition]
		local blocked = true

		if is_blocked_fn then
			blocked = is_blocked_fn()
		end

		checked[condition] = blocked
		return blocked
	end

	for condition, edges in edge_rules do
		if #edges == 0 or not check_condition(condition) then
			continue
		end

		for _, edge in edges do
			block_edge(blocked_edges, edge.From, edge.To)

			if edge.BothWays then
				block_edge(blocked_edges, edge.To, edge.From)
			end
		end
	end

	for condition, nodes in node_rules do
		if #nodes > 0 and check_condition(condition) then
			for _, id in nodes do
				blocked_nodes[id] = true
			end
		end
	end

	local edges = if next(blocked_edges) then blocked_edges else nil
	local nodes = if next(blocked_nodes) then blocked_nodes else nil
	return if edges or nodes then { Edges = edges, Nodes = nodes } else nil
end
end

__ATLAS_MODS["@s/movement/pathfinding/search"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Kinematics = __ATLAS_REQUIRE("@s/movement/pathfinding/kinematics")
local LabelOverhead = Kinematics.LabelOverhead

local MANDATORY_JUMP_PENALTY = 4.0





























local function comes_before(a, b)
	return a.Priority < b.Priority or (a.Priority == b.Priority and a.Serial < b.Serial)
end

local function move_up(open_set, node)
	local index = node.Index

	while index > 1 do
		local parent_index = math.floor(index / 2)
		local parent = open_set[parent_index]

		if not comes_before(node, parent) then
			break
		end

		open_set[index] = parent
		parent.Index = index
		index = parent_index
	end

	open_set[index] = node
	node.Index = index
end

local function take_next(open_set)
	local first = open_set[1]
	local last = table.remove(open_set)
	local size = #open_set

	if size > 0 and last then
		local index = 1

		while index * 2 <= size do
			local child = index * 2
			if child < size and comes_before(open_set[child + 1], open_set[child]) then
				child += 1
			end

			-- stylua: ignore start
			local node = open_set[child]
			if not comes_before(node, last) then break end
			-- stylua: ignore end

			open_set[index] = node
			node.Index = index
			index = child
		end

		open_set[index] = last
		last.Index = index
	end

	return first
end

local function build_path(
	nodes,
	waypoints,
	goal,
	destination
)
	local path = {}
	local serial = goal
	local node = nodes[serial]

	while node do
		-- stylua: ignore start
		local parent = node.Parent
		if not parent then break end
		-- stylua: ignore end

		local point = {
			Position = waypoints[serial],
			Label = node.Label,
		}
		if _G.dev then
			point.Id = serial
		end

		serial = parent
		node = nodes[serial]
		path[#path + 1] = point
	end

	local count = #path
	for i = 1, math.floor(count / 2) do
		local j = count - i + 1
		path[i], path[j] = path[j], path[i]
	end

	local point = {
		Position = destination,
		Label = "",
	}

	if _G.dev then
		point.Id = goal
	end

	path[count + 1] = point
	return path
end

local function build_cannon_pads(
	waypoints,
	cannon_links,
	cannon_costs,
	blocked_edges,
	blocked_nodes,
	gx,
	gy,
	gz,
	inv_ws
)
	local pads = {}
	local pad_edges = {}

	for from, edges in cannon_links do
		if blocked_nodes and blocked_nodes[from] then
			continue
		end
		local sp = waypoints[from]
		if not sp then
			continue
		end
		local blocked_row = if blocked_edges then blocked_edges[from] else nil
		local best = math.huge
		local elist = {}

		for to, label in edges do
			if (blocked_nodes and blocked_nodes[to]) or (blocked_row and blocked_row[to]) then
				continue
			end
			local tp = waypoints[to]
			if not tp then
				continue
			end
			local c_time = if cannon_costs and cannon_costs[label] then cannon_costs[label] else 4.5
			local dx, dy, dz = tp.X - gx, tp.Y - gy, tp.Z - gz
			local rem = c_time + math.sqrt(dx * dx + dy * dy + dz * dz) * inv_ws
			if rem < best then
				best = rem
			end
			elist[#elist + 1] = { to_p = tp, cost = c_time }
		end

		if best < math.huge then
			local idx = #pads + 1
			pads[idx] = { serial = from, x = sp.X, y = sp.Y, z = sp.Z, rem = best }
			pad_edges[idx] = elist
		end
	end

	local pad_count = #pads
	if pad_count == 0 then
		return nil
	end

	-- Bellman-Ford relaxation over cannon/portal pads preserves admissibility for multi-cannon chains.
	for _ = 1, math.min(pad_count, 4) do
		local changed = false
		for i = 1, pad_count do
			local pad = pads[i]
			local elist = pad_edges[i]
			for e = 1, #elist do
				local edge = elist[e]
				local tp = edge.to_p
				local tpx, tpy, tpz = tp.X, tp.Y, tp.Z
				local c_time = edge.cost
				for j = 1, pad_count do
					local other = pads[j]
					if c_time + other.rem < pad.rem then
						local dx, dy, dz = tpx - other.x, tpy - other.y, tpz - other.z
						local cand = c_time + math.sqrt(dx * dx + dy * dy + dz * dz) * inv_ws + other.rem
						if cand < pad.rem - 1e-6 then
							pad.rem = cand
							changed = true
						end
					end
				end
			end
		end
		if not changed then
			break
		end
	end

	return pads
end

return function(
	waypoints,
	connections,
	start_serial,
	goal_serial,
	start,
	destination,
	cannon_links,
	blocked,
	options
)
	local blocked_edges = if blocked then blocked.Edges else nil
	local blocked_nodes = if blocked then blocked.Nodes else nil

	if blocked_nodes and (blocked_nodes[start_serial] or blocked_nodes[goal_serial]) then
		return nil
	end

	local time_ws = if options and type(options.WalkSpeed) == "number"
		then Kinematics.ClampSpeed(options.WalkSpeed)
		else nil
	local inv_ws = if time_ws then 1 / time_ws else 0
	local jump_vel = if options then options.JumpVelocity else nil
	local gravity = if options then options.Gravity else nil
	local cannon_costs = if options then options.CannonCosts else nil
	local jump_links = if options then options.JumpLinks else nil

	local goal = waypoints[goal_serial]
	local gx, gy, gz = goal.X, goal.Y, goal.Z
	local has_cannons = cannon_links ~= nil and next(cannon_links) ~= nil
	local discounted_links = if not time_ws
			and has_cannons
			and (destination - start).Magnitude >= 300
		then cannon_links
		else nil
	local cannon_pads = if time_ws and has_cannons and cannon_links
		then build_cannon_pads(waypoints, cannon_links, cannon_costs, blocked_edges, blocked_nodes, gx, gy, gz, inv_ws)
		else nil
	local pad_count = if cannon_pads then #cannon_pads else 0

	local first = {
		Serial = start_serial,
		Cost = 0,
		Heuristic = 0,
		Priority = 0,
		Index = 1,
		Label = "",
	}

	local open_set = { first }
	local nodes = { [start_serial] = first }

	while #open_set > 0 do
		local current = take_next(open_set)
		local serial = current.Serial

		if serial == goal_serial then
			return build_path(nodes, waypoints, serial, destination)
		end

		current.Index = 0
		local neighbors = connections[serial]
		local blocked_neighbors = if blocked_edges then blocked_edges[serial] else nil

		if not neighbors then
			continue
		end

		local position = waypoints[serial]
		local px, py, pz = position.X, position.Y, position.Z
		local shortcuts = if discounted_links then discounted_links[serial] else nil
		local time_cannons = if time_ws and has_cannons and cannon_links then cannon_links[serial] else nil
		local jump_shortcuts = if time_ws and jump_links then jump_links[serial] else nil
		local cannon_cost

		for neighbor, label in neighbors do
			if (blocked_neighbors and blocked_neighbors[neighbor]) or (blocked_nodes and blocked_nodes[neighbor]) then
				continue
			end

			local known = nodes[neighbor]
			local target = waypoints[neighbor]

			if (known and known.Index == 0) or not target then
				continue
			end

			local is_opt_jump = jump_shortcuts ~= nil and jump_shortcuts[neighbor] == label
			if is_opt_jump then
				if not Kinematics.CanClearJumpLink(position, target, time_ws, jump_vel, gravity) then
					continue
				end
			end

			local tx, ty, tz = target.X, target.Y, target.Z
			local edge_cost
			if time_ws then
				local is_cannon = time_cannons ~= nil and time_cannons[neighbor] == label
				if is_cannon then
					edge_cost = if cannon_costs and cannon_costs[label] then cannon_costs[label] else 4.5
				else
					local dx, dy, dz = tx - px, ty - py, tz - pz
					edge_cost = math.sqrt(dx * dx + dy * dy + dz * dz) * inv_ws + (LabelOverhead[label] or 0)
					if
						not is_opt_jump
						and (label == "Jump" or label == "Jump1")
						and not Kinematics.CanClearJumpLink(position, target, time_ws, jump_vel, gravity)
					then
						edge_cost += MANDATORY_JUMP_PENALTY
					end
				end
			elseif shortcuts and shortcuts[neighbor] == label then
				edge_cost = cannon_cost or (start - position).Magnitude * 0.7
				cannon_cost = edge_cost
			else
				local dx, dy, dz = tx - px, ty - py, tz - pz
				edge_cost = math.sqrt(dx * dx + dy * dy + dz * dz)
			end

			local cost = current.Cost + edge_cost

			if known then
				if cost >= known.Cost then
					continue
				end

				known.Cost = cost
				known.Priority = cost + known.Heuristic
				known.Parent = serial
				known.Label = label
				move_up(open_set, known)
			else
				local heuristic
				if time_ws then
					local hdx, hdy, hdz = tx - gx, ty - gy, tz - gz
					local best_h = math.sqrt(hdx * hdx + hdy * hdy + hdz * hdz) * inv_ws
					if cannon_pads then
						for p = 1, pad_count do
							local pad = cannon_pads[p]
							if pad.rem < best_h then
								local sdx, sdy, sdz = tx - pad.x, ty - pad.y, tz - pad.z
								local cand = math.sqrt(sdx * sdx + sdy * sdy + sdz * sdz) * inv_ws + pad.rem
								if cand < best_h then
									best_h = cand
								end
							end
						end
					end
					heuristic = best_h
				elseif discounted_links then
					heuristic = 0
				else
					local hdx, hdy, hdz = tx - gx, ty - gy, tz - gz
					heuristic = math.sqrt(hdx * hdx + hdy * hdy + hdz * hdz)
				end

				local node = {
					Serial = neighbor,
					Cost = cost,
					Heuristic = heuristic,
					Priority = cost + heuristic,
					Index = #open_set + 1,
					Parent = serial,
					Label = label,
				}

				nodes[neighbor] = node
				move_up(open_set, node)
			end
		end
	end

	return nil
end
end

__ATLAS_MODS["@s/movement/shops"] = function()
return {
	BlueHQ = Vector3.new(282, 5, 83),
	RedHQ = Vector3.new(-325, 21, 197),
	GummyBearShop = Vector3.new(273, 25270, -785),
	DiamondMaskShop = Vector3.new(-337, 132, -390),
	LavaShop = Vector3.new(298, 26, 272),

	["Petal Shop"] = Vector3.new(-500, 50, 450),
	EventShop = Vector3.new(-230, 16, 400),
	BasicShop = Vector3.new(77, 5, 293),
	ProShop = Vector3.new(165, 69, -155),
	Mountaintop = Vector3.new(-19, 177, -160),
	CoconutShop = Vector3.new(-140, 72, 500),
	DapperBeequipShop = Vector3.new(504, 139, -366),
	DapperPlanterShop = Vector3.new(540, 139, -325),
	BadgeBearersGuild = Vector3.new(-390, 69, -25),
	MasterRoomShop = Vector3.new(-487, 70, 1),

	DigitalBeeShop = Vector3.new(-473, 61, 111),
	RoyalJellyShop = Vector3.new(-298, 52, 68),
	BasicEggShop = Vector3.new(-140, 2, 240),
	TreatShop = Vector3.new(-230, 5, 89),
}
end

__ATLAS_MODS["@s/movement/tween"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local Services = __ATLAS_REQUIRE("@s/services")
local TweenService = Services.TweenService
local RunService = Services.RunService
local Heartbeat = RunService.Heartbeat

local Walk = __ATLAS_REQUIRE("@s/movement/walk")
local Stopped = Walk.Stopped

local DEFAULT_TWEEN_SPEED = 65
local MIN_TWEEN_SPEED = 16
local MAX_TWEEN_SPEED = 200
local ARRIVAL_RADIUS = 12
local FIELD_ARRIVAL_RADIUS = 2.5
local SKIP_RADIUS = 4
local FIELD_SKIP_RADIUS = 0.75
local GLIDE_IDLE_RELEASE = 0.35
local TURN_RATE = 10.0 -- rad/s (~0.16s for 90 deg turn, frame-rate independent)
local STEER_RATE = 14.0 -- heading blend rate across consecutive token hops
local TIGHT_STEER_DIST = 6.0 -- lock directly onto target inside 6 studs to prevent orbiting

local glide_char = nil
local glide_parts = {}
local glide_stepped_conn = nil
local glide_last_active = 0
local glide_yaw = nil
local glide_vx = 0
local glide_vz = 0

local function wrap_angle(a)
	return (a + math.pi) % (math.pi * 2) - math.pi
end

local function look_yaw(dx, dz)
	return math.atan2(-dx, -dz)
end

local function step_yaw(cur_yaw, target_yaw, rate, dt)
	local delta = wrap_angle(target_yaw - cur_yaw)
	if math.abs(delta) <= 0.005 then
		return target_yaw
	end
	local alpha = 1 - math.exp(-rate * dt)
	return wrap_angle(cur_yaw + delta * alpha)
end

local function should_auto_rotate()
	local uis = Services.UserInputService
	local mb_enum = if Enum then (Enum).MouseBehavior else nil
	if uis and mb_enum and uis.MouseBehavior == mb_enum.LockCenter then
		return false
	end
	local gyro = (State).Gyro
	if gyro and gyro.Parent and gyro.MaxTorque and gyro.MaxTorque.Y > 0 then
		return false
	end
	return true
end

local function wait_visual_step()
	local rs = RunService
	local sig = if rs then (rs.PreRender or rs.RenderStepped or rs.Heartbeat) else nil
	if sig and type(sig.Wait) == "function" then
		local raw_dt = sig:Wait()
		if type(raw_dt) == "number" and raw_dt > 0 then
			return math.clamp(raw_dt, 1 / 240, 0.1)
		end
	end
	return 1 / 60
end

local function set_noclip(character)
	local saved = {}
	if not character then
		return saved
	end
	pcall(function()
		for _, desc in character:GetDescendants() do
			if desc:IsA("BasePart") then
				saved[desc] = desc.CanCollide
				desc.CanCollide = false
			end
		end
	end)
	return saved
end

local function enforce_noclip(saved)
	pcall(function()
		for part in saved do
			if part and part.Parent and part.CanCollide then
				part.CanCollide = false
			end
		end
	end)
end

local function restore_noclip(saved)
	pcall(function()
		for part, prev in saved do
			if part and part.Parent then
				part.CanCollide = prev
			end
		end
	end)
end

local function zero_velocity(root)
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
end

local function ReleaseGlide()
	if glide_stepped_conn then
		pcall(function()
			glide_stepped_conn:Disconnect()
		end)
		glide_stepped_conn = nil
	end
	if next(glide_parts) ~= nil then
		restore_noclip(glide_parts)
		table.clear(glide_parts)
	end
	glide_char = nil
	glide_last_active = 0
	glide_yaw = nil
	glide_vx = 0
	glide_vz = 0
end

local function ensure_glide_noclip(character, root)
	glide_last_active = os.clock()
	if character and glide_char ~= character then
		ReleaseGlide()
		glide_char = character
		glide_parts = set_noclip(character)
		glide_last_active = os.clock()
	else
		enforce_noclip(glide_parts)
	end

	if not glide_stepped_conn then
		local stepped = (RunService).Stepped
		if stepped and type(stepped.Connect) == "function" then
			glide_stepped_conn = stepped:Connect(function()
				local hum = State.Humanoid
				if
					not State.Active
					or StateConfig["tween_enabled"] ~= true
					or StateConfig["tween_farm"] ~= true
					or not hum
					or Stopped(hum)
					or (os.clock() - glide_last_active) > GLIDE_IDLE_RELEASE
				then
					ReleaseGlide()
					return
				end
				enforce_noclip(glide_parts)
				if State.Root then
					zero_velocity(State.Root)
				end
			end)
		end
	end
	zero_velocity(root)
end

local function get_root_yaw(root)
	local cur_cf = (root).CFrame
	if cur_cf and typeof(cur_cf) == "CFrame" and type((CFrame).Angles) == "function" then
		local ok, _, ry = pcall(function()
			local _, y = cur_cf:ToOrientation()
			return nil, y
		end)
		if ok and type(ry) == "number" then
			return ry
		end
	end
	return nil
end

local function make_yaw_cf(pos, yaw)
	if yaw and type((CFrame).Angles) == "function" then
		return CFrame.new(pos) * (CFrame).Angles(0, yaw, 0)
	end
	return CFrame.new(pos)
end

local function make_goal_cf(root, target)
	return make_yaw_cf(target, get_root_yaw(root))
end

local function set_root_pos_yaw(root, pos, yaw)
	pcall(function()
		if typeof((root).CFrame) == "CFrame" then
			root.CFrame = make_yaw_cf(pos, yaw)
		else
			root.Position = pos
		end
	end)
end

local function resolve_glide_y(target_pos, player_y, lock_field_y)
	if lock_field_y == false then
		return target_pos.Y
	end
	local field_pos = State.FieldPosition
	if not field_pos then
		return target_pos.Y
	end
	local stand_y = field_pos.Y + 3.0
	local field_size = State.FieldSize
	local half_x = if field_size then field_size.X * 0.65 + 6 else 70
	local half_z = if field_size then field_size.Z * 0.65 + 6 else 70
	if
		math.abs(target_pos.X - field_pos.X) <= half_x
		and math.abs(target_pos.Z - field_pos.Z) <= half_z
		and math.abs(stand_y - player_y) <= 12
		and math.abs(target_pos.Y - stand_y) <= 10
	then
		-- Only dip gently if a target sits unusually far below the field surface (>3.5 studs)
		if target_pos.Y > 0 and (stand_y - target_pos.Y) > 3.5 then
			return target_pos.Y + 3.0
		end
		return stand_y
	end
	return target_pos.Y
end

local function GlideTo(
	target,
	speed,
	should_abort,
	dynamic_target,
	lock_field_y
)
	local character = State.Character
	local humanoid = State.Humanoid
	local root = State.Root

	if not root or not humanoid or Stopped(humanoid) or not State.Active or Context.Cancelled2 then
		return false
	end
	if StateConfig["tween_enabled"] ~= true or StateConfig["tween_farm"] ~= true then
		return false
	end
	if should_abort and should_abort() then
		return false
	end

	local raw_speed = if type(speed) == "number"
		then speed
		elseif type(StateConfig["tween_speed"]) == "number" then StateConfig["tween_speed"]
		else DEFAULT_TWEEN_SPEED
	local spd = math.clamp(raw_speed, MIN_TWEEN_SPEED, MAX_TWEEN_SPEED)
	local y_spd = math.max(24, spd * 0.6)

	local prev_active = glide_last_active
	ensure_glide_noclip(character, root)
	pcall(function()
		humanoid:Move(Vector3.zero, false)
	end)

	if prev_active == 0 or (os.clock() - prev_active) > GLIDE_IDLE_RELEASE then
		glide_yaw = get_root_yaw(root)
		glide_vx = 0
		glide_vz = 0
	end

	local cur_target = if dynamic_target then (dynamic_target() or target) else target
	local start_pos = root.Position
	local init_dist = (start_pos - cur_target).Magnitude
	local deadline = os.clock() + math.clamp(init_dist / spd + 1.5, 1.5, 15)

	while os.clock() < deadline do
		if
			Stopped(humanoid)
			or not State.Active
			or Context.Cancelled2
			or StateConfig["tween_enabled"] ~= true
			or StateConfig["tween_farm"] ~= true
			or (should_abort ~= nil and should_abort())
		then
			return false
		end

		if dynamic_target then
			local updated = dynamic_target()
			if updated then
				cur_target = updated
			end
		end

		glide_last_active = os.clock()
		local pos = root.Position
		local goal_y = resolve_glide_y(cur_target, pos.Y, lock_field_y)
		local dx = cur_target.X - pos.X
		local dz = cur_target.Z - pos.Z
		local dy = goal_y - pos.Y
		local dist_xz = math.sqrt(dx * dx + dz * dz)

		if dist_xz <= FIELD_SKIP_RADIUS and math.abs(dy) <= 0.5 then
			set_root_pos_yaw(root, Vector3.new(cur_target.X, goal_y, cur_target.Z), glide_yaw)
			zero_velocity(root)
			return true
		end

		local dt = wait_visual_step()

		local cur_pos = root.Position
		local cur_goal_y = resolve_glide_y(cur_target, cur_pos.Y, lock_field_y)
		local cdx = cur_target.X - cur_pos.X
		local cdz = cur_target.Z - cur_pos.Z
		local cdy = cur_goal_y - cur_pos.Y
		local cdist_xz = math.sqrt(cdx * cdx + cdz * cdz)

		local nx, nz = cur_target.X, cur_target.Z
		local move_x, move_z = cdx, cdz
		local step_xz = spd * dt
		if cdist_xz > step_xz and cdist_xz > 1e-4 then
			local ux, uz = cdx / cdist_xz, cdz / cdist_xz
			if glide_vx == 0 and glide_vz == 0 then
				glide_vx, glide_vz = ux, uz
			else
				local steer_alpha = if cdist_xz <= TIGHT_STEER_DIST then 1 else 1 - math.exp(-STEER_RATE * dt)
				local bx = glide_vx + (ux - glide_vx) * steer_alpha
				local bz = glide_vz + (uz - glide_vz) * steer_alpha
				local blen = math.sqrt(bx * bx + bz * bz)
				if blen > 1e-4 then
					glide_vx, glide_vz = bx / blen, bz / blen
				else
					glide_vx, glide_vz = ux, uz
				end
			end
			move_x, move_z = glide_vx, glide_vz
			nx = cur_pos.X + move_x * step_xz
			nz = cur_pos.Z + move_z * step_xz
		elseif cdist_xz > 1e-4 then
			glide_vx, glide_vz = cdx / cdist_xz, cdz / cdist_xz
		end

		local ny = cur_goal_y
		local step_y = y_spd * dt
		if math.abs(cdy) > step_y then
			ny = cur_pos.Y + (if cdy > 0 then step_y else -step_y)
		end

		if should_auto_rotate() and (move_x * move_x + move_z * move_z) > 1e-6 then
			local desired_yaw = look_yaw(move_x, move_z)
			local base_yaw = glide_yaw or get_root_yaw(root) or desired_yaw
			glide_yaw = step_yaw(base_yaw, desired_yaw, TURN_RATE, dt)
		else
			glide_yaw = get_root_yaw(root) or glide_yaw
		end

		set_root_pos_yaw(root, Vector3.new(nx, ny, nz), glide_yaw)
		zero_velocity(root)
	end

	local final_pos = root.Position
	local fdx = cur_target.X - final_pos.X
	local fdz = cur_target.Z - final_pos.Z
	return (fdx * fdx + fdz * fdz) <= (FIELD_ARRIVAL_RADIUS * FIELD_ARRIVAL_RADIUS)
end

local function TweenTo(
	target,
	speed,
	force,
	in_field,
	should_abort
)
	local character = State.Character
	local humanoid = State.Humanoid
	local root = State.Root

	if not root or not humanoid or Stopped(humanoid) or not State.Active then
		return false
	end
	if in_field and Context.Cancelled2 then
		return false
	end
	if should_abort and should_abort() then
		return false
	end

	local distance = (root.Position - target).Magnitude
	local skip_r = if in_field then FIELD_SKIP_RADIUS else SKIP_RADIUS
	if distance <= skip_r then
		zero_velocity(root)
		return true
	end

	local raw_speed = if type(speed) == "number"
		then speed
		elseif type(StateConfig["tween_speed"]) == "number" then StateConfig["tween_speed"]
		else DEFAULT_TWEEN_SPEED
	local spd = math.clamp(raw_speed, MIN_TWEEN_SPEED, MAX_TWEEN_SPEED)
	local min_dur = if in_field then 0.02 else 0.05
	local max_dur = if in_field then 15 else 30
	local duration = math.clamp(distance / spd, min_dur, max_dur)

	local saved_collide = set_noclip(character)
	pcall(function()
		humanoid:Move(Vector3.zero, false)
	end)
	zero_velocity(root)

	local rdx = target.X - root.Position.X
	local rdz = target.Z - root.Position.Z
	local goal_yaw = if should_auto_rotate() and (rdx * rdx + rdz * rdz) > 1
		then look_yaw(rdx, rdz)
		else get_root_yaw(root)
	local goal_cf = make_yaw_cf(target, goal_yaw)
	local info = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	local tween = TweenService:Create(root, info, { CFrame = goal_cf })

	local finished = false
	local completed_conn = tween.Completed:Connect(function()
		finished = true
	end)

	local stepped_conn = nil
	local stepped = (RunService).Stepped
	if stepped and type(stepped.Connect) == "function" then
		stepped_conn = stepped:Connect(function()
			enforce_noclip(saved_collide)
			zero_velocity(root)
		end)
	end

	tween:Play()

	local deadline = os.clock() + duration + 1.5
	local aborted = false

	while not finished and os.clock() < deadline do
		if
			Stopped(humanoid)
			or not State.Active
			or (not force and StateConfig["tween_enabled"] ~= true)
			or (in_field and (Context.Cancelled2 or StateConfig["tween_farm"] ~= true))
			or (should_abort ~= nil and should_abort())
		then
			aborted = true
			break
		end
		zero_velocity(root)
		Heartbeat:Wait()
	end

	if not finished then
		pcall(function()
			tween:Cancel()
		end)
	end
	if completed_conn then
		pcall(function()
			completed_conn:Disconnect()
		end)
	end
	if stepped_conn then
		pcall(function()
			stepped_conn:Disconnect()
		end)
	end

	if finished and not aborted and not Stopped(humanoid) then
		pcall(function()
			root.CFrame = goal_cf
		end)
	end

	zero_velocity(root)
	restore_noclip(saved_collide)

	if aborted or Stopped(humanoid) then
		return false
	end

	local arrival_r = if in_field then FIELD_ARRIVAL_RADIUS else ARRIVAL_RADIUS
	return (root.Position - target).Magnitude <= arrival_r
end

local function HoldAt(
	target,
	max_duration,
	is_done,
	in_field,
	exact_fallback
)
	local humanoid = State.Humanoid
	local root = State.Root
	if not root or not humanoid or Stopped(humanoid) or not State.Active then
		return false
	end
	if is_done() then
		return true
	end

	local hold_yaw = if in_field and glide_yaw ~= nil then glide_yaw else get_root_yaw(root)
	local goal_cf = make_yaw_cf(target, hold_yaw)
	local shifted = false
	local start = os.clock()
	local mid = start + max_duration * 0.5
	local deadline = start + max_duration

	if in_field then
		ensure_glide_noclip(State.Character, root)
	end

	pcall(function()
		humanoid:Move(Vector3.zero, false)
	end)

	while os.clock() < deadline do
		if is_done() then
			return true
		end
		if
			Stopped(humanoid)
			or not State.Active
			or (in_field and (Context.Cancelled2 or StateConfig["tween_farm"] ~= true))
		then
			return false
		end

		if in_field then
			glide_last_active = os.clock()
		end

		if not shifted and exact_fallback and os.clock() >= mid then
			shifted = true
			if (root.Position - exact_fallback).Magnitude > 1.0 then
				goal_cf = make_yaw_cf(exact_fallback, hold_yaw)
			end
		end

		pcall(function()
			if typeof((root).CFrame) == "CFrame" then
				root.CFrame = goal_cf
			end
		end)
		zero_velocity(root)
		wait_visual_step()
	end

	return is_done()
end

return {
	TweenTo = TweenTo,
	GlideTo = GlideTo,
	HoldAt = HoldAt,
	ReleaseGlide = ReleaseGlide,
	WrapAngle = wrap_angle,
	LookYaw = look_yaw,
	StepYaw = step_yaw,
	ShouldAutoRotate = should_auto_rotate,
	WaitVisualStep = wait_visual_step,
}
end

__ATLAS_MODS["@s/movement/walk"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Services = __ATLAS_REQUIRE("@s/services")
local UserInputService = Services.UserInputService
local Heartbeat = Services.RunService.Heartbeat
local PreRender = Services.RunService.PreRender

local Kinematics = __ATLAS_REQUIRE("@s/movement/pathfinding/kinematics")

local STUCK_WINDOW = 0.35

local function InAir(character, humanoid)
	if humanoid.Jump then
		return true
	end

	local state = if type(humanoid.GetState) == "function" then humanoid:GetState() else nil
	return state == Enum.HumanoidStateType.Freefall
		or state == Enum.HumanoidStateType.Landed
		or (character ~= nil and character:FindFirstChild("Glider") ~= nil)
end

local function HorizontalDistanceSquared(from, to)
	local dx, dz = to.X - from.X, to.Z - from.Z
	return dx * dx + dz * dz
end

local function Stopped(humanoid)
	return humanoid.Health == 0 or Context.Cancelled == true
end

local function Jump()
	local disabled = {}
	if type(getconnections) == "function" and UserInputService then
		for _, v in getconnections(UserInputService.JumpRequest) do
			if v and type(v.Disable) == "function" and type(v.Enable) == "function" then
				table.insert(disabled, v)
				v:Disable()
			end
		end
	end

	-- stylua: ignore start
	if State.Humanoid then State.Humanoid.Jump = true end
	for _, v in disabled do v:Enable() end
end

local function WaitUntilLanded(character, humanoid)
	local end_time = os.clock() + 4

	while not Stopped(humanoid) and os.clock() < end_time do
		if not InAir(character, humanoid) then
			return true
		end

		Heartbeat:Wait()
	end

	return false
end

local function MoveTowardFor(
	humanoid,
	root,
	target,
	duration,
	radius
)
	local x, z = target.X, target.Z
	local base_r = radius or 4
	local last_ws = -1
	local eff_r_sq = base_r * base_r

	while not Stopped(humanoid) do
		local pos = root.Position
		local dx, dz = x - pos.X, z - pos.Z
		local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		if ws ~= last_ws then
			last_ws = ws
			local eff_r = base_r + math.clamp((ws - 40) * 0.05, 0, 2.5)
			eff_r_sq = eff_r * eff_r
		end

		local dist_sq = dx * dx + dz * dz
		if dist_sq < eff_r_sq or duration <= 0 then
			return true
		end

		if dist_sq > 0 then
			local inv = 1 / math.sqrt(dist_sq)
			humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
		else
			humanoid:Move(Vector3.zero, false)
		end
		duration -= PreRender:Wait()
	end

	return false
end

local function WalkTo(
	humanoid,
	root,
	target,
	radius,
	spatial,
	next_target,
	route_start_y,
	farm_path,
	precision
)
	local bounded = not route_start_y and not farm_path
	local x, y, z = target.X, target.Y, target.Z
	local start_pos = root.Position
	local init_dx, init_dz = x - start_pos.X, z - start_pos.Z
	local init_dist = math.sqrt(init_dx * init_dx + init_dz * init_dz)
	local turn_cos = if next_target then Kinematics.TurnCosine(start_pos, target, next_target) else nil
	local is_precise = precision == true or next_target == nil or spatial == true
	local check_drop = next_target ~= nil and route_start_y ~= nil
	local next_x = if next_target then next_target.X else 0
	local next_z = if next_target then next_target.Z else 0
	local check_overshoot = next_target ~= nil and not is_precise and turn_cos ~= nil and turn_cos > 0.1
	local min_edge_time = if bounded then 4.0 else 6.0

	local elapsed = 0
	local win_dt = 0
	local win_start_dist = init_dist
	local hopped = false
	local min_ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
	local last_ws = min_ws
	local eff_r = Kinematics.ArrivalRadius(radius, min_ws, turn_cos, is_precise)
	local eff_r_sq = eff_r * eff_r
	local max_time = if not farm_path then Kinematics.EdgeTimeout(init_dist, min_ws, min_edge_time, 22.0) else math.huge
	local pos = start_pos

	while not Stopped(humanoid) and not (farm_path and Context.Cancelled2) do
		local dx, dz = x - pos.X, z - pos.Z
		local dy = if spatial then y - pos.Y else 0
		local horizontal = dx * dx + dz * dz
		local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		if ws ~= last_ws then
			last_ws = ws
			eff_r = Kinematics.ArrivalRadius(radius, ws, turn_cos, is_precise)
			eff_r_sq = eff_r * eff_r
			if ws < min_ws then
				min_ws = ws
				if not farm_path then
					max_time = Kinematics.EdgeTimeout(init_dist, min_ws, min_edge_time, 22.0)
				end
			end
		end

		if horizontal + dy * dy < eff_r_sq then
			return true
		end

		if check_drop and route_start_y and route_start_y > pos.Y + 2 then
			local ndx, ndz = next_x - pos.X, next_z - pos.Z
			if horizontal > ndx * ndx + ndz * ndz then
				return true
			end
		end

		if check_overshoot then
			if Kinematics.HasOvershot(start_pos, target, pos, eff_r * 1.5) then
				return true
			end
		end

		if (not farm_path and elapsed >= max_time) or horizontal == 0 then
			break
		end

		local inv = 1 / math.sqrt(horizontal)
		humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
		local dt = PreRender:Wait()
		elapsed += dt

		pos = root.Position
		if elapsed > 0.2 then
			win_dt += dt
			if win_dt >= STUCK_WINDOW then
				local cdx, cdz = x - pos.X, z - pos.Z
				local cur_dist = math.sqrt(cdx * cdx + cdz * cdz)
				local progress = win_start_dist - cur_dist
				local expected = math.max(1.5, ws * 0.12) * win_dt
				if progress < expected then
					local in_air = InAir(State.Character, humanoid)
					if not hopped and not farm_path and not in_air then
						hopped = true
						Jump()
						win_dt = 0
						win_start_dist = cur_dist
					elseif not in_air or win_dt >= 1.2 then
						break
					end
				else
					hopped = false
					win_dt = 0
					win_start_dist = cur_dist
				end
			end
		else
			local cdx, cdz = x - pos.X, z - pos.Z
			win_start_dist = math.sqrt(cdx * cdx + cdz * cdz)
			win_dt = 0
		end
	end

	return false
end

return {
	InAir = InAir,
	HorizontalDistanceSquared = HorizontalDistanceSquared,
	Stopped = Stopped,
	Jump = Jump,
	WaitUntilLanded = WaitUntilLanded,

	MoveTowardFor = MoveTowardFor,
	WalkTo = WalkTo,
}
end

__ATLAS_MODS["@s/remotes"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Services = __ATLAS_REQUIRE("@s/services")
local SecureCall = __ATLAS_REQUIRE("@s/remotes/secure_call")

local ReplicatedStorage = Services.ReplicatedStorage
local Activatables = ReplicatedStorage.Activatables

local Events = ReplicatedStorage.Events
local ClientCall = require(Events).ClientCall

local ClientStatCache = require(ReplicatedStorage.ClientStatCache)
local StatTools2 = require(ReplicatedStorage.StatTools)

local BuffTile = require(ReplicatedStorage.Gui.TileDisplay.BuffTile)
local ClientMonsterTools = require(ReplicatedStorage.ClientMonsterTools)
local LocalPlanters = require(ReplicatedStorage.LocalPlanters).CheckForNearbyHarvestablePlanters
local IsBeesmas = Services.ReplicatedFirst.IsBeesmas.Value

local CameraTools = require(ReplicatedStorage.CameraTools)
local LocalFlyingEntity = require(ReplicatedStorage.LocalFlyingEntity).new

local Quests = require(ReplicatedStorage.Quests)

local HealthIssues = {}

local function record_issue(msg)
	table.insert(HealthIssues, msg)
end

local function safe_upvalue(fn, idx, label)
	if type(fn) ~= "function" or type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
		record_issue(`{label}: upvalue source unavailable`)
		return {}
	end
	local ok, val = pcall(debug.getupvalue, fn, idx)
	if ok and type(val) == "table" then
		return val
	end
	record_issue(`{label}: upvalue #{idx} missing or shifted (game update?)`)
	return {}
end

local activatables_fns = {
	Hives = require(Activatables.Hives),
	NPCs = require(Activatables.NPCs),
	Shops = require(Activatables.Shops),
	Toys = require(Activatables.Toys),
}

local Button = function(kind, text, ...)
	local action = if text then "ButtonText" else "ButtonEffect"
	return SecureCall(activatables_fns[kind][action], Activatables, ...)
end

local function Cache()
	local ok, val = pcall(debug.getupvalue, ClientStatCache.Get, 1)
	if ok and type(val) == "table" then
		return val
	end
	return SecureCall(ClientStatCache.Get, ReplicatedStorage.ClientStatCache, ClientStatCache)
end

local StatTools = setmetatable({}, {
	__index = function(_, name)
		return function(data, ...)
			local fn = (StatTools2)[name]
			return SecureCall(fn, ReplicatedStorage.ClientStatCache, data or Cache(), ...)
		end
	end,
})

local Event = setmetatable({}, {
	__index = function(_, name)
		return function(...)
			return SecureCall(ClientCall, ReplicatedStorage.ClientStatTools, name, ...)
		end
	end,
})

local buffs_cache = nil
local buffs_permanent_cache = nil

local function resolve_buff_tables()
	if not buffs_cache then
		local ok1, u1 = pcall(debug.getupvalue, BuffTile.GetBuffTile, 1)
		if ok1 and type(u1) == "table" and type(u1.TilesByTag) == "table" then
			buffs_cache = u1.TilesByTag
		end
	end
	if not buffs_permanent_cache then
		local ok2, u2 = pcall(debug.getupvalue, BuffTile.GetBuffTile, 2)
		if ok2 and type(u2) == "table" and type(u2.TilesByTag) == "table" then
			buffs_permanent_cache = u2.TilesByTag
		end
	end
	return buffs_cache, buffs_permanent_cache
end

local function GetBuffTile(name, permanent)
	local regular, perm = resolve_buff_tables()
	if permanent then
		if perm and perm[name] then
			return perm[name]
		end
	elseif regular and regular[name] then
		return regular[name]
	end
	-- Public API fallback if upvalue indices shift in a future BSS update
	if type(BuffTile.GetBuffTile) == "function" then
		local ok, tile = pcall(BuffTile.GetBuffTile, name)
		if ok and tile then
			return tile
		end
	end
	return nil
end

local function GetBuffInfo(name, permanent)
	local tile = GetBuffTile(name, permanent)
	if tile then
		return tile.TimerStart, tile.Combo
	end
	return nil, nil
end

local function IsPlayerFrozen()
	return CameraTools.PlayerFrozen
end

local function GetMobCooldown(mob)
	local ok, cooldown = pcall(
		SecureCall,
		ClientMonsterTools.GetSpawnerCooldown,
		ReplicatedStorage.ClientScripts.Listeners.MonsterListener,
		mob
	)

	if not ok or type(cooldown) ~= "number" then
		return nil
	end

	local last = Cache().MonsterTimes[mob]
	if type(last) ~= "number" then
		return 0
	end

	local remaining = cooldown - (workspace:GetServerTimeNow() - last)
	return if remaining > 0 then remaining else 0
end

local function IsMobReady(mob)
	local remaining = GetMobCooldown(mob)
	return remaining ~= nil and remaining <= 0
end

local function QuestProgress(
	tasks,
	data,
	start_values,
	name
)
	return SecureCall(
		Quests.GetProgression,
		ReplicatedStorage.Quests,
		Quests.GetProgression,
		tasks,
		data,
		start_values,
		name
	)
end

local function CreateLocalFlyingEntity(
	id,
	pos,
	facing,
	data
)
	return SecureCall(LocalFlyingEntity, ReplicatedStorage.LocalFlyingEntity, id, pos, facing, data)
end

local function IsHiveViewActive()
	if not ReplicatedStorage or type(ReplicatedStorage.FindFirstChild) ~= "function" then
		return false
	end
	local ok, found = pcall(ReplicatedStorage.FindFirstChild, ReplicatedStorage, "HiveView")
	return ok and found ~= nil
end

local EXPECTED_FOLDERS = { "FlowerZones", "Toys", "MonsterSpawners", "Honeycombs" }
local EXPECTED_TOYS = { "Wealth Clock", "Sprout Summoner", "Field Booster" }
local EXPECTED_SPAWNERS = { "Commando Chick", "CoconutCrab", "TunnelBear", "King Beetle Cave", "StumpSnail" }

local function CheckCompatibility()
	local issues = table.clone(HealthIssues)

	local regular, perm = resolve_buff_tables()
	if not regular and not perm then
		table.insert(issues, "BuffTile.GetBuffTile upvalues not yet mounted (using public fallback)")
	end

	for _, folder_name in EXPECTED_FOLDERS do
		if not workspace:FindFirstChild(folder_name) then
			table.insert(issues, `workspace.{folder_name} not found (game layout changed?)`)
		end
	end

	local toys_folder = workspace:FindFirstChild("Toys")
	if toys_folder then
		for _, toy_name in EXPECTED_TOYS do
			if not toys_folder:FindFirstChild(toy_name) then
				table.insert(issues, `workspace.Toys['{toy_name}'] missing (toy renamed?)`)
			end
		end
	end

	local spawners = workspace:FindFirstChild("MonsterSpawners")
	if spawners then
		for _, mob_name in EXPECTED_SPAWNERS do
			if not spawners:FindFirstChild(mob_name) then
				table.insert(issues, `workspace.MonsterSpawners['{mob_name}'] missing (spawner renamed?)`)
			end
		end
	end

	return issues
end

return {
	SecureCall = SecureCall,
	IsBeesmas = IsBeesmas,
	Events = Events,

	Button = Button,
	Cache = Cache,
	StatTools = StatTools,
	Event = Event,

	GetBuffInfo = GetBuffInfo,
	GetBuffTile = GetBuffTile,

	IsPlayerFrozen = IsPlayerFrozen,
	GetMobCooldown = GetMobCooldown,
	IsMobReady = IsMobReady,

	HealthIssues = HealthIssues,
	CheckCompatibility = CheckCompatibility,
	IsHiveViewActive = IsHiveViewActive,

	--for rbc mobs
	LocalAnimation = ReplicatedStorage.LocalAnimation,
	CreateLocalFlyingEntity = CreateLocalFlyingEntity,
	FlyingEntitiesByID = safe_upvalue(LocalFlyingEntity, 1, "LocalFlyingEntity.new"),

	--for planters upvalue
	LocalPlanters = LocalPlanters,

	--for autodig
	ClickManager = ReplicatedStorage.ClickManager,
	LocalCollect = require(ReplicatedStorage.Collectors.LocalCollect),

	--for .PlayerFrozen and .DisablePlayerMovement()
	CameraTools = require(ReplicatedStorage.CameraTools),

	--for getting scene upvalue
	CameraCutScenes = require(ReplicatedStorage.CameraTools.CameraCutScenes).ZoomDisplay,

	--for getting game upvalue
	MemoryMatchManager = require(ReplicatedStorage.MemoryMatchManager).SetActiveGame,
	MemoryMatchGameTypes = require(ReplicatedStorage.MemoryMatchGameTypes),

	--for stickers
	StickerTypes = safe_upvalue(require(ReplicatedStorage.Stickers.StickerTypes).GetTypes, 1, "StickerTypes.GetTypes"),

	--for quests
	Collectors = safe_upvalue(require(ReplicatedStorage.Collectors).SyncStats, 1, "Collectors.SyncStats"),
	NPCData = safe_upvalue(require(ReplicatedStorage.NPCs).Get, 1, "NPCs.Get"),
	QuestData = safe_upvalue(Quests.Get, 1, "Quests.Get"),
	QuestProgress = QuestProgress,
}
end

__ATLAS_MODS["@s/remotes/diagnostics"] = function()
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local State = __ATLAS_REQUIRE("@s/state")
local Title = __ATLAS_REQUIRE("@s/build_title")

local Player = Services.LocalPlayer


















local EXPECTED_FOLDERS = { "FlowerZones", "Toys", "MonsterSpawners", "Honeycombs", "NPCs" }
local BOSS_SPAWNERS = { "Commando Chick", "CoconutCrab", "TunnelBear", "King Beetle Cave", "StumpSnail" }

local last_report = nil

local function count_keys(t)
	if type(t) ~= "table" then
		return 0
	end
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function has_identity_api()
	local get_id = getthreadidentity or getidentity or (type(syn) == "table" and syn.get_thread_identity)
	local set_id = setthreadidentity or setidentity or (type(syn) == "table" and syn.set_thread_identity)
	return type(get_id) == "function" and type(set_id) == "function"
end

local function Run()
	local results = {}

	local function add(name, status, detail)
		table.insert(results, { Name = name, Status = status, Detail = detail })
	end

	-- 1. ClientStatCache
	local cache_ok, cache = pcall(Remotes.Cache)
	if cache_ok and type(cache) == "table" then
		local missing_keys = {}
		for _, k in { "ToyTimes", "MonsterTimes", "Eggs", "Quests", "Honeycomb", "Stickers" } do
			if type((cache)[k]) ~= "table" then
				table.insert(missing_keys, k)
			end
		end
		if #missing_keys == 0 then
			add("ClientStatCache", "PASS", "All expected stat tables present")
		else
			add("ClientStatCache", "WARN", `Missing keys: {table.concat(missing_keys, ", ")}`)
		end
	else
		add("ClientStatCache", "FAIL", `Cache() error: {tostring(cache)}`)
	end

	-- 2. BuffTile
	local buff_ok = pcall(Remotes.GetBuffTile, "Comforting Nectar")
	if buff_ok then
		add("BuffTile", "PASS", "GetBuffTile / GetBuffInfo callable")
	else
		add("BuffTile", "FAIL", "GetBuffTile threw error")
	end

	-- 3. Activatables.Toys dry-check (ButtonText only — non-destructive)
	local toys_folder = if workspace then workspace:FindFirstChild("Toys") else nil
	local wc = if toys_folder then toys_folder:FindFirstChild("Wealth Clock") else nil
	if wc then
		local btn_ok, btn_text = pcall(Remotes.Button, "Toys", true, Player, wc)
		if btn_ok and type(btn_text) == "string" then
			add("Activatables.Toys", "PASS", `ButtonText ok ("{btn_text:sub(1, 36)}")`)
		else
			add("Activatables.Toys", "FAIL", `ButtonText failed: {tostring(btn_text)}`)
		end
	else
		add("Activatables.Toys", "WARN", "workspace.Toys['Wealth Clock'] not found")
	end

	-- 4. LocalPlanters upvalue
	if type(debug) == "table" and type(debug.getupvalue) == "function" and type(Remotes.LocalPlanters) == "function" then
		local lp_ok, lp_val = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
		if lp_ok and type(lp_val) == "table" then
			add("LocalPlanters", "PASS", `Upvalue #1 ok ({#lp_val} active planter(s))`)
		else
			add("LocalPlanters", "FAIL", "LocalPlanters upvalue #1 missing or shifted")
		end
	else
		add("LocalPlanters", "WARN", "debug.getupvalue or LocalPlanters unavailable")
	end

	-- 5. Boss spawner cooldowns
	local boss_ok_count = 0
	local boss_missing = {}
	for _, spawner in BOSS_SPAWNERS do
		local ok_cd, cd = pcall(Remotes.GetMobCooldown, spawner)
		if ok_cd and type(cd) == "number" then
			boss_ok_count += 1
		else
			table.insert(boss_missing, spawner)
		end
	end
	if boss_ok_count == #BOSS_SPAWNERS then
		add("Boss Spawners", "PASS", `{boss_ok_count}/{#BOSS_SPAWNERS} cooldowns readable`)
	elseif boss_ok_count > 0 then
		add("Boss Spawners", "WARN", `Missing: {table.concat(boss_missing, ", ")}`)
	else
		add("Boss Spawners", "FAIL", "Unable to read any boss spawner cooldown")
	end

	-- 6. Workspace folders
	local missing_folders = {}
	if workspace then
		for _, fname in EXPECTED_FOLDERS do
			if not workspace:FindFirstChild(fname) then
				table.insert(missing_folders, fname)
			end
		end
	end
	if #missing_folders == 0 then
		add("Workspace Layout", "PASS", `{#EXPECTED_FOLDERS}/{#EXPECTED_FOLDERS} core folders present`)
	else
		add("Workspace Layout", "FAIL", `Missing workspace folders: {table.concat(missing_folders, ", ")}`)
	end

	-- 7. BSS GUI Hierarchy
	local pgui_ok, has_sg, detail_str = pcall(function()
		local sg = Player.PlayerGui:FindFirstChild("ScreenGui")
		if not sg then
			return false, "PlayerGui.ScreenGui missing"
		end
		local npc = sg:FindFirstChild("NPC")
		local mg = sg:FindFirstChild("MinigameLayer")
		if not npc or not mg then
			return false, `Missing: {if not npc then "NPC " else ""}{if not mg then "MinigameLayer" else ""}`
		end
		return true, "ScreenGui.NPC + MinigameLayer present"
	end)
	if pgui_ok and has_sg then
		add("BSS GUI Paths", "PASS", tostring(detail_str))
	else
		add("BSS GUI Paths", "WARN", tostring(detail_str or has_sg))
	end

	-- 8. Static game data tables
	local q_n = count_keys(Remotes.QuestData)
	local npc_n = count_keys(Remotes.NPCData)
	local col_n = count_keys(Remotes.Collectors)
	local st_n = count_keys(Remotes.StickerTypes)
	if q_n > 0 and npc_n > 0 and col_n > 0 then
		add("Game Data Tables", "PASS", `Quests={q_n}, NPCs={npc_n}, Collectors={col_n}, Stickers={st_n}`)
	else
		add("Game Data Tables", "WARN", `Low/empty table(s): Quests={q_n}, NPCs={npc_n}, Collectors={col_n}, Stickers={st_n}`)
	end

	-- 9. Executor APIs
	local missing_apis = {}
	if type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
		table.insert(missing_apis, "debug.getupvalue")
	end
	if type(getconnections) ~= "function" then
		table.insert(missing_apis, "getconnections")
	end
	if type(hookfunction) ~= "function" then
		table.insert(missing_apis, "hookfunction")
	end
	if type(getrenv) ~= "function" then
		table.insert(missing_apis, "getrenv")
	end
	if not has_identity_api() then
		table.insert(missing_apis, "threadidentity")
	end
	if #missing_apis == 0 then
		add("Executor APIs", "PASS", "All required Level-8 APIs available")
	else
		add("Executor APIs", "FAIL", `Missing: {table.concat(missing_apis, ", ")}`)
	end

	-- 10. Filesystem
	if type(isfolder) == "function" and type(isfile) == "function" and type(writefile) == "function" then
		local ok_f, has_f = pcall(isfolder, "atlas")
		if ok_f and has_f then
			add("Filesystem", "PASS", "atlas/ config folder accessible")
		else
			add("Filesystem", "WARN", "atlas/ folder not created yet")
		end
	else
		add("Filesystem", "WARN", "File APIs unavailable (configs won't persist)")
	end

	-- 11. BSS HiveView anti-cheat detection (Tween / WalkSpeed risk)
	local hive_view_active = false
	if type(Remotes.IsHiveViewActive) == "function" then
		local hv_ok, hv_val = pcall(Remotes.IsHiveViewActive)
		hive_view_active = hv_ok and hv_val == true
	else
		local rs = Services.ReplicatedStorage
		if rs and type(rs.FindFirstChild) == "function" then
			local hv_ok, hv_obj = pcall(rs.FindFirstChild, rs, "HiveView")
			hive_view_active = hv_ok and hv_obj ~= nil
		end
	end
	if hive_view_active then
		add(
			"HiveView Anti-Cheat",
			"WARN",
			"ReplicatedStorage.HiveView detected — avoid Tween & Custom WalkSpeed (use walk-only A*)"
		)
	else
		add("HiveView Anti-Cheat", "PASS", "ReplicatedStorage.HiveView absent (legacy movement checks)")
	end

	-- 12. Extended BSS Modules (Badges, Amulets, Wind Shrine, Condenser, Hive, Shops, RBC, Puffshrooms)
	local rs_ext = Services.ReplicatedStorage
	local ext_targets = {
		{ "Badges" },
		{ "LocalNectarCondenser" },
		{ "HoneycombTools" },
		{ "LocalPuffshrooms" },
		{ "Gui", "RewardsPopUp" },
		{ "Gui", "WindShrineGui" },
		{ "Gui", "RoboBearGui" },
		{ "ShopTools", "CyclingShopTools" },
	}
	local ext_found = 0
	local ext_missing = {}
	for _, chain in ext_targets do
		local cur = rs_ext
		for _, seg in chain do
			if cur and type(cur.FindFirstChild) == "function" then
				cur = cur:FindFirstChild(seg)
			elseif type(cur) == "table" then
				cur = cur[seg]
			else
				cur = nil
			end
		end
		if cur ~= nil then
			ext_found += 1
		else
			table.insert(ext_missing, table.concat(chain, "."))
		end
	end
	if ext_found == #ext_targets then
		add("Extended BSS Modules", "PASS", `{ext_found}/{#ext_targets} extended modules present`)
	else
		add("Extended BSS Modules", "WARN", `Missing: {table.concat(ext_missing, ", ")}`)
	end

	-- 13. Live Schema Contracts (Honeycomb x/y, ServerOfferReward, StickerStack, RBCUpgrades, Star Generator)
	local contract_issues = {}
	local evs = Remotes.Events
	local has_offer = if evs and type(evs.FindFirstChild) == "function"
		then evs:FindFirstChild("ServerOfferReward") ~= nil
		elseif type(evs) == "table" then (evs).ServerOfferReward ~= nil
		else false
	if not has_offer then
		table.insert(contract_issues, "Events.ServerOfferReward")
	end
	local star_gen = if toys_folder then toys_folder:FindFirstChild("Supreme Star Amulet Generator") else nil
	if not star_gen then
		table.insert(contract_issues, "Toys['Supreme Star Amulet Generator']")
	end
	local ss_obj = if rs_ext and type(rs_ext.FindFirstChild) == "function"
		then rs_ext:FindFirstChild("StickerStack")
		elseif type(rs_ext) == "table" then (rs_ext).StickerStack
		else nil
	if not ss_obj then
		table.insert(contract_issues, "ReplicatedStorage.StickerStack")
	end
	local rbc_upg_obj = if rs_ext and type(rs_ext.FindFirstChild) == "function"
		then rs_ext:FindFirstChild("RBCUpgrades")
		elseif type(rs_ext) == "table" then (rs_ext).RBCUpgrades
		else nil
	if not rbc_upg_obj then
		table.insert(contract_issues, "ReplicatedStorage.RBCUpgrades")
	end
	if #contract_issues == 0 then
		add("Live Schema Contracts", "PASS", "ServerOfferReward, Star Gen, StickerStack & RBCUpgrades present")
	else
		add("Live Schema Contracts", "WARN", `Missing: {table.concat(contract_issues, ", ")}`)
	end

	local passed, warned, failed = 0, 0, 0
	local lines = { `=== {Title} BSS Self-Test ===` }
	for _, r in results do
		if r.Status == "PASS" then
			passed += 1
		elseif r.Status == "WARN" then
			warned += 1
		else
			failed += 1
		end
		local line = `[{r.Status}] {r.Name}: {r.Detail}`
		table.insert(lines, line)
		if State.Console then
			if r.Status == "PASS" then
				State.Console.Log(line)
			elseif r.Status == "WARN" then
				State.Console.Warn(line)
			else
				State.Console.Error(line)
			end
		end
	end

	if type(Remotes.HealthIssues) == "table" and #Remotes.HealthIssues > 0 then
		table.insert(lines, `Boot Issues ({#Remotes.HealthIssues}): {table.concat(Remotes.HealthIssues, "; ")}`)
	end
	table.insert(lines, `Summary: {passed}/{#results} PASS | {warned} WARN | {failed} FAIL`)

	local report = {
		Results = results,
		Passed = passed,
		Warned = warned,
		Failed = failed,
		Total = #results,
		Text = table.concat(lines, "\n"),
	}
	last_report = report
	return report
end

local function GetLastReport()
	return last_report
end

return {
	Run = Run,
	GetLastReport = GetLastReport,
}
end

__ATLAS_MODS["@s/remotes/secure_call"] = function()
--!nocheck
--dont ask me to explain this, I don't know how it works and don't have time to learn, credits go to semtex: https://v3rmillion.net/threads/release-secure_call.29648/
--also deepseek changed it because it hung at args = table.pack(coroutine.yield(unpack(result, 2, result.n)))

local LAYERS = 2
local lines = {
	"return function(__renv, __func, ...)",
	"\tsetfenv(0, __renv)",
	`\tlocal function l{LAYERS}(...) return __func(...) end`,
}
for count = LAYERS - 1, 1, -1 do
	lines[#lines + 1] = `\tlocal function l{count}(...) return l{count + 1}(...) end`
end
lines[#lines + 1] = "\treturn l1(...)"
lines[#lines + 1] = "end"

local TEMPLATE = table.concat(lines, "\n")
local cache = setmetatable({}, { __mode = "k" })

local function buildArtifacts(mask, renv)
	local path = mask:GetFullName()
	local ok, env = pcall(getsenv, mask)

	if not ok or type(env) ~= "table" then
		env = setmetatable({ script = mask }, { __index = renv, __newindex = renv })
	end

	local loader, err = loadstring(TEMPLATE, `={path}`)
	if not loader then
		error(`synthetic sentinel build failed: {err}`, 2)
	end

	setfenv(loader, env)
	return (loader)()
end

local function resolve_identity_fns()
	local get_id = getthreadidentity or getidentity or (type(syn) == "table" and syn.get_thread_identity)
	local set_id = setthreadidentity or setidentity or (type(syn) == "table" and syn.set_thread_identity)
	assert(type(get_id) == "function" and type(set_id) == "function", "Executor missing thread identity API")
	return get_id, set_id
end

return function(func, mask, ...)
	assert(type(func) == "function", `invalid argument #1 to 'secure_call' (function expected, got {typeof(func)})`)
	assert(
		debug.info(func, "s") ~= "[C]",
		"invalid argument #1 to 'secure_call' (Luau closure expected, got C closure)"
	)
	assert(
		typeof(mask) == "Instance" and mask:IsA("LuaSourceContainer"),
		`invalid argument #2 to 'secure_call' (LuaSourceContainer expected, got {typeof(mask)})`
	)

	local get_id, set_id = resolve_identity_fns()
	local level = get_id()
	local renv = getrenv()
	local cached = cache[mask]

	if not cached then
		cached = buildArtifacts(mask, renv)
		cache[mask] = cached
	end

	local sentinel = cached
	local snapshot = debug.getupvalues(func)

	for index = 1, #snapshot do
		local value = snapshot[index]
		if typeof(value) == "Instance" and value:IsA("LuaSourceContainer") then
			debug.setupvalue(func, index, mask)
		end
	end

	local haveSavedEnv, savedThreadEnv = pcall(getfenv, 0)
	set_id(2)

	local args = table.pack(...)
	local response = table.pack(pcall(sentinel, renv, func, table.unpack(args, 1, args.n)))
	set_id(level)

	if haveSavedEnv then
		pcall(setfenv, 0, savedThreadEnv)
	end

	for index = 1, #snapshot do
		debug.setupvalue(func, index, snapshot[index])
	end

	if not response[1] then
		error(response[2], 2)
	end
	return table.unpack(response, 2, response.n)
end
end

__ATLAS_MODS["@s/services"] = function()












local function gs(s)
	local service = game:GetService(s)
	return if cloneref then cloneref(service) else service
end

local Players = gs("Players")
local RunService = gs("RunService")

local function WaitWhile(predicate, timeout)
	local limit = timeout or 2
	local end_time = os.clock() + limit

	while predicate() do
		-- stylua: ignore
		if os.clock() >= end_time then return false end
		RunService.Heartbeat:Wait()
	end

	return true
end

return {
	WaitWhile = WaitWhile,
	Players = Players,
	RunService = RunService,

	LocalPlayer = (Players.LocalPlayer),
	ReplicatedStorage = gs("ReplicatedStorage"),
	ReplicatedFirst = gs("ReplicatedFirst"),

	CoreGui = gs("CoreGui"),
	TweenService = gs("TweenService"),
	TextService = gs("TextService"),

	StarterGui = gs("StarterGui"),
	GuiService = gs("GuiService"),

	VirtualUser = gs("VirtualUser"),
	UserInputService = gs("UserInputService"),
	HttpService = gs("HttpService"),
	TeleportService = gs("TeleportService"),
	Lighting = gs("Lighting"),
}
end

__ATLAS_MODS["@s/state"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Player = __ATLAS_REQUIRE("@s/services").LocalPlayer
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")




















































































































local character = Player.Character or Player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local root = character:WaitForChild("HumanoidRootPart")

local State = {
	Context = {},
	Active = true,
	Bees = 0,

	Character = character,
	Humanoid = humanoid,
	Root = root,

	ActiveConfig = "default",
	SelectedConfig = "default",
	SelectedProfile = {
		UserId = tostring(Player.UserId),
		Username = Player.Name,
		Autoload = "default",
	},
}

local function died()
	State.SprinklersField = nil
	State.Context.Cancelled = true
end

local function set_state(character)
	local humanoid = character:WaitForChild("Humanoid")
	local root = character:WaitForChild("HumanoidRootPart")
	Listeners.Add("died", humanoid.Died:Connect(died))

	State.Character = character
	State.Humanoid = humanoid
	State.Root = root
end

Listeners.Add("died", humanoid.Died:Connect(died))
Listeners.Add("character", Player.CharacterAdded:Connect(set_state))
return State
end

__ATLAS_MODS["@s/tasks"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Manager = __ATLAS_REQUIRE("@s/core/manager")
local EnabledTasks = Manager.EnabledTasks
local Queue = Manager.Queue
local Fallback = Manager.Fallback

local IsPlayerFrozen = __ATLAS_REQUIRE("@s/remotes").IsPlayerFrozen
local Field = __ATLAS_REQUIRE("@s/movement/field")
local Tasks = __ATLAS_REQUIRE("@s/core/tasks")

local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer
local RunService = Services.RunService

local TASK_ERROR_INTERVAL = 1
local CIRCUIT_BREAKER_LIMIT = 3
local CIRCUIT_BREAKER_WINDOW = 30
local CORE_TASKS = {
	movetofield = true,
	convert = true,
	setfield = true,
}
local EXCLUSIVE_FARM_TASKS = {
	rbc = true,
	puffshrooms = true,
	guiding = true,
}
local last_task_error = {}
local task_error_streak = {}

local function should_skip(skip_conditions)
	for _, v in skip_conditions do
		if Context[v] then
			return true
		end
	end

	return false
end

local function running()
	local humanoid = State.Humanoid
	return State.Active and StateConfig.autofarm == true and humanoid ~= nil and humanoid.Health > 0
end

local function run_task(data, fallback)
	Context.Cancelled = nil
	Context.Cancelled2 = nil

	if fallback then
		State.Task2 = data
		local prio = Manager.Priorities.movetofield

		if prio and data.Priority > prio then
			State.Status = "farm"
		end
	else
		State.Task1 = data
		State.Task2 = nil
	end

	local ok, result = pcall(data.FN, Context)
	State.Status = nil

	if fallback then
		State.Task2 = nil
		Context.Priority = nil
	end

	if ok then
		task_error_streak[data.Name] = nil
		return result
	end

	local now = os.clock()
	local prev = task_error_streak[data.Name]
	local count = if prev and (now - prev.Last) <= CIRCUIT_BREAKER_WINDOW then prev.Count + 1 else 1
	task_error_streak[data.Name] = { Count = count, Last = now }

	if count >= CIRCUIT_BREAKER_LIMIT then
		task_error_streak[data.Name] = nil
		if not CORE_TASKS[data.Name] then
			EnabledTasks[data.Name] = nil
			local msg = `Paused broken task '{data.Name}' after {CIRCUIT_BREAKER_LIMIT} consecutive errors: {tostring(result)}`
			if State.Console then
				State.Console.Error(msg)
			else
				warn(`[Atlas Clean] {msg}`)
			end
			if State.Notify then
				State.Notify(`Task Paused: {data.Name}`, "3 consecutive errors — check Console / Run BSS Self-Test", { Type = "error" })
			end
			return nil
		else
			task.wait(5)
		end
	end

	local last = last_task_error[data.Name]

	if not last or now - last >= TASK_ERROR_INTERVAL then
		last_task_error[data.Name] = now

		local notify = State.Notify
		if notify then
			notify(`Task Error: {data.Name}`, tostring(result), { Type = "error" })
		else
			warn(`Task Error ({data.Name}): {result}`)
		end
	end

	return nil
end

local function run_fallback()
	for _, data in Fallback do
		if not running() or Context.Cancelled then
			return false
		end

		if
			EnabledTasks[data.Name]
			and not (data.SkipConditions and should_skip(data.SkipConditions))
			and not run_task(data, true)
		then
			return false
		end
	end
	return true
end

local function Farm(task_context)
	table.clear(Context)

	if task_context then
		for k, v in task_context do
			Context[k] = v
		end
	end

	return run_fallback()
end

local function Start()
	Tasks.Add("farm", function()
		while State.Active and RunService.Heartbeat:Wait() do
			local humanoid = State.Humanoid
			if not humanoid or humanoid.Health <= 0 then
				while State.Active and (not State.Humanoid or State.Humanoid.Health <= 0) do
					task.wait(0.25)
				end
				if not State.Active then
					break
				end
				task.wait(1)
				continue
			end

			if running() then
				table.clear(Context)
				local farm_task = nil
				local farm_field = nil

				for _, data in Queue do
					if not running() then
						break
					end

					if
						EnabledTasks[data.Name]
						and (data.Name == "menus" or not IsPlayerFrozen())
						and not (data.SkipConditions and should_skip(data.SkipConditions))
					then
						-- stylua: ignore start
						local result = run_task(data, false)
						if result == "farm" then
							if EXCLUSIVE_FARM_TASKS[data.Name] then
								run_fallback()
								State.Task1 = nil
								break
							elseif not farm_task then
								farm_task = data
								farm_field = State.FieldName
								;(Context).FarmClaimed = true
							end
						end
						State.Task1 = nil
						-- stylua: ignore end

						if not result or Context.Cancelled then
							break
						end
					end
				end

				if farm_task and running() and not Context.Cancelled then
					if farm_field and State.FieldName ~= farm_field then
						Field.Set(farm_field, true, true)
					end
					State.Task1 = farm_task
					run_fallback()
					State.Task1 = nil
				end
			else
				task.wait(0.05)
			end
		end
	end)
end

return {
	Farm = Farm,
	Start = Start,
}
end

__ATLAS_MODS["@s/tasks/farm/1.convert"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.State
local ConfigValues = Config.Values

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Cache = Remotes.Cache

local Shops = __ATLAS_REQUIRE("@s/movement/shops")
local Materials = __ATLAS_REQUIRE("@s/features/materials").Run
local FindField = __ATLAS_REQUIRE("@s/movement/field").Find
local Equip = __ATLAS_REQUIRE("@s/features/equipment").Equip
local Move = __ATLAS_REQUIRE("@s/movement").Move
local Tween = __ATLAS_REQUIRE("@s/movement/tween")
local GlideTo = Tween.GlideTo
local HoldAt = Tween.HoldAt
local WalkTo = __ATLAS_REQUIRE("@s/movement/walk").WalkTo

local FESTIVE_GIFT_ICON = "1874564120"
local FESTIVE_RANGE_SQ = 45 * 45
local UP_3 = Vector3.new(0, 3, 0)
local TICKET_CONVERTERS = { "Instant Converter", "Instant Converter B", "Instant Converter C" }

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Services = __ATLAS_REQUIRE("@s/services")
local WaitWhile = Services.WaitWhile
local RunService = Services.RunService
local Heartbeat = RunService.Heartbeat
local Player = Services.LocalPlayer

local festive_ray_params = nil

local lastfull
local function get_bag_percentage()
	local pollen = Player.CoreStats.Pollen.Value
	local capacity = Player.CoreStats.Capacity.Value
	if capacity <= 0 then
		return 0
	end
	local percentage = pollen / capacity * 100

	if StateConfig.convert_wait then
		local honey_at = StateConfig.convert_honey_at

		if not lastfull and percentage >= math.min(honey_at, 95) then
			lastfull = os.clock()
		elseif percentage < honey_at then
			lastfull = nil
		end
	end

	return percentage
end

local function reset()
	if State.Humanoid then
		State.Humanoid.Health = 0
	end
	local wait_end = os.clock() + 10
	while State.Active and os.clock() < wait_end and (not State.Humanoid or State.Humanoid.Health <= 0) do
		task.wait(0.25)
	end
	task.wait(1)
end

local function whirligig(times)
	local spawn_pos = Player.SpawnPos.Value.Position
	local root = State.Root

	local now = workspace:GetServerTimeNow()
	local last = times["Whirligig"]

	local rpos = root.Position
	local sdx, sdy, sdz = spawn_pos.X - rpos.X, spawn_pos.Y - rpos.Y, spawn_pos.Z - rpos.Z
	if (not last or now - last > 180) and (sdx * sdx + sdy * sdy + sdz * sdz) > 81 then
		Remotes.Event.PlayerActivesCommand({
			Name = "Whirligig",
		})

		local sx, sz = spawn_pos.X, spawn_pos.Z
		local function fn()
			if Context.Cancelled or Context.Cancelled2 then
				return false
			end

			local p = root.Position
			local dx = sx - p.X
			local dz = sz - p.Z
			return dx * dx + dz * dz >= 81
		end

		if not WaitWhile(fn, 4) or Context.Cancelled or Context.Cancelled2 then
			return false
		end
	end

	return true
end

local function should_convert_balloon_with_bag()
	if StateConfig.convert_balloon_bag then
		return true
	elseif not StateConfig.convert_balloon_bloat then
		return false
	end

	local tile = Remotes.GetBuffTile("Bubble Bloat")
	local bg = if tile then tile.Obj:FindFirstChild("BG") else nil
	local bar = if bg then bg:FindFirstChild("Bar") else nil
	return bar ~= nil and bar:IsA("Frame") and bar.Size.Y.Scale > 0.8
end

local function try_field_converter(
	times,
	bag_percentage,
	now,
	root
)
	if
		not (StateConfig.convert_honey and bag_percentage >= StateConfig.convert_honey_at)
		or Remotes.GetBuffInfo("Festive Blessing")
	then
		return false
	end

	local snowflake = StateConfig.convert_snowflake
		and bag_percentage >= StateConfig.convert_snowflake_at
		and (not times["Snowflake"] or now - times["Snowflake"] > 3)

	local coconut = StateConfig.convert_coconut_stand
		and StateConfig.convert_coconut_use
		and bag_percentage >= StateConfig.convert_coconut_use_at
		and (not times["Coconut"] or now - times["Coconut"] > 10)

	local field = State.FieldName
	if not (snowflake or coconut) or not field or FindField(root.Position) ~= field then
		return false
	end

	if snowflake and not Remotes.GetBuffInfo("Cool Breeze") then
		Remotes.Event.PlayerActivesCommand({ Name = "Snowflake" })
		return true
	end

	if coconut then
		Remotes.Event.PlayerActivesCommand({ Name = "Coconut" })
		return true
	end

	return false
end

local function prepare_balloon(instant, character, times)
	if
		instant
		and StateConfig.convert_honey_mask
		and not character:FindFirstChild("Honey Mask")
		and not Equip("Honey Mask")
	then
		return "restart"
	end

	if StateConfig.convert_reset then
		reset()
	elseif instant and StateConfig.convert_instant and StateConfig.convert_allowed_instants.Whirligig then
		whirligig(times or Cache().PlayerActiveTimes)
	end

	return "balloon"
end

local function try_instant_convert(times, now, character, cache)
	local allowed = StateConfig.convert_allowed_instants
	if type(allowed) ~= "table" then
		return false
	end

	local toys_cached = nil
	local toys_checked = false
	local function get_toys()
		if not toys_checked then
			toys_checked = true
			toys_cached = if workspace then workspace:FindFirstChild("Toys") else nil
		end
		return toys_cached
	end

	-- 1. Honey Wreath (Beesmas toy, optional Honey Mask swap)
	if allowed["Honey Wreath"] == true and Remotes.IsBeesmas then
		local toys = get_toys()
		local wreath = if toys then toys:FindFirstChild("Honey Wreath") else nil
		local platform = if wreath then wreath:FindFirstChild("Platform") else nil
		if wreath and platform and platform:IsA("BasePart") then
			local ok_txt, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, wreath)
			local ready = ok_txt and color ~= "Red" and disabled ~= true
				and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true))
			if ready then
				local swapped = StateConfig.convert_honey_mask_wreath == true
					and not character:FindFirstChild("Honey Mask")
					and Equip("Honey Mask")
				if Move(platform.Position + UP_3, "Honey Wreath") then
					task.wait(0.2)
					pcall(Remotes.Button, "Toys", false, Player, wreath)
					task.wait(0.6)
				end
				if swapped and type(StateConfig.convert_default_mask) == "string" then
					Equip(StateConfig.convert_default_mask)
				end
				return true
			end
		end
	end

	-- 2. Micro-Converter
	if allowed["Micro Converter"] == true then
		local c = cache or Cache()
		local count = if c and type(c.Eggs) == "table" then (c.Eggs["Micro-Converter"] or 0) else 0
		if count > 0 and (not times["Micro-Converter"] or now - times["Micro-Converter"] > 5) then
			pcall(Remotes.Event.PlayerActivesCommand, { Name = "Micro-Converter" })
			task.wait(0.35)
			return true
		end
	end

	-- 3. Ticket Converters (Instant Converter / B / C)
	if allowed["Ticket Converters"] == true then
		local toys = get_toys()
		if toys then
			for _, cname in TICKET_CONVERTERS do
				local conv = toys:FindFirstChild(cname)
				local platform = if conv then conv:FindFirstChild("Platform") else nil
				if conv and platform and platform:IsA("BasePart") then
					local ok_txt, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, conv)
					if
						ok_txt
						and color ~= "Red"
						and disabled ~= true
						and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true))
					then
						if Move(platform.Position + UP_3, cname) then
							task.wait(0.2)
							pcall(Remotes.Button, "Toys", false, Player, conv)
							task.wait(0.5)
							return true
						end
					end
				end
			end
		end
	end

	return false
end

local function should_convert(instant, converting)
	if Context.Cancelled or Context.Cancelled2 then
		return nil
	end

	local bag_percentage = get_bag_percentage()
	local honey_at = StateConfig.convert_honey_at

	local cache = nil
	if not converting and bag_percentage < honey_at then
		if not StateConfig.balloons then
			return nil
		end
		cache = Cache()
		if not cache.HiveBalloon then
			return nil
		end
	end

	if instant and not cache then
		cache = Cache()
	end
	local times = if instant and cache then cache.PlayerActiveTimes else nil
	local now = workspace:GetServerTimeNow()

	if times then
		local micro = times["Micro-Converter"]
		local coconut = times["Coconut"]

		if micro and now - micro < 5 or coconut and now - coconut < 10 then
			return nil
		end
	end

	local character = State.Character
	local root = State.Root

	if times and try_field_converter(times, bag_percentage, now, root) then
		return nil
	end

	if
		instant
		and (
			StateConfig.pop_star and (Remotes.GetBuffInfo("Pop Star Aura") or Remotes.GetBuffInfo("Tidal Surge"))
			or StateConfig.scorching and Remotes.GetBuffInfo("Scorching Star Aura")
			or StateConfig.gummy_star and Remotes.GetBuffInfo("Gummy Star Aura")
			or Remotes.GetBuffInfo("Festive Blessing")
		)
	then
		return nil
	end

	if
		instant
		and times
		and StateConfig.convert_honey
		and StateConfig.convert_instant
		and bag_percentage >= honey_at
		and try_instant_convert(times, now, character, cache)
	then
		return nil
	end

	if converting and bag_percentage > 0 then
		return "honey"
	end

	local balloon = nil
	if StateConfig.balloons then
		if not cache then
			cache = Cache()
		end
		balloon = cache.HiveBalloon
	end

	if converting and balloon and should_convert_balloon_with_bag() then
		return "balloon"
	end

	if balloon then
		local start = Remotes.GetBuffInfo("Balloon Blessing")
		if not start or 3600 - (now - start) <= StateConfig.convert_balloon_at * 60 then
			return prepare_balloon(instant, character, times)
		end
	end

	if StateConfig.convert_wait and (not lastfull or os.clock() - lastfull < StateConfig.convert_wait_time) then
		return nil
	end

	if (balloon or StateConfig.convert_honey) and bag_percentage >= honey_at then
		local can_convert = not StateConfig.convert_field
			or lastfull == 0
			or (State.FieldName ~= nil and FindField(root.Position) == State.FieldName)
		if not can_convert then
			local rp = root.Position
			local mp = Shops.MasterRoomShop
			local dx, dy, dz = rp.X - mp.X, rp.Y - mp.Y, rp.Z - mp.Z
			can_convert = (dx * dx + dy * dy + dz * dz) < 400
		end
		if can_convert then
			if balloon and should_convert_balloon_with_bag() then
				return prepare_balloon(instant, character, times)
			end

			if StateConfig.convert_honey and not Remotes.GetBuffInfo("Festive Blessing") then
				if StateConfig.convert_reset then
					reset()
				end

				return "honey"
			end
		end
	end

	return nil
end

local hive

Manager.Add("convert", function(context, rbc)
	if not hive then
		hive = Player.Honeycomb.Value
	end

	if not hive or (not rbc and not StateConfig.convert_honey and not StateConfig.convert_balloon) then
		return true
	end

	local phase = hive.Phase
	local platform = hive.Platform.Value
	local item = should_convert(true, phase.Value ~= "Idle")

	if not item and not rbc then
		return true
	elseif item == "restart" then
		return false
	end

	local console = assert(State.Console)
	console.Status(true, "Converting", if rbc then "honey for rbc" else item)

	while should_convert(nil, true) and Heartbeat:Wait() do
		if not Move(Player.SpawnPos.Value.Position, "Hive") then
			return false
		end

		--[[ if webhook.hourstart and webhook.laststatus ~= 2 and (atlas.webhook.graph or atlas.webhook.dashboard) then
			webhook.graph.status_changes[tostring(os.time() - webhook.hourstart)] = 2
			webhook.laststatus = 2
		end ]]

		if StateConfig.convert_balloon and StateConfig.convert_enzymes and Cache().HiveBalloon then
			Materials(context, { Skip = true, Enzymes = true })
		end

		if StateConfig.convert_cool_breeze and not Remotes.GetBuffInfo("Cool Breeze") then
			local times = Cache().PlayerActiveTimes
			local now = workspace:GetServerTimeNow()

			if not times["Snowflake"] or now - times["Snowflake"] > 3 then
				Remotes.Event.PlayerActivesCommand({
					Name = "Snowflake",
				})
			end
		end

		if platform and phase.Value == "Idle" then
			Remotes.Button("Hives", nil, Player, platform)

			WaitWhile(function()
				return phase.Value == "Idle"
			end, 2)

			if phase.Value == "Idle" then
				console.Error("Failed to press convert button")
			end
		end

		if StateConfig.convert_festive_gift then
			local collectibles = if workspace then workspace:FindFirstChild("Collectibles") else nil
			local root = State.Root
			if collectibles and root then
				local root_pos = root.Position
				local rx, ry, rz = root_pos.X, root_pos.Y, root_pos.Z
				for _, tok in collectibles:GetChildren() do
					if tok:IsA("BasePart") and tok.Transparency < 0.9 then
						local tok_pos = tok.Position
						local dx, dy, dz = tok_pos.X - rx, tok_pos.Y - ry, tok_pos.Z - rz
						if dx * dx + dy * dy + dz * dz <= FESTIVE_RANGE_SQ then
							local front = tok:FindFirstChild("FrontDecal")
							local tex = if front and front:IsA("Decal") then front.Texture else ""
							if string.find(tex, FESTIVE_GIFT_ICON, 1, true) then
								local rp = festive_ray_params
								if not rp then
									rp = RaycastParams.new()
									rp.FilterType = Enum.RaycastFilterType.Exclude
									festive_ray_params = rp
								end
								rp.FilterDescendantsInstances = { State.Character, collectibles }
								local blocked = workspace:Raycast(root_pos, Vector3.new(dx, dy, dz), rp)
								if not blocked then
									if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true then
										local gift_done = function()
											return Context.Cancelled == true or tok.Parent == nil or tok.Transparency >= 0.9
										end
										if GlideTo(tok_pos, ConfigValues["tween_speed"], gift_done, nil, false) then
											HoldAt(tok_pos, 0.28, gift_done, true)
										end
									else
										WalkTo(State.Humanoid, root, tok_pos, 4)
										task.wait(0.3)
									end
									break
								end
							end
						end
					end
				end
			end
		end

		WaitWhile(function()
			return not Context.Cancelled
		end, 1)
	end

	WaitWhile(function()
		return not Context.Cancelled
	end, 5)

	return not Context.Cancelled
end, true, { "ComboField", "IgnoreField", "IgnoreConvert" })

Manager.EnabledTasks.convert = true
return nil
end

__ATLAS_MODS["@s/tasks/farm/11.sprinklers"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local StateFollow = __ATLAS_REQUIRE("@s/tasks/main/30.follow")

local Walk = __ATLAS_REQUIRE("@s/movement/walk")
local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Event = Remotes.Event
local Cache = Remotes.Cache

local SPRINKLER_POSITIONS = {
	["Silver Soakers"] = {
		Vector3.new(-12, 0, -12),
		Vector3.new(12, 0, 12),
	},
	["Golden Gushers"] = {
		Vector3.new(12, 0, -12),
		Vector3.new(-16, 0, -12),
		Vector3.new(0, 0, 12),
	},
	["Diamond Drenchers"] = {
		Vector3.new(-16, 0, 0),
		Vector3.new(16, 0, 0),
		Vector3.new(0, 0, 16),
		Vector3.new(0, 0, -16),
	},
}

Manager.Add("sprinklers", function(context)
	local field = State.FieldName
	local field_pos = State.FieldPosition

	if not field or not field_pos then
		return true
	end

	if State.SprinklersField == field or StateFollow.Field ~= field and StateConfig.follow_sprinkler_only then
		return true
	end

	local sprinkler = Cache().EquippedSprinkler
	local positions

	if context.OneSprinkler and context.Origin then
		positions = { context.Origin }
	elseif sprinkler == "The Supreme Saturator" or sprinkler == "Basic Sprinkler" then
		positions = { field_pos }
	else
		-- stylua: ignore start
		local offsets = if sprinkler then SPRINKLER_POSITIONS[sprinkler] else nil
		if not offsets then return true end
		-- stylua: ignore end

		positions = {}
		for i, offset in offsets do
			positions[i] = field_pos + offset
		end
	end

	local count = #positions
	for i, pos in positions do
		if context.Cancelled or context.Cancelled2 or not FarmParticle(pos, 4) then
			return false
		end

		task.wait(0.1)
		if i > 1 then
			Walk.Jump()
			task.wait(0.2)
		end

		Walk.WaitUntilLanded(State.Character, State.Humanoid)
		if context.Cancelled or context.Cancelled2 then
			return false
		end

		Event.PlayerActivesCommand({
			Name = "Sprinkler Builder",
		})

		if i < count then
			task.wait(0.8)
		end
	end

	State.SprinklersField = field
	return true
end, true, { "ComboField", "Loot", "IgnoreSprinklers" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/12.materials"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local Materials = __ATLAS_REQUIRE("@s/features/materials").Run

Manager.Add("materials", Materials, true, { "IgnoreMats" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/2.mask"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local Equip = __ATLAS_REQUIRE("@s/features/equipment").Equip

local State = __ATLAS_REQUIRE("@s/state")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

Manager.Add("mask", function(context)
	local mask = StateConfig.convert_default_mask
	local char = State.Character

	local cancelled = not char:FindFirstChild(mask) and not Equip(mask)
	return not cancelled
end, true, { "ComboField", "IgnoreMask" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/3.movetofield"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local ConfigValues = __ATLAS_REQUIRE("@s/core/config").Values

local Movement = __ATLAS_REQUIRE("@s/movement")
local Pathfind = __ATLAS_REQUIRE("@s/movement/pathfinding").Pathfind
local Field = __ATLAS_REQUIRE("@s/movement/field")

Manager.Add("movetofield", function(context)
	local root = State.Root
	local player_pos = root.Position

	local field = State.FieldName
	local pos = State.FieldPosition

	if not field or not pos then
		return false
	end

	if Field.Find(player_pos) == field then
		return true
	end

	if not Movement.GummyLeave() then
		return false
	end

	if field == "Coconut Field" then
		pos += Vector3.new(0, 0, -10)
	end

	if ConfigValues["tween_enabled"] == true then
		pos += Vector3.new(0, 3.5, 0)
	end

	if not Pathfind(pos, field) then
		return false
	end

	return Field.Find(root.Position) == field
end, true, { "IgnoreField" })

Manager.EnabledTasks.movetofield = true
return nil
end

__ATLAS_MODS["@s/tasks/farm/avoid/31.overlap"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Balloons = Items.Balloon
local Marks = Items.Mark















local BALLOON_RADIUS = 10
local CHECK_INTERVAL = 0.25

local active_zones
local next_check = 0

local function get_min_dist_sq(origin, group)
	local min_dist = math.huge
	local ox = origin.X
	local oz = origin.Z

	for _, zone in group do
		local dx = zone.x - ox
		local dz = zone.z - oz
		local distance = dx * dx + dz * dz

		if distance < min_dist then
			min_dist = distance
		end
	end

	return min_dist
end

local function add_zone(zone_data, pos, radius)
	local index = zone_data.count + 1
	zone_data.count = index
	zone_data.x[index] = pos.X
	zone_data.z[index] = pos.Z
	zone_data.r[index] = radius
	zone_data.counts[index] = 1
end

local scratch_zones = {
	x = {},
	z = {},
	r = {},
	counts = {},
	count = 0,
}

local function collect_zones(field)
	scratch_zones.count = 0

	if StateConfig.balloons then
		for i, data in Balloons do
			local pos = data.Body.Position
			if GetField(pos, data, Balloons, i) == field then
				add_zone(scratch_zones, pos, BALLOON_RADIUS)
			end
		end
	end

	if StateConfig.marks then
		for i, data in Marks do
			local pos = data.Position
			if GetField(pos, data, Marks, i) == field then
				add_zone(scratch_zones, pos, data.Radius)
			end
		end
	end

	return scratch_zones
end

local function build_group(zone_data, center_index, expected_count)
	local x, z, r = zone_data.x, zone_data.z, zone_data.r
	local center_x = x[center_index]
	local center_z = z[center_index]
	local center_radius = r[center_index]

	local group = {
		{ x = center_x, z = center_z, radius_sq = center_radius * center_radius },
	}

	if expected_count <= 1 then
		return group
	end

	local size = 1
	for i = 1, zone_data.count do
		if i == center_index then
			continue
		end

		local dx = center_x - x[i]
		local dz = center_z - z[i]
		local distance = dx * dx + dz * dz

		local radius = r[i]
		local radius_sum = center_radius + radius

		if distance < radius_sum * radius_sum then
			size += 1
			group[size] = { x = x[i], z = z[i], radius_sq = radius * radius }
		end
	end

	return group
end

local function find_best_overlap(zone_data)
	local total_zones = zone_data.count
	if total_zones == 0 then
		return nil
	end

	local x = zone_data.x
	local z = zone_data.z
	local r = zone_data.r
	local counts = zone_data.counts

	if total_zones == 1 then
		local radius = r[1]
		return { { x = x[1], z = z[1], radius_sq = radius * radius } }
	end

	local max_count = 0
	local best_index = 1
	local tie_count = 0

	for i = 1, total_zones do
		local current_x = x[i]
		local current_z = z[i]
		local current_radius = r[i]
		local overlap_count = counts[i]

		for j = i + 1, total_zones do
			local dx = current_x - x[j]
			local dz = current_z - z[j]
			local distance = dx * dx + dz * dz
			local radius_sum = current_radius + r[j]

			if distance < radius_sum * radius_sum then
				overlap_count += 1
				counts[j] += 1
			end
		end

		counts[i] = overlap_count

		if overlap_count > max_count then
			max_count = overlap_count
			best_index = i
			tie_count = 1
		elseif overlap_count == max_count then
			tie_count += 1
		end
	end

	if tie_count == 1 then
		return build_group(zone_data, best_index, max_count)
	end

	local start_pos = State.Root.Position
	local best_dist = math.huge
	local best_group

	for i = 1, total_zones do
		if counts[i] ~= max_count then
			continue
		end

		local group = build_group(zone_data, i, max_count)
		local dist = get_min_dist_sq(start_pos, group)

		if not best_group or dist < best_dist then
			best_dist = dist
			best_group = group
		end
	end

	return best_group
end

local function CheckOverlap(pos)
	if not active_zones then
		return true
	end

	local px = pos.X
	local pz = pos.Z

	for _, zone in active_zones do
		local dx = px - zone.x
		local dz = pz - zone.z

		if dx * dx + dz * dz < zone.radius_sq then
			return true
		end
	end

	return false
end

Manager.Add("overlap", function()
	local now = os.clock()
	if now < next_check then
		return true
	end

	next_check = now + CHECK_INTERVAL
	local field = State.FieldName

	if not field then
		return false
	end

	local has_balloons = StateConfig.balloons and next(Balloons) ~= nil
	local has_marks = StateConfig.marks and next(Marks) ~= nil
	if not has_balloons and not has_marks then
		active_zones = nil
		return true
	end

	active_zones = find_best_overlap(collect_zones(field))
	return true
end, true, { "Loot" })

return CheckOverlap
end

__ATLAS_MODS["@s/tasks/farm/avoid/34.flower"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local CheckOverlap = __ATLAS_REQUIRE("@s/tasks/farm/avoid/31.overlap")
local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local WaitWhile = __ATLAS_REQUIRE("@s/services").WaitWhile

local GetMesh = __ATLAS_REQUIRE("@s/movement/pathfinding/mesh_cache")
local GetPath = __ATLAS_REQUIRE("@s/movement/pathfinding").GetPath
local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local ATTEMPTS = 100

Manager.Add("flower", function(context)
	local field = State.FieldName
	local field_pos = State.FieldPosition
	local field_size = State.FieldSize

	if not field or not field_pos or not field_size then
		return false
	end

	local start_pos = State.Root.Position
	local x, z = field_size.X, field_size.Z

	if context.Avoid then
		local mesh = GetMesh(field_pos, field_size, context.Avoid)
		local ids = mesh.PointIds
		local count = #ids

		if count > 0 then
			for _ = 1, ATTEMPTS do
				local flower = mesh.Waypoints[ids[math.random(1, count)]]
				local dx = flower.X - start_pos.X
				local dz = flower.Z - start_pos.Z
				local distance = dx * dx + dz * dz

				if distance < 36 or not CheckRange(flower, context.Origin, context.Range) then
					continue
				end

				-- stylua: ignore
				local path = GetPath(start_pos, flower, nil, mesh.Waypoints, mesh.Connections)

				if context.Cancelled or context.Cancelled2 then
					return false
				end

				if not path then
					continue
				end

				for _, point in path do
					if not FarmParticle(point.Position, 4) then
						return false
					end
				end

				return true
			end
		end
	else
		local range = if context.Origin then context.Range else nil
		local range_sq = if range then range * range else math.huge

		local origin = if range then context.Origin or start_pos else start_pos
		local check_overlap = not context.Loot and (StateConfig.balloons or StateConfig.marks)
		local half_x, half_z = x / 2, z / 2

		for _ = 1, ATTEMPTS do
			local flower_x = field_pos.X + math.random(-half_x, half_x)
			local flower_z = field_pos.Z + math.random(-half_z, half_z)

			local dx = flower_x - origin.X
			local dz = flower_z - origin.Z
			local distance = dx * dx + dz * dz

			if distance > 36 and distance < range_sq then
				local flower = Vector3.new(flower_x, 0, flower_z)
				if not check_overlap or CheckOverlap(flower) then
					return FarmParticle(flower, 4)
				end
			end
		end
	end

	context.Priority = Manager.Priorities.preciseavoid
	WaitWhile(function()
		return not context.Cancelled and not context.Cancelled2
	end, 0.25)

	return true
end, true, { "IgnoreFlower" })

Manager.EnabledTasks.flower = true
return nil
end

__ATLAS_MODS["@s/tasks/farm/avoid/4.mondo"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items

local Materials = __ATLAS_REQUIRE("@s/features/materials").Run
local AvoidContext = __ATLAS_REQUIRE("@s/tasks/farm/avoid/settings")

local mondo_body

Manager.Add("avoidmondo", function(context)
	if State.FieldName ~= "Mountain Top Field" then
		mondo_body = nil
		return true
	end

	local mondo = Items.Mondo
	if not mondo then
		Manager.EnabledTasks.avoidmondo = nil
		mondo_body = nil
		return true
	end

	if not mondo_body or not mondo_body.Parent then
		local body = mondo:FindFirstChild("HumanoidRootPart")
		mondo_body = if body and body:IsA("BasePart") then body else nil
	end

	if not mondo_body then
		return true
	end

	local Stingers = if StateConfig.stingers then StateConfig.stingers_wl["Mondo Chick"] else nil
	local StarSaw = if StateConfig.starsaw then StateConfig.starsaw_wl["Mondo Chick"] else nil

	if Stingers or StarSaw then
		Materials(context, {
			Skip = true,
			Stingers = Stingers,
			StarSaw = StarSaw,
		})
	end

	local avoid = AvoidContext(context)
	avoid[mondo_body] = 40

	context.Range = nil
	return true
end, true, { "IgnoreField" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/avoid/5.snail"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Player = __ATLAS_REQUIRE("@s/services").LocalPlayer

local Materials = __ATLAS_REQUIRE("@s/features/materials").Run
local AvoidContext = __ATLAS_REQUIRE("@s/tasks/farm/avoid/settings")

local snail_body

Manager.Add("avoidsnail", function(context)
	local snail = Items.StumpSnail

	if not snail then
		Manager.EnabledTasks.avoidsnail = nil
		snail_body = nil
		return true
	end

	if snail_body and not snail_body.Parent then
		snail_body = nil
	end

	if not snail_body then
		local target = snail:FindFirstChild("Target")
		local body = snail:FindFirstChild("HumanoidRootPart")

		if body and body:IsA("BasePart") and target and target:IsA("ObjectValue") then
			local value = target.Value

			if value and value.Name == Player.Name then
				snail_body = body
			end
		end
	end

	if not snail_body then
		return true
	end

	local Stingers = if StateConfig.stingers then StateConfig.stingers_wl["Stump Snail"] else nil
	local StarSaw = if StateConfig.starsaw then StateConfig.starsaw_wl["Stump Snail"] else nil

	if Stingers or StarSaw then
		Materials(context, {
			Skip = true,
			Stingers = Stingers,
			StarSaw = StarSaw,
		})
	end

	local avoid = AvoidContext(context)
	avoid[snail_body] = 25

	context.Range = nil
	return true
end, true, { "IgnoreField" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/avoid/6.vicious"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local AvoidContext = __ATLAS_REQUIRE("@s/tasks/farm/avoid/settings")

Manager.Add("avoidvicious", function(context)
	local vicious = Items.Vicious

	if not vicious then
		Manager.EnabledTasks.avoidvicious = nil
		return true
	end

	if vicious.Field ~= State.FieldName then
		return true
	end

	local avoid = AvoidContext(context)
	for a, radius in Items.Avoid do
		avoid[a] = radius
	end

	context.Origin = vicious.Root.Position
	context.Range = 30

	local thorn = workspace.Particles.WTs:FindFirstChild("WaitingThorn")
	if thorn and thorn:IsA("BasePart") then
		context.Loot = true
		context.Origin = thorn.Position + Vector3.new(0, 0, 5)
		context.Range = 6
	end

	return true
end, true, { "IgnoreField" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/avoid/7.aphid"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local AvoidContext = __ATLAS_REQUIRE("@s/tasks/farm/avoid/settings")
local Aphids = __ATLAS_REQUIRE("@s/listeners/state").Items.Aphid

local current_aphid
local current_data

Manager.Add("avoidaphid", function(context)
	if current_aphid and not current_aphid.Parent then
		current_aphid = nil
		current_data = nil
	end

	if not current_aphid then
		for aphid, data in Aphids do
			if data.Field == State.FieldName then
				current_aphid = aphid
				current_data = data
				break
			end
		end
	end

	local aphid = current_aphid
	local data = current_data

	if not aphid or not data then
		return true
	end

	local avoid = AvoidContext(context)
	avoid[data.Root] = 20

	context.Origin = data.Root.Position
	context.Range = 60

	return true
end, true, { "IgnoreField" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/avoid/8.mobs"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Player = __ATLAS_REQUIRE("@s/services").LocalPlayer
local FindField = __ATLAS_REQUIRE("@s/movement/field").Find
local AvoidContext = __ATLAS_REQUIRE("@s/tasks/farm/avoid/settings")

local MOB_AVOID_RADIUS = 22

Manager.Add("avoidmobs", function(context)
	if not StateConfig.avoid_mobs then
		Manager.EnabledTasks.avoidmobs = nil
		return true
	end

	local field = State.FieldName
	if not field then
		return true
	end

	local player_pos = if State.Root then State.Root.Position else nil
	local prx = if player_pos then player_pos.X else 0
	local pry = if player_pos then player_pos.Y else 0
	local prz = if player_pos then player_pos.Z else 0
	local found = false
	for mob in Items.Mob do
		if not mob or not mob.Parent then
			Items.Mob[mob] = nil
			continue
		end

		local target = mob:FindFirstChild("Target")
		if not target or not target:IsA("ObjectValue") or target.Value ~= Player then
			continue
		end

		local root = mob:FindFirstChild("HumanoidRootPart") or mob:FindFirstChildWhichIsA("BasePart")
		if not root or not root:IsA("BasePart") then
			continue
		end

		local rpos = root.Position
		local near_player = false
		if player_pos then
			local dx, dy, dz = prx - rpos.X, pry - rpos.Y, prz - rpos.Z
			near_player = (dx * dx + dy * dy + dz * dz) < 2025
		end
		if near_player or FindField(rpos) == field then
			local avoid = AvoidContext(context)
			avoid[root] = MOB_AVOID_RADIUS
			found = true
		end
	end

	if not found then
		Manager.EnabledTasks.avoidmobs = nil
	end

	return true
end, true, { "IgnoreField", "IgnoreAvoidMobs" })

return nil
end

__ATLAS_MODS["@s/tasks/farm/avoid/settings"] = function()
local Types = __ATLAS_REQUIRE("@s/types")

return function(context)
	local avoid = context.Avoid or {}
	context.Avoid = avoid

	context.IgnoreMask = true
	context.IgnoreMats = true
	context.IgnoreConvert = true
	context.IgnoreSprinklers = true
	context.IgnoreAvoidMobs = true
	context.IgnoreStatus = true

	return avoid
end
end

__ATLAS_MODS["@s/tasks/farm/check_range"] = function()
return function(pos, origin, range)
	if origin and range then
		local ox = pos.X - origin.X
		local oz = pos.Z - origin.Z
		local dist = ox * ox + oz * oz

		if dist > range * range then
			return false
		end
	end

	return true
end
end

__ATLAS_MODS["@s/tasks/farm/duped/19.dupedsmiley"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Bucket = Items.DupedSmiley

local Config = __ATLAS_REQUIRE("@s/core/config")
local ConfigValues = Config.Values
local GlideTo = __ATLAS_REQUIRE("@s/movement/tween").GlideTo
local Smiley = __ATLAS_REQUIRE("@s/utils/constants/smiley")
local BearMorphIcons = __ATLAS_REQUIRE("@s/utils/constants/bear_morph")
local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo

local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local Services = __ATLAS_REQUIRE("@s/services")
local RunService = Services.RunService
local PreRender = RunService.PreRender
local Heartbeat = RunService.Heartbeat

local DUPED_BUCKETS = { Items.DupedBear, Items.DupedSmiley, Items.DupedTokens }
local MARK_BUCKETS = { Items.Mark, Items.PreciseMark }

local MAP = {
	inspire = "Inspire",
	focus = "Focus",
	red = "Red Boost",
	blue = "Blue Boost",
}

Manager.Add("dupedsmiley", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.dupedsmiley = nil
		return false
	end

	-- stylua: ignore start
	local field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	local all_conditions_met = true
	if Config.State.smiley then
		for _, condition in Smiley do
			local value = condition.value

			if value == "morph" then
				for morph in BearMorphIcons do
					if GetBuffInfo(morph) then
						all_conditions_met = false
						break
					end
				end

				if not all_conditions_met then
					break
				end
			elseif value == "love" and not GetBuffInfo("Baby Love") then
				all_conditions_met = false
				break
			elseif value == "inspire" or value == "focus" or value == "red" or value == "blue" then
				local min = Config.Values[`{value}_min`]
				if type(min) ~= "number" then
					continue
				end

				local _, combo = GetBuffInfo(MAP[value])
				if not combo or combo < min then
					all_conditions_met = false
					break
				end
			elseif value == "duped" then
				local count = 0

				for _, bucket in DUPED_BUCKETS do
					for _ in pairs(bucket) do
						count += 1
					end
				end

				if count < Config.State.smiley_duped_min then
					all_conditions_met = false
					break
				end
			elseif value == "marks" then
				local count = 0

				for _, bucket in MARK_BUCKETS do
					for _ in bucket do
						count += 1
					end
				end

				if count < Config.State.smiley_marks_min then
					all_conditions_met = false
					break
				end
			end
		end
	end

	local root, humanoid = State.Root, State.Humanoid
	local start_pos = root.Position
	local sx, sz = start_pos.X, start_pos.Z
	local scan_now = os.clock()

	local id
	local nearest, nearestd

	for i, data in Bucket do
		if not all_conditions_met and data.End - scan_now > 6 then
			continue
		end

		local pos = data.Position
		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		local dx = pos.X - sx
		local dz = pos.Z - sz
		local distance = dx * dx + dz * dz

		if
			nearestd and distance >= nearestd
			or context.XFlame and not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		id = i
		nearest = data
		nearestd = distance
	end

	if not nearest then
		return true
	end

	local mdx = nearest.Position.X - sx
	local mdz = nearest.Position.Z - sz
	local mdist_sq = mdx * mdx + mdz * mdz

	if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true then
		if mdist_sq >= 4 and not nearest.ChargeStart then
			local stand_y = if State.FieldPosition then State.FieldPosition.Y + 3.0 else start_pos.Y
			GlideTo(
				Vector3.new(nearest.Position.X, stand_y, nearest.Position.Z),
				ConfigValues["tween_speed"],
				function()
					return context.Cancelled == true
						or context.Cancelled2 == true
						or (id ~= nil and not Bucket[id])
						or nearest.ChargeStart ~= nil
				end,
				nil,
				true
			)
		end
	elseif mdist_sq >= 4 then
		local tx, tz = nearest.Position.X, nearest.Position.Z
		local start = os.clock()
		local last = root.Position
		local stuck = 0
		local arrived_at = nil

		while true do
			if context.Cancelled or context.Cancelled2 or id and not Bucket[id] then
				return true
			end

			if nearest.ChargeStart then
				humanoid:Move(Vector3.zero, false)
				break
			end

			local cur = root.Position
			local cdx, cdz = tx - cur.X, tz - cur.Z
			local cd_sq = cdx * cdx + cdz * cdz
			if cd_sq <= 9.0 then
				humanoid:Move(Vector3.zero, false)
				if not arrived_at then
					arrived_at = os.clock()
				elseif (os.clock() - arrived_at) >= 0.10 then
					break
				end
				PreRender:Wait()
				continue
			end

			arrived_at = nil
			local dist = math.sqrt(cd_sq)
			local ws = math.clamp(humanoid.WalkSpeed, 16, 200)
			local scale = 1.0
			if ws > 65 then
				local brake_d = math.clamp((ws - 55) * 0.1, 3.0, 6.0)
				if dist < brake_d then
					local min_scale = math.clamp(58 / ws, 0.35, 1.0)
					local t = math.clamp((dist - 2.0) / math.max(brake_d - 2.0, 1.0), 0, 1)
					scale = min_scale + (1.0 - min_scale) * t
				end
			end
			local inv = scale / dist
			humanoid:Move(Vector3.new(cdx * inv, 0, cdz * inv), false)
			local dt = PreRender:Wait()

			local cur_after = root.Position
			local ldx, ldy, ldz = cur_after.X - last.X, cur_after.Y - last.Y, cur_after.Z - last.Z
			if os.clock() - start > 0.2 and (ldx * ldx + ldy * ldy + ldz * ldz) < 0.01 then
				stuck += dt
				if stuck > 0.1 then
					return true
				end
			else
				last = cur_after
				stuck = 0
			end
		end
	end

	while
		not context.Cancelled
		and not context.Cancelled2
		and nearest.ChargeStart
		and os.clock() - nearest.ChargeStart < 1
	do
		Heartbeat:Wait()
	end

	return true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/duped/20.dupedbear"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Bucket = __ATLAS_REQUIRE("@s/listeners/state").Items.DupedBear
local ConfigValues = __ATLAS_REQUIRE("@s/core/config").Values
local GlideTo = __ATLAS_REQUIRE("@s/movement/tween").GlideTo
local BearMorphIcons = __ATLAS_REQUIRE("@s/utils/constants/bear_morph")
local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo

local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local Services = __ATLAS_REQUIRE("@s/services")
local RunService = Services.RunService
local PreRender = RunService.PreRender
local Heartbeat = RunService.Heartbeat

local id_to_buff = {}
for morph, id in BearMorphIcons do
	id_to_buff[id] = morph
end

Manager.Add("dupedbear", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.dupedbear = nil
		return false
	end

	-- stylua: ignore start
	local field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	local root, humanoid = State.Root, State.Humanoid
	local start_pos = root.Position
	local sx, sz = start_pos.X, start_pos.Z
	local scan_now = os.clock()

	local id
	local nearest, nearestd

	for i, data in Bucket do
		if not data.IconId or data.End - scan_now > 6 and GetBuffInfo(id_to_buff[data.IconId]) then
			continue
		end

		local pos = data.Position
		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		local dx = pos.X - sx
		local dz = pos.Z - sz
		local distance = dx * dx + dz * dz

		if
			nearestd and distance >= nearestd
			or context.XFlame and not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		id = i
		nearest = data
		nearestd = distance
	end

	if not nearest then
		return true
	end

	local mdx = nearest.Position.X - sx
	local mdz = nearest.Position.Z - sz
	local mdist_sq = mdx * mdx + mdz * mdz

	if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true then
		if mdist_sq >= 4 and not nearest.ChargeStart then
			local stand_y = if State.FieldPosition then State.FieldPosition.Y + 3.0 else start_pos.Y
			GlideTo(
				Vector3.new(nearest.Position.X, stand_y, nearest.Position.Z),
				ConfigValues["tween_speed"],
				function()
					return context.Cancelled == true
						or context.Cancelled2 == true
						or (id ~= nil and not Bucket[id])
						or nearest.ChargeStart ~= nil
				end,
				nil,
				true
			)
		end
	elseif mdist_sq >= 4 then
		local tx, tz = nearest.Position.X, nearest.Position.Z
		local start = os.clock()
		local last = start_pos
		local stuck = 0
		local arrived_at = nil

		while true do
			if context.Cancelled or context.Cancelled2 or id and not Bucket[id] then
				return true
			end

			if nearest.ChargeStart then
				humanoid:Move(Vector3.zero, false)
				break
			end

			local cur = root.Position
			local cdx, cdz = tx - cur.X, tz - cur.Z
			local cd_sq = cdx * cdx + cdz * cdz
			if cd_sq <= 9.0 then
				humanoid:Move(Vector3.zero, false)
				if not arrived_at then
					arrived_at = os.clock()
				elseif (os.clock() - arrived_at) >= 0.10 then
					break
				end
				PreRender:Wait()
				continue
			end

			arrived_at = nil
			local dist = math.sqrt(cd_sq)
			local ws = math.clamp(humanoid.WalkSpeed, 16, 200)
			local scale = 1.0
			if ws > 65 then
				local brake_d = math.clamp((ws - 55) * 0.1, 3.0, 6.0)
				if dist < brake_d then
					local min_scale = math.clamp(58 / ws, 0.35, 1.0)
					local t = math.clamp((dist - 2.0) / math.max(brake_d - 2.0, 1.0), 0, 1)
					scale = min_scale + (1.0 - min_scale) * t
				end
			end
			local inv = scale / dist
			humanoid:Move(Vector3.new(cdx * inv, 0, cdz * inv), false)
			local dt = PreRender:Wait()

			local cur_after = root.Position
			local ldx, ldy, ldz = cur_after.X - last.X, cur_after.Y - last.Y, cur_after.Z - last.Z
			if os.clock() - start > 0.2 and (ldx * ldx + ldy * ldy + ldz * ldz) < 0.01 then
				stuck += dt
				if stuck > 0.1 then
					return true
				end
			else
				last = cur_after
				stuck = 0
			end
		end
	end

	while
		not context.Cancelled
		and not context.Cancelled2
		and nearest.ChargeStart
		and os.clock() - nearest.ChargeStart < 1
	do
		Heartbeat:Wait()
	end

	return true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/duped/22.dupedtokens"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Bucket = __ATLAS_REQUIRE("@s/listeners/state").Items.DupedTokens
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.State
local ConfigValues = Config.Values
local GlideTo = __ATLAS_REQUIRE("@s/movement/tween").GlideTo
local DupedCatalog = __ATLAS_REQUIRE("@s/utils/constants/duped_tokens")

local ICON_TO_NAME = {}
for _, entry in DupedCatalog do
	ICON_TO_NAME[entry.Icon] = entry.Name
end

local function is_duped_allowed(icon_id)
	local wl = StateConfig.duped_tokens_wl
	if not icon_id or type(wl) ~= "table" then
		return false
	end
	if wl[icon_id] == true then
		return true
	end
	local name = ICON_TO_NAME[icon_id]
	return name ~= nil and wl[name] == true
end

local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local Services = __ATLAS_REQUIRE("@s/services")
local RunService = Services.RunService
local PreRender = RunService.PreRender
local Heartbeat = RunService.Heartbeat

Manager.Add("dupedtokens", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.dupedtokens = nil
		return true
	end

	-- stylua: ignore start
	local field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	local root, humanoid = State.Root, State.Humanoid
	local start_pos = root.Position
	local sx, sz = start_pos.X, start_pos.Z

	local id
	local nearest, nearestd

	for i, data in Bucket do
		if not is_duped_allowed(data.IconId) then
			Bucket[i] = nil
			continue
		end

		local pos = data.Position
		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		local dx = pos.X - sx
		local dz = pos.Z - sz
		local distance = dx * dx + dz * dz

		if
			nearestd and distance >= nearestd
			or context.XFlame and not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		id = i
		nearest = data
		nearestd = distance
	end

	if not nearest then
		return true
	end

	local mdx = nearest.Position.X - sx
	local mdz = nearest.Position.Z - sz
	local mdist_sq = mdx * mdx + mdz * mdz

	if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true then
		if mdist_sq >= 4 and not nearest.ChargeStart then
			local stand_y = if State.FieldPosition then State.FieldPosition.Y + 3.0 else start_pos.Y
			GlideTo(
				Vector3.new(nearest.Position.X, stand_y, nearest.Position.Z),
				ConfigValues["tween_speed"],
				function()
					return context.Cancelled == true
						or context.Cancelled2 == true
						or (id ~= nil and not Bucket[id])
						or nearest.ChargeStart ~= nil
				end,
				nil,
				true
			)
		end
	elseif mdist_sq >= 4 then
		local tx, tz = nearest.Position.X, nearest.Position.Z
		local start = os.clock()
		local last = start_pos
		local stuck = 0
		local arrived_at = nil

		while true do
			if context.Cancelled or context.Cancelled2 or id and not Bucket[id] then
				return true
			end

			if nearest.ChargeStart then
				humanoid:Move(Vector3.zero, false)
				break
			end

			local cur = root.Position
			local cdx, cdz = tx - cur.X, tz - cur.Z
			local cd_sq = cdx * cdx + cdz * cdz
			if cd_sq <= 9.0 then
				humanoid:Move(Vector3.zero, false)
				if not arrived_at then
					arrived_at = os.clock()
				elseif (os.clock() - arrived_at) >= 0.10 then
					break
				end
				PreRender:Wait()
				continue
			end

			arrived_at = nil
			local dist = math.sqrt(cd_sq)
			local ws = math.clamp(humanoid.WalkSpeed, 16, 200)
			local scale = 1.0
			if ws > 65 then
				local brake_d = math.clamp((ws - 55) * 0.1, 3.0, 6.0)
				if dist < brake_d then
					local min_scale = math.clamp(58 / ws, 0.35, 1.0)
					local t = math.clamp((dist - 2.0) / math.max(brake_d - 2.0, 1.0), 0, 1)
					scale = min_scale + (1.0 - min_scale) * t
				end
			end
			local inv = scale / dist
			humanoid:Move(Vector3.new(cdx * inv, 0, cdz * inv), false)
			local dt = PreRender:Wait()

			local cur_after = root.Position
			local ldx, ldy, ldz = cur_after.X - last.X, cur_after.Y - last.Y, cur_after.Z - last.Z
			if os.clock() - start > 0.2 and (ldx * ldx + ldy * ldy + ldz * ldz) < 0.01 then
				stuck += dt
				if stuck > 0.1 then
					return true
				end
			else
				last = cur_after
				stuck = 0
			end
		end
	end

	while
		not context.Cancelled
		and not context.Cancelled2
		and nearest.ChargeStart
		and os.clock() - nearest.ChargeStart < 1
	do
		Heartbeat:Wait()
	end

	return true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/falling/17.showers"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Bucket = __ATLAS_REQUIRE("@s/listeners/state").Items.Shower
local Route = __ATLAS_REQUIRE("@s/tasks/farm/falling/route")

Manager.Add("showers", function(context, background)
	if not next(Bucket) then
		Manager.EnabledTasks.showers = nil
		return true
	end

	-- stylua: ignore start
	local field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	return Route(context, Bucket, field, 1.75, 25, true, background)
end, true, { "Loot", "NoWait" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/falling/23.coconuts"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Bucket = __ATLAS_REQUIRE("@s/listeners/state").Items.Coconut

local Route = __ATLAS_REQUIRE("@s/tasks/farm/falling/route")

local Services = __ATLAS_REQUIRE("@s/services")
local CoreStats = Services.LocalPlayer.CoreStats
local Capacity = CoreStats.Capacity
local Pollen = CoreStats.Pollen

Manager.Add("coconuts", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.coconuts = nil
		return false
	end

	-- stylua: ignore start
	local field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	local convert = StateConfig.convert_coconut_stand
		and Pollen.Value / Capacity.Value * 100 >= StateConfig.convert_coconut_stand_at

	if not convert and not StateConfig.coconuts then
		return true
	end

	return Route(
		context,
		Bucket,
		field,
		2.5,
		64,
		context.XFlame == true,
		nil,
		if convert then Manager.Priorities.preciseavoid else nil
	)
end, true, { "Loot", "NoWait" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/falling/9.combo"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Bucket = __ATLAS_REQUIRE("@s/listeners/state").Items.ComboCoconut

local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo
local Farm = __ATLAS_REQUIRE("@s/tasks/farm/falling/farm")

Manager.Add("combo", function(context, background)
	if not next(Bucket) then
		Manager.EnabledTasks.combo = nil
		return true
	end

	-- stylua: ignore start
	local field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	if StateConfig.combo_amount < 100 then
		local started, combo = GetBuffInfo("Coconut Combo")

		if started and combo and os.time() - started < 10 and combo >= StateConfig.combo_amount then
			return true
		end
	end

	local speed = State.Humanoid.WalkSpeed
	local start_pos = State.Root.Position

	local now = os.clock()
	local nearest

	for pos, data in Bucket do
		if GetField(pos, data, Bucket, pos) ~= field then
			continue
		end

		if background then
			if _G.dev then
				print("background combo", pos, data.End - now)
			end
			local dx = pos.X - start_pos.X
			local dz = pos.Z - start_pos.Z
			local distance = dx * dx + dz * dz

			local travel = math.sqrt(distance) / speed
			local arrival = now + travel

			if data.End - arrival > 1 then
				continue
			end
		end

		if context.Avoid and Hit(context.Avoid, start_pos, pos) then
			continue
		end

		nearest = pos
		break
	end

	if not nearest then
		return true
	end

	return Farm(context, Bucket, nearest, 64, background)
end, true, { "Loot", "NoWait" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/falling/farm"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local ConfigValues = __ATLAS_REQUIRE("@s/core/config").Values
local GlideTo = __ATLAS_REQUIRE("@s/movement/tween").GlideTo
local RunService = __ATLAS_REQUIRE("@s/services").RunService
local PreRender = RunService.PreRender
local Heartbeat = RunService.Heartbeat
local Kinematics = __ATLAS_REQUIRE("@s/movement/pathfinding/kinematics")

local STUCK_WINDOW = 0.35

return function(
	context,
	bucket,
	target,
	range_sq,
	disable_movement
)
	local root, humanoid = State.Root, State.Humanoid
	local base_r = math.sqrt(math.max(range_sq, 1))
	local eff_r_sq = base_r * base_r
	local tx, tz = target.X, target.Z

	local start = os.clock()
	local win_dt = 0
	local win_start_dist = nil
	local last_move_scale = 1.0
	local position = root.Position

	while true do
		if context.Cancelled or context.Cancelled2 or not bucket[target] then
			return false
		end

		local dx = tx - position.X
		local dz = tz - position.Z
		local distance = dx * dx + dz * dz
		local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)

		if distance < eff_r_sq then
			break
		end

		if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true then
			local stand_y = if State.FieldPosition then State.FieldPosition.Y + 3.0 else position.Y
			local ok = GlideTo(
				Vector3.new(tx, stand_y, tz),
				ConfigValues["tween_speed"],
				function()
					return context.Cancelled == true or context.Cancelled2 == true or not bucket[target]
				end,
				nil,
				true
			)
			if not ok then
				return false
			end
			position = root.Position
			continue
		end

		if distance > 1e-4 then
			local dist = math.sqrt(distance)
			local scale = 1.0
			if ws > 65 then
				local brake_d = math.clamp((ws - 55) * 0.1, 3.0, 6.0)
				if dist < brake_d then
					local min_scale = math.clamp(58 / ws, 0.35, 1.0)
					local t = math.clamp((dist - 2.0) / math.max(brake_d - 2.0, 1.0), 0, 1)
					scale = min_scale + (1.0 - min_scale) * t
				end
			end
			local inv = scale / dist
			humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
			last_move_scale = scale
		else
			humanoid:Move(Vector3.zero, false)
			last_move_scale = 0
		end
		local dt = PreRender:Wait()

		position = root.Position
		if os.clock() - start > 0.2 then
			if win_start_dist == nil then
				local cdx = tx - position.X
				local cdz = tz - position.Z
				win_start_dist = math.sqrt(cdx * cdx + cdz * cdz)
				win_dt = 0
			else
				win_dt += dt
				if win_dt >= STUCK_WINDOW then
					local cdx = tx - position.X
					local cdz = tz - position.Z
					local cur_dist = math.sqrt(cdx * cdx + cdz * cdz)
					local expected = math.max(1.0, ws * math.max(last_move_scale, 0.2) * 0.12) * win_dt
					if (win_start_dist - cur_dist) < expected then
						return true
					end
					win_start_dist = cur_dist
					win_dt = 0
				end
			end
		else
			win_start_dist = nil
			win_dt = 0
		end
	end

	while not context.Cancelled and not context.Cancelled2 and bucket[target] do
		local cur = root.Position
		local hdx, hdz = tx - cur.X, tz - cur.Z
		local hdist_sq = hdx * hdx + hdz * hdz
		if hdist_sq > eff_r_sq then
			local hdist = math.sqrt(hdist_sq)
			local ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
			local scale = 1.0
			if ws > 65 then
				local brake_d = math.clamp((ws - 55) * 0.1, 3.0, 6.0)
				if hdist < brake_d then
					local min_scale = math.clamp(58 / ws, 0.35, 1.0)
					local t = math.clamp((hdist - 2.0) / math.max(brake_d - 2.0, 1.0), 0, 1)
					scale = min_scale + (1.0 - min_scale) * t
				end
			end
			local inv = scale / hdist
			humanoid:Move(Vector3.new(hdx * inv, 0, hdz * inv), false)
			PreRender:Wait()
		elseif disable_movement then
			humanoid:Move(Vector3.zero, false)
			PreRender:Wait()
		else
			humanoid:Move(Vector3.zero, false)
			Heartbeat:Wait()
		end
	end

	return true
end
end

__ATLAS_MODS["@s/tasks/farm/falling/route"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local State = __ATLAS_REQUIRE("@s/state")
local Farm = __ATLAS_REQUIRE("@s/tasks/farm/falling/farm")
local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")







local function distance(from, to)
	local dx, dz = to.X - from.X, to.Z - from.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function can_arrive(target, arrival, background)
	return arrival < target.ArriveTime and (not background or target.EndTime - arrival <= 1)
end

local function better_route(catches, finish, other_catches, other_finish)
	return catches > other_catches or (catches == other_catches and finish < other_finish)
end

local function sort_by_end_time(a, b)
	return a.EndTime < b.EndTime
end

return function(
	context,
	bucket,
	field,
	fall_dur,
	range_sq,
	check_range,
	background,
	priority
)
	local range = math.sqrt(range_sq)

	while not context.Cancelled and not context.Cancelled2 do
		local start_pos = State.Root.Position
		local walk_speed = State.Humanoid.WalkSpeed

		local now = os.clock()
		local avoid = context.Avoid
		local targets = {}

		for pos, data in bucket do
			local arrive_time = math.min(data.Start + fall_dur, data.End)
			if arrive_time <= now or (check_range and not CheckRange(pos, context.Origin, context.Range)) then
				continue
			end

			if GetField(pos, data, bucket, pos) == field then
				targets[#targets + 1] = { Pos = pos, ArriveTime = arrive_time, EndTime = data.End }
			end
		end

		local total = #targets
		if total == 0 then
			return true
		end
		if total > 1 then
			table.sort(targets, sort_by_end_time)
		end

		local best_catches, best_finish, best_arrival = 0, math.huge, math.huge

		local catches_from = table.create(total, 1)
		local finish_from = table.create(total, 0)
		local best_pos = nil

		for i = total, 1, -1 do
			local target = targets[i]
			local pos = target.Pos

			local route_finish = target.EndTime
			local route_catches = 1

			if walk_speed > 0 then
				for j = i + 1, total do
					local next_stop = targets[j]
					if next_stop.ArriveTime <= target.EndTime then
						continue
					end

					local extended_catches = 1 + catches_from[j]
					local extended_finish = finish_from[j]

					if not better_route(extended_catches, extended_finish, route_catches, route_finish) then
						continue
					end

					local dist = distance(pos, next_stop.Pos)
					local arrive_time = target.EndTime + dist / walk_speed

					if
						not can_arrive(next_stop, arrive_time, background)
						or avoid and Hit(avoid, pos, next_stop.Pos)
					then
						continue
					end

					route_catches = extended_catches
					route_finish = extended_finish
				end
			end

			catches_from[i] = route_catches
			finish_from[i] = route_finish

			if better_route(best_catches, best_finish, route_catches, route_finish) then
				continue
			end

			local tied = best_catches == route_catches and best_finish == route_finish
			local dist = distance(start_pos, pos)

			local arrive_time = if dist < range
				then now
				elseif walk_speed > 0 then now + (dist - range + 0.1) / walk_speed
				else math.huge

			if
				not can_arrive(target, arrive_time, background)
				or (tied and arrive_time >= best_arrival)
				or avoid and Hit(avoid, start_pos, pos)
			then
				continue
			end

			best_pos = pos
			best_catches = route_catches
			best_finish = route_finish
			best_arrival = arrive_time
		end

		if not best_pos then
			return true
		end

		if priority then
			context.Priority = priority
		end

		if not Farm(context, bucket, best_pos, range_sq, background) then
			return false
		end
	end

	return true
end
end

__ATLAS_MODS["@s/tasks/farm/get_field"] = function()
local FindField = __ATLAS_REQUIRE("@s/movement/field").Find

return function(pos, data, bucket, id)
	if data.Field then
		return data.Field
	end

	local field = FindField(pos)

	if not field then
		if _G.dev then
			warn(`Failed to find field for {pos}`)
		end

		bucket[id] = nil
	end

	data.Field = field
	return field
end
end

__ATLAS_MODS["@s/tasks/farm/particles/21.petals"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.State
local ConfigValues = Config.Values

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Bucket = Items.Field
local Movement = __ATLAS_REQUIRE("@s/movement")
local FarmParticle = Movement.FarmParticle
local Tween = __ATLAS_REQUIRE("@s/movement/tween")
local GlideTo = Tween.GlideTo
local HoldAt = Tween.HoldAt

local Services = __ATLAS_REQUIRE("@s/services")
local Heartbeat = Services.RunService.Heartbeat

local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local CATCH_CUSHION = 1.0 -- seconds before landing to arrive and hold
local MIN_INTERCEPT_WINDOW = 1.45 -- begin moving once petal is within final 1.45s of fall
local POST_LAND_GRACE = 0.18 -- wait slightly past Duration for server PetalCollected replication
local CATCH_RADIUS = 2.25
local CATCH_RADIUS_SQ = CATCH_RADIUS * CATCH_RADIUS

Manager.Add("petals", function(context)
	if not (StateConfig.petals or StateConfig.blooms or StateConfig.quest_petals) then
		return true
	end

	local field_name = State.FieldName
	local field = if field_name then Bucket[field_name] else nil
	local bucket = if field then field.Petal else nil

	if not bucket or not next(bucket) then
		return true
	end

	local root = State.Root
	local humanoid = State.Humanoid
	if not root or not humanoid then
		return false
	end

	local start_pos = root.Position
	local sx, sz = start_pos.X, start_pos.Z
	local now = os.clock()
	local use_tween = ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true
	local speed = if use_tween
		then math.clamp(if type(ConfigValues["tween_speed"]) == "number" then ConfigValues["tween_speed"] else 65, 16, 200)
		else math.max(humanoid.WalkSpeed, 16)

	local best_key = nil
	local best_pos = nil
	local best_end = math.huge
	local best_dist = math.huge
	local best_id = nil

	for key, entry in pairs(bucket) do
		local pos
		local end_time
		local petal_id = nil
		if type(entry) == "table" then
			local e = entry
			pos = e.Pos
			end_time = e.End
			petal_id = e.ID
		else
			pos = key
			end_time = entry
		end

		if not pos or not end_time or end_time + POST_LAND_GRACE <= now then
			bucket[key] = nil
			if petal_id ~= nil and Items.PetalsIdMap then
				Items.PetalsIdMap[petal_id] = nil
			end
			continue
		end

		if not CheckRange(pos, context.Origin, context.Range) or context.Avoid and Hit(context.Avoid, start_pos, pos) then
			continue
		end

		local dx = pos.X - sx
		local dz = pos.Z - sz
		local dist = math.sqrt(dx * dx + dz * dz)
		local eta = dist / speed
		local remaining = end_time - now

		-- Skip petals already mathematically unreachable before landing
		if eta > remaining + 0.1 then
			continue
		end

		-- Don't freeze under empty sky while petal is still launching 25 studs high; intercept in final descent window
		if remaining > math.max(eta + CATCH_CUSHION, MIN_INTERCEPT_WINDOW) then
			continue
		end

		-- Schedule by soonest landing time (tie-break within 0.2s by closest distance)
		if end_time < best_end - 0.2 or (math.abs(end_time - best_end) <= 0.2 and dist < best_dist) then
			best_key = key
			best_pos = pos
			best_end = end_time
			best_dist = dist
			best_id = petal_id
		end
	end

	if not best_pos or best_key == nil then
		return true
	end

	local stand_y = if State.FieldPosition then State.FieldPosition.Y + 3.0 else start_pos.Y
	local catch_pos = Vector3.new(best_pos.X, stand_y, best_pos.Z)
	local is_done = function()
		return context.Cancelled == true
			or context.Cancelled2 == true
			or bucket[best_key] == nil
			or (best_id ~= nil and Items.PetalsIdMap ~= nil and Items.PetalsIdMap[best_id] == nil)
	end

	-- 1. Glide flat to landing GoalPos WITHOUT deleting the petal prematurely
	if use_tween then
		if GlideTo then
			GlideTo(catch_pos, speed, is_done, nil, true)
		end
	else
		FarmParticle(best_pos, CATCH_RADIUS, bucket, best_key, false)
	end

	if is_done() then
		return false
	end

	-- 2. Stand & catch at GoalPos until BSS server fires PetalCollected or petal finishes falling
	local hold_time = math.max(0.05, (best_end + POST_LAND_GRACE) - os.clock())
	if use_tween and HoldAt then
		HoldAt(catch_pos, hold_time, is_done, true)
	else
		local deadline = os.clock() + hold_time
		local gx, gz = best_pos.X, best_pos.Z
		while os.clock() < deadline and not is_done() do
			local cur = root.Position
			local cdx, cdz = gx - cur.X, gz - cur.Z
			local cd_sq = cdx * cdx + cdz * cdz
			if cd_sq > CATCH_RADIUS_SQ then
				local inv = 1 / math.sqrt(cd_sq)
				humanoid:Move(Vector3.new(cdx * inv, 0, cdz * inv), false)
			else
				humanoid:Move(Vector3.zero, false)
			end
			Heartbeat:Wait()
		end
		pcall(function()
			humanoid:Move(Vector3.zero, false)
		end)
	end

	-- Clean up only after petal actually landed (or already cleared by PetalCollected)
	if bucket[best_key] ~= nil and os.clock() >= best_end + 0.1 then
		bucket[best_key] = nil
		if best_id ~= nil and Items.PetalsIdMap then
			Items.PetalsIdMap[best_id] = nil
		end
	end

	-- Return false so run_fallback() loops immediately to catch the next landing petal instead of detouring to 34.flower
	return false
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/particles/27.blooms"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Bucket = __ATLAS_REQUIRE("@s/listeners/state").Items.Bloom
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle
local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo
local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local BLOOM_FARM_RANGE = 16
local BLOOM_FARM_RANGE_SQ = BLOOM_FARM_RANGE * BLOOM_FARM_RANGE

local function get_live_plant_pos(plant)
	if plant:IsA("Model") then
		local primary = plant.PrimaryPart or plant:FindFirstChild("CorePart")
		if primary and primary:IsA("BasePart") then
			return primary.Position
		end
		local ok, cf = pcall(plant.GetPivot, plant)
		if ok and cf then
			return cf.Position
		end
	elseif plant:IsA("BasePart") then
		return plant.Position
	end
	return nil
end

local function sync_live_blooms()
	local happenings = if workspace then workspace:FindFirstChild("Happenings") else nil
	local folder = if happenings then happenings:FindFirstChild("PoppablePlants") else nil
	if not folder then
		return
	end
	for _, child in folder:GetChildren() do
		if not Bucket[child] then
			local pos = get_live_plant_pos(child)
			if pos then
				Bucket[child] = { Position = pos }
			end
		end
	end
end

Manager.Add("blooms", function(context)
	if not (StateConfig.blooms or StateConfig.quest_near_blooms) then
		return true
	end

	-- stylua: ignore start
	local field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	if
		StateConfig.scorching and GetBuffInfo("Scorching Star Aura")
		or StateConfig.pop_star and GetBuffInfo("Pop Star Aura")
		or StateConfig.gummy_star and GetBuffInfo("Gummy Star Aura")
	then
		return true
	end

	if not next(Bucket) then
		sync_live_blooms()
		if not next(Bucket) then
			return true
		end
	end

	local root = State.Root
	local start_pos = root.Position
	local nearest = nil
	local nearestd = nil

	for i, data in pairs(Bucket) do
		if typeof(i) == "Instance" and (i).Parent == nil then
			Bucket[i] = nil
			continue
		end

		local pos = if data then data.Position else nil
		if not pos then
			Bucket[i] = nil
			continue
		end

		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		local dx = pos.X - start_pos.X
		local dz = pos.Z - start_pos.Z
		local distance = dx * dx + dz * dz

		if nearestd and distance >= nearestd or context.Avoid and Hit(context.Avoid, start_pos, pos) then
			continue
		end

		nearest = pos
		nearestd = distance
	end

	if nearest then
		context.Origin = nearest
		context.Range = BLOOM_FARM_RANGE

		if nearestd and nearestd > BLOOM_FARM_RANGE_SQ then
			FarmParticle(nearest, 10)
		end
	end

	return true
end, true, { "Avoid", "Loot", "Range", "Origin" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/particles/29.bubbles"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Bucket = __ATLAS_REQUIRE("@s/listeners/state").Items.Bubble
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle
local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo

local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

Manager.Add("bubbles", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.bubbles = nil
		return true
	end

	-- stylua: ignore start
	local field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	if
		not StateConfig.bubbles
		and not (StateConfig.pop_star and (GetBuffInfo("Pop Star Aura") or GetBuffInfo("Tidal Surge")))
	then
		return true
	end

	local root = State.Root
	local start_pos = root.Position

	local id
	local nearest, nearestd

	for i, data in Bucket do
		local pos = data.Position

		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		local dx = pos.X - start_pos.X
		local dz = pos.Z - start_pos.Z
		local distance = dx * dx + dz * dz

		if
			nearestd and distance >= nearestd
			or not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		id = i
		nearest = pos
		nearestd = distance
	end

	return if nearest and id then FarmParticle(nearest, 8.5, Bucket, id, true) else true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/particles/33.leaves"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Bucket = __ATLAS_REQUIRE("@s/listeners/state").Items.Leaves
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle
local RunService = __ATLAS_REQUIRE("@s/services").RunService

local CheckOverlap = __ATLAS_REQUIRE("@s/tasks/farm/avoid/31.overlap")
local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")

local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

Manager.Add("leaves", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.leaves = nil
		return true
	end

	-- stylua: ignore start
	local field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	local root = State.Root
	local start_pos = root.Position

	local id
	local nearest, nearestd

	for i, data in Bucket do
		local pos = i.Position

		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		local dx = pos.X - start_pos.X
		local dz = pos.Z - start_pos.Z
		local distance = dx * dx + dz * dz

		if
			nearestd and distance >= nearestd
			or not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		if context.Loot or context.Avoid or not StateConfig.balloons and not StateConfig.marks or CheckOverlap(pos) then
			id = i
			nearest = pos
			nearestd = distance
		end
	end

	if not nearest then
		return true
	end

	if not FarmParticle(nearest, 4, Bucket, id) then
		return false
	end

	while not context.Cancelled and not context.Cancelled2 and id and Bucket[id] do
		RunService.Heartbeat:Wait()
	end

	return true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/plane/26.clouds"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Bucket = __ATLAS_REQUIRE("@s/listeners/state").Items.Cloud
local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle
local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo

local function has_boost()
	local now = os.time()
	local started = GetBuffInfo("Cloud Boost")

	if started and now - started < 3 then
		return true
	end

	local start = GetBuffInfo("Cloud Boost+")
	return start ~= nil and now - start < 3
end

Manager.Add("clouds", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.clouds = nil
		return true
	end

	-- stylua: ignore start
	local field = State.FieldName
	if not field or has_boost() then return true end
	-- stylua: ignore end

	local root = State.Root
	local start_pos = root.Position

	local id
	local nearest, nearestd

	for i, data in Bucket do
		local pos = data.Plane.Position

		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		local dx = pos.X - start_pos.X
		local dz = pos.Z - start_pos.Z
		local distance = dx * dx + dz * dz

		if
			nearestd and distance >= nearestd
			or not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		id = i
		nearest = data.Plane
		nearestd = distance
	end

	return if nearest and id then FarmParticle(nearest, 8, Bucket, id, nil, nil, true, true) else true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/plane/28.fuzzbombs"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local Bucket = __ATLAS_REQUIRE("@s/listeners/state").Items.Fuzzbomb
local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle

Manager.Add("fuzzbombs", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.fuzzbombs = nil
		return true
	end

	local root = State.Root
	local start_pos = root.Position

	-- stylua: ignore start
	local field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	local id
	local nearest, nearestd

	for i, data in Bucket do
		local pos = data.Plane.Position

		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		local dx = pos.X - start_pos.X
		local dz = pos.Z - start_pos.Z
		local distance = dx * dx + dz * dz

		if
			nearestd and distance >= nearestd
			or not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		id = i
		nearest = data.Plane
		nearestd = distance
	end

	return if nearest and id then FarmParticle(nearest, 2, Bucket, id, true, nil, true) else true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/red/13.xflame"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Bucket = Items.Flame

local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo
local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle

local RANGE = 15
local RANGE_SQ = RANGE * RANGE

Manager.Add("xflame", function(context)
	local field = State.FieldName
	local field_pos = State.FieldPosition
	local field_size = State.FieldSize

	if not field or not field_pos or not field_size then
		return false
	end

	local _, scorching = GetBuffInfo("Scorching Star Aura")
	if not scorching or StateConfig.scorching_score ~= 0 and scorching > StateConfig.scorching_score then
		return true
	end

	-- Maintain precision if <20s left
	local started, combo = GetBuffInfo("Precision")
	local maintain = started and StateConfig.precise and combo == 10 and os.time() - started > 40

	if maintain then
		-- Farm Precise Targets
		if Manager.EnabledTasks.precise then
			local bucket = Items.Precise
			local collected = Items.PreciseCollected

			if not next(bucket) then
				Manager.EnabledTasks.preciseavoid = nil
				Manager.EnabledTasks.precisemaintain = nil
				Manager.EnabledTasks.precise = nil
			else
				local speed = State.Humanoid.WalkSpeed
				local speed_sq = speed * speed
				local now = os.clock()
				local start_pos = State.Root.Position
				local sx, sz = start_pos.X, start_pos.Z

				local id
				local nearest, nearestd

				for i, instance in bucket do
					if instance.Touched or instance.Field ~= field or collected[i] then
						continue
					end

					local pos = instance.Position
					local dx = pos.X - sx
					local dz = pos.Z - sz
					local distance = dx * dx + dz * dz

					if instance.End - now - 0.5 < distance / speed_sq then
						continue
					end

					if nearestd and distance >= nearestd or context.Avoid and Hit(context.Avoid, start_pos, pos) then
						continue
					end

					id = i
					nearest = pos
					nearestd = distance
				end

				if nearest then
					FarmParticle(nearest, 6, bucket, id, nil, true)
					return false
				end
			end
		end

		-- Farm Target Practice Tokens
		local bucket = Items.Field[field]
		if not bucket then
			return false
		end

		local bucket_buff = bucket.BuffToken
		local start_pos = State.Root.Position

		local id
		local nearest, nearestd

		for i, data in bucket_buff do
			local pos = data.Pos
			if data.Name ~= "Precision" or not context.IgnoreHeight and math.abs(pos.Y - start_pos.Y) > 6 then
				continue
			end

			local dx = pos.X - start_pos.X
			local dz = pos.Z - start_pos.Z
			local distance = dx * dx + dz * dz

			if nearestd and distance >= nearestd or context.Avoid and Hit(context.Avoid, start_pos, pos) then
				continue
			end

			id = i
			nearest = pos
			nearestd = distance
		end

		if nearest and not FarmParticle(nearest, 4, bucket_buff, id, true) then
			return true
		end
	end

	local ax = {}
	local az = {}
	local allowed_count = 0
	local min_fx, max_fx = math.huge, -math.huge
	local min_fz, max_fz = math.huge, -math.huge

	for pos, data in Bucket do
		-- stylua: ignore
		if GetField(pos, data, Bucket, pos) ~= field
			or not CheckRange(pos, context.Origin, context.Range)
		then
			continue
		end

		local fx, fz = pos.X, pos.Z
		allowed_count += 1
		ax[allowed_count] = fx
		az[allowed_count] = fz
		if fx < min_fx then
			min_fx = fx
		end
		if fx > max_fx then
			max_fx = fx
		end
		if fz < min_fz then
			min_fz = fz
		end
		if fz > max_fz then
			max_fz = fz
		end
	end

	if allowed_count == 0 then
		return true
	end

	local start_pos = State.Root.Position
	local start_pos_y = start_pos.Y
	local avoid = context.Avoid

	local half_x = field_size.X * 0.5
	local half_z = field_size.Z * 0.5
	local base_x = field_pos.X - half_x
	local base_z = field_pos.Z - half_z
	local x_start = base_x + math.max(0, math.ceil((min_fx - RANGE - base_x) / 3)) * 3
	local x_end = math.min(field_pos.X + half_x, max_fx + RANGE)
	local z_start = base_z + math.max(0, math.ceil((min_fz - RANGE - base_z) / 3)) * 3
	local z_end = math.min(field_pos.Z + half_z, max_fz + RANGE)

	local best_count = 0
	local best_dist = math.huge
	local best_x = nil
	local best_z = 0

	for x = x_start, x_end, 3 do
		for z = z_start, z_end, 3 do
			local count = 0
			local dist = 0

			for i = 1, allowed_count do
				local dx = ax[i] - x
				local dz = az[i] - z
				local distance = dx * dx + dz * dz

				if distance <= RANGE_SQ then
					count += 1
					dist += distance
				end
			end

			if
				count > 0
				and (count > best_count or (count == best_count and dist < best_dist))
				and not (avoid and Hit(avoid, start_pos, Vector3.new(x, start_pos_y, z)))
			then
				best_dist = dist
				best_count = count
				best_x = x
				best_z = z
			end
		end
	end

	return if best_x then FarmParticle(Vector3.new(best_x, 0, best_z), 5) else true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/red/14.xflamelineup"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Bucket = Items.Precise

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle
local WaitWhile = __ATLAS_REQUIRE("@s/services").WaitWhile

Manager.Add("xflamelineup", function(context)
	local field = State.FieldName
	local field_pos = State.FieldPosition

	if not field or not field_pos then
		return false
	end

	local xflame = Items.XFlame
	local scorching = Items.Scorching

	-- stylua: ignore
	if
		not xflame or xflame < 18
		or not Items.ScorchingActive and (not scorching or scorching < StateConfig.xflame_tokens)
	then
		return true
	end

	local range = if xflame >= 22 then 30 else 40
	context.Range = range

	context.Origin = field_pos
	context.XFlame = true

	if not Manager.EnabledTasks.precise then
		return true
	end

	if not next(Bucket) then
		Manager.EnabledTasks.preciseavoid = nil
		Manager.EnabledTasks.precisemaintain = nil
		Manager.EnabledTasks.precise = nil
		return false
	end

	-- Farm nearest target crosshair to the center for token link
	local speed = State.Humanoid.WalkSpeed
	local start_pos = State.Root.Position

	local id
	local nearest, nearestd

	for i, instance in Bucket do
		if instance.Field ~= field then
			continue
		end

		local pos = instance.Position
		local dx = pos.X - field_pos.X
		local dz = pos.Z - field_pos.Z
		local distance = dx * dx + dz * dz

		if instance.End - os.clock() - 0.5 < distance / (speed * speed) then
			continue
		end

		if
			nearestd and distance >= nearestd
			or distance > range * range
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		id = i
		nearest = pos
		nearestd = distance
	end

	if not nearest or not FarmParticle(nearest, 6, Bucket, id, nil, true) then
		return true
	end

	WaitWhile(function()
		return not context.Cancelled and not context.Cancelled2 and id ~= nil and Bucket[id] ~= nil
	end, 4)

	return true
end, true, { "Avoid", "Loot", "Range", "Origin" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/red/15.preciseavoid"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Collected = Items.PreciseCollected
local Group = Items.PreciseGroup
local Bucket = Items.Precise

local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local Services = __ATLAS_REQUIRE("@s/services")
local CoreStats = Services.LocalPlayer.CoreStats
local Capacity = CoreStats.Capacity
local Pollen = CoreStats.Pollen

Manager.Add("preciseavoid", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.preciseavoid = nil
		Manager.EnabledTasks.precisemaintain = nil
		Manager.EnabledTasks.precise = nil
		return false
	end

	-- stylua: ignore start
	local field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	local convert = StateConfig.convert_precise_stand
		and Pollen.Value / Capacity.Value * 100 >= StateConfig.convert_precise_stand_at

	if not StateConfig.precise and not convert then
		return true
	end

	local started, combo = GetBuffInfo("Precision")

	-- Collect all 3 targets during scorching
	local scorching_collect_all = if StateConfig.scorching then GetBuffInfo("Scorching Star Aura") else nil

	-- Collect mark if <3 during scorching
	if scorching_collect_all then
		local count = 0
		for _ in Items.PreciseMark do
			count += 1
		end

		if count < 3 then
			scorching_collect_all = false
		end
	end

	-- Collect mark if not scorching and combo 10 and <30s since precision started
	local collectmark = started
		and not scorching_collect_all
		and StateConfig.precise_mark
		and combo == 10
		and os.time() - started < 30

	local speed = State.Humanoid.WalkSpeed
	local start_pos = State.Root.Position

	local id, nearest_action
	local nearest, nearestd

	for i, instance in Bucket do
		if instance.Touched or instance.Field ~= field or Collected[i] then
			continue
		end

		local action = "Collect"
		if collectmark then
			action = nil
			local group_amount = 0
			local group = Group[i]

			for instance2, group2 in Group do
				if group == group2 then
					group_amount += 1
					local target = Bucket[instance2]

					if target and not target.Mark and target.Touched then
						action = "Collect"
					end
				end
			end

			if not action then
				if group_amount == 3 and instance.Mark then
					action = "Purple"
				else
					local avoid = context.Avoid or {}
					context.Avoid = avoid

					avoid[instance.Position] = 8
				end
			end
		end

		if action then
			local pos = instance.Position
			local dx = pos.X - start_pos.X
			local dz = pos.Z - start_pos.Z
			local distance = dx * dx + dz * dz

			if instance.End - os.clock() - 0.5 < distance / (speed * speed) then
				continue
			end

			if
				nearestd and distance >= nearestd
				or context.XFlame and not CheckRange(pos, context.Origin, context.Range)
				or context.Avoid and Hit(context.Avoid, start_pos, pos)
			then
				continue
			end

			id = i
			nearest = pos
			nearestd = distance
			nearest_action = action
		end
	end

	if id and nearest_action and nearest then
		context.Precise = {
			ID = id,
			Action = nearest_action,
			Pos = nearest,
		}
	end

	return true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/red/16.precisemaintain"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo

Manager.Add("precisemaintain", function(context)
	if not context.Precise then
		return true
	end

	local started, combo = GetBuffInfo("Precision")
	if started and combo and combo >= 10 and os.time() - started <= 40 then
		return true
	end

	for _, entry in Manager.Fallback do
		if entry.Name == "precise" then
			State.Task2 = entry
			return entry.FN(context)
		end
	end

	return true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/red/18.precise"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Bucket = Items.Precise
local Collected = Items.PreciseCollected
local Marks = Items.Mark
local PreciseMarks = Items.PreciseMark

local GetMesh = __ATLAS_REQUIRE("@s/movement/pathfinding/mesh_cache")
local GetPath = __ATLAS_REQUIRE("@s/movement/pathfinding").GetPath
local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo

local Services = __ATLAS_REQUIRE("@s/services")
local RunService = Services.RunService
local Heartbeat = RunService.Heartbeat
local WaitWhile = Services.WaitWhile

local CoreStats = Services.LocalPlayer.CoreStats
local Capacity = CoreStats.Capacity
local Pollen = CoreStats.Pollen

Manager.Add("precise", function(context)
	local data = context.Precise
	if not data then
		return true
	end

	local convert = StateConfig.convert_precise_stand
		and Pollen.Value / Capacity.Value * 100 >= StateConfig.convert_precise_stand_at

	local id = data.ID
	local nearest = data.Pos

	if data.Action == "Purple" then
		local field_pos = State.FieldPosition
		local field_size = State.FieldSize

		if not field_pos or not field_size then
			return true
		end

		local mesh = GetMesh(field_pos, field_size, context.Avoid)
		local waypoints = GetPath(State.Root.Position, nearest, nil, mesh.Waypoints, mesh.Connections)

		if context.Cancelled or context.Cancelled2 then
			return false
		elseif not waypoints then
			local console = assert(State.Console)
			console.Warn("No path to precise found")

			Collected[id] = true
			return false
		else
			for _, point in ipairs(waypoints) do
				if not FarmParticle(point.Position, 4, Bucket, id) then
					return false
				end
			end

			convert = StateConfig.convert_precise_stand
				and Pollen.Value / Capacity.Value * 100 >= StateConfig.convert_precise_stand_at

			Collected[id] = true

			if
				convert
				or (StateConfig.convert_precise_stand or StateConfig.precise_mark_stand)
					and not GetBuffInfo("Scorching Star Aura")
			then
				context.Priority = Manager.Priorities.preciseavoid
				local end_time = os.clock() + 4

				while not context.Cancelled and not context.Cancelled2 and Bucket[id] and os.clock() < end_time do
					Heartbeat:Wait()
				end
			end

			return true
		end
	elseif StateConfig.precise_mark_stand and not GetBuffInfo("Scorching Star Aura") and next(PreciseMarks) then
		local rpos = State.Root.Position
		local rx, ry, rz = rpos.X, rpos.Y, rpos.Z
		local nearest_mark_pos = nil
		local best_dist_sq = math.huge
		for mark_id in PreciseMarks do
			local mark = Marks[mark_id]
			if mark and mark.Position then
				local mpos = mark.Position
				local dx, dy, dz = mpos.X - rx, mpos.Y - ry, mpos.Z - rz
				local d_sq = dx * dx + dy * dy + dz * dz
				if d_sq < best_dist_sq then
					best_dist_sq = d_sq
					nearest_mark_pos = mpos
				end
			end
		end
		if nearest_mark_pos and FarmParticle(nearest_mark_pos, 4, Bucket, id, nil, true) then
			context.Priority = Manager.Priorities.preciseavoid
			WaitWhile(function()
				return not context.Cancelled
					and not context.Cancelled2
					and next(PreciseMarks) ~= nil
					and not GetBuffInfo("Scorching Star Aura")
			end, 3)
			return true
		end
	elseif convert then
		-- stylua: ignore start
		local field = State.FieldName
		if not field then return false end
		-- stylua: ignore end

		local root = State.Root
		local speed = State.Humanoid.WalkSpeed
		local speed_sq = speed * speed
		local end_time = os.clock() + 4

		while nearest and os.clock() < end_time and Heartbeat:Wait() do
			if not FarmParticle(nearest, 6, Bucket, id, nil, true) then
				return false
			end

			local rpos = root.Position
			local rx, rz = rpos.X, rpos.Z
			local now = os.clock()
			local avoid = context.Avoid
			local valid, amount = 0, 0
			local id2, nearest2, nearestd2

			for i, instance in Bucket do
				amount += 1

				if
					not instance.Touched
					and instance.Field == field
					and not Collected[i]
					and not (avoid and Hit(avoid, rpos, instance.Position))
				then
					local ipos = instance.Position
					local dx = ipos.X - rx
					local dz = ipos.Z - rz
					local distance = dx * dx + dz * dz

					if instance.End - now - 0.5 < distance / speed_sq then
						continue
					end

					valid += 1
					if not nearestd2 or distance < nearestd2 then
						nearest2 = ipos
						nearestd2 = distance
						id2 = i
					end
				end
			end

			if amount > 2 and valid == 0 then
				context.Priority = Manager.Priorities.preciseavoid

				WaitWhile(function()
					return not context.Cancelled and not context.Cancelled2 and id ~= nil and Bucket[id] ~= nil
				end, 4)

				return true
			else
				nearest = nearest2
				id = id2
			end
		end
	elseif not FarmParticle(nearest, 6, Bucket, id, nil, true) then
		return true
	end

	return true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/red/30.flames"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Bucket = __ATLAS_REQUIRE("@s/listeners/state").Items.Flame
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local GetField = __ATLAS_REQUIRE("@s/tasks/farm/get_field")
local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo
local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle

local RANGE = 15
local RANGE_SQ = RANGE * RANGE

Manager.Add("flames", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.flames = nil
		return true
	end

	local field = State.FieldName
	local field_pos = State.FieldPosition
	local field_size = State.FieldSize

	if not field or not field_pos or not field_size then
		return false
	end

	local flame = if StateConfig.flames then GetBuffInfo("Flame Heat") else nil
	local _, scorching

	if StateConfig.scorching then
		_, scorching = GetBuffInfo("Scorching Star Aura")
	end

	if
		(not flame or os.time() - flame <= 4)
		and (not scorching or StateConfig.scorching_score ~= 0 and scorching >= StateConfig.scorching_score)
	then
		return true
	end

	local ax = {}
	local az = {}
	local allowed_count = 0
	local min_fx, max_fx = math.huge, -math.huge
	local min_fz, max_fz = math.huge, -math.huge

	for pos, data in Bucket do
		-- stylua: ignore
		if GetField(pos, data, Bucket, pos) ~= field
			or not CheckRange(pos, context.Origin, context.Range)
		then
			continue
		end

		local fx, fz = pos.X, pos.Z
		allowed_count += 1
		ax[allowed_count] = fx
		az[allowed_count] = fz
		if fx < min_fx then
			min_fx = fx
		end
		if fx > max_fx then
			max_fx = fx
		end
		if fz < min_fz then
			min_fz = fz
		end
		if fz > max_fz then
			max_fz = fz
		end
	end

	if allowed_count == 0 then
		return true
	end

	local half_x = field_size.X * 0.5
	local half_z = field_size.Z * 0.5
	local base_x = field_pos.X - half_x
	local base_z = field_pos.Z - half_z
	local x_start = base_x + math.max(0, math.ceil((min_fx - RANGE - base_x) / 3)) * 3
	local x_end = math.min(field_pos.X + half_x, max_fx + RANGE)
	local z_start = base_z + math.max(0, math.ceil((min_fz - RANGE - base_z) / 3)) * 3
	local z_end = math.min(field_pos.Z + half_z, max_fz + RANGE)

	local best_count = 0
	local best_dist = math.huge
	local best_x = nil
	local best_z = 0

	for x = x_start, x_end, 3 do
		for z = z_start, z_end, 3 do
			local count = 0
			local dist = 0

			for i = 1, allowed_count do
				local dx = ax[i] - x
				local dz = az[i] - z
				local distance = dx * dx + dz * dz

				if distance <= RANGE_SQ then
					count += 1
					dist += distance
				end
			end

			if count > 0 and (count > best_count or (count == best_count and dist < best_dist)) then
				best_dist = dist
				best_count = count
				best_x = x
				best_z = z
			end
		end
	end

	return if best_x then FarmParticle(Vector3.new(best_x, 0, best_z), 5) else true
end, true, { "Loot" })
return nil
end

__ATLAS_MODS["@s/tasks/farm/tokens/24.tokenlink"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Bucket = Items.Field
local TokensIdMap = Items.TokensIdMap
local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle

local CheckRange = __ATLAS_REQUIRE("@s/tasks/farm/check_range")
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

Manager.Add("tokenlink", function(context)
	local field_name = State.FieldName
	local field = if field_name then Bucket[field_name] else nil
	local bucket = if field then field.TokenLink else nil

	if not bucket then
		return false
	end

	local root = State.Root
	local start_pos = root.Position

	local id, nearest
	local nearestd
	local now = os.clock()

	for i, pos in bucket do
		local entry = TokensIdMap and TokensIdMap[i]
		if entry and entry.End and entry.End <= now then
			TokensIdMap[i] = nil
			bucket[i] = nil
			if entry.Bucket2 then entry.Bucket2[i] = nil end
			continue
		end
		if not context.IgnoreHeight and math.abs(pos.Y - start_pos.Y) > 6 then
			continue
		end

		local dx = pos.X - start_pos.X
		local dz = pos.Z - start_pos.Z
		local distance = dx * dx + dz * dz

		if
			nearestd and distance >= nearestd
			or context.XFlame and not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		id = i
		nearest = pos
		nearestd = distance
	end

	return if nearest and id then FarmParticle(nearest, 4, bucket, id, true) else true
end, true, { "IgnorePrio" })

Manager.EnabledTasks.tokenlink = true
return nil
end

__ATLAS_MODS["@s/tasks/farm/tokens/25.prioritytoken"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Bucket = Items.Field
local TokensIdMap = Items.TokensIdMap
local GetBuffTile = __ATLAS_REQUIRE("@s/remotes").GetBuffTile

Manager.Add("prioritytoken", function(context, loot)
	local field = State.FieldName
	local bucket = if field then Bucket[field] else nil

	if not bucket then
		return false
	end

	local root = State.Root
	local start_pos = root.Position
	local sx, sy, sz = start_pos.X, start_pos.Y, start_pos.Z
	local ignore_height = context.IgnoreHeight
	local xflame = context.XFlame
	local avoid = context.Avoid
	local origin = context.Origin
	local range = context.Range
	local has_range = origin ~= nil and range ~= nil
	local ox = if origin then origin.X else 0
	local oz = if origin then origin.Z else 0
	local range_sq = if range then range * range else 0

	local id_bucket
	local id, nearest, nearestd
	local now = os.clock()

	local bucket_loot = bucket.PriorityTokenLoot
	for i, pos in bucket_loot do
		local entry = TokensIdMap and TokensIdMap[i]
		if entry and entry.End and entry.End <= now then
			TokensIdMap[i] = nil
			bucket_loot[i] = nil
			if entry.Bucket1 then entry.Bucket1[i] = nil end
			if entry.Bucket2 then entry.Bucket2[i] = nil end
			continue
		end
		if not ignore_height and math.abs(pos.Y - sy) > 6 then
			continue
		end

		local px, pz = pos.X, pos.Z
		local dx = px - sx
		local dz = pz - sz
		local distance = dx * dx + dz * dz

		if nearestd and distance >= nearestd then
			continue
		end
		if xflame and has_range then
			local rx = px - ox
			local rz = pz - oz
			if rx * rx + rz * rz > range_sq then
				continue
			end
		end
		if avoid and Hit(avoid, start_pos, pos) then
			continue
		end

		id_bucket = bucket_loot
		id = i
		nearest = pos
		nearestd = distance
	end

	if not loot then
		local bucket_token = bucket.PriorityToken
		for i, pos in bucket_token do
			local entry = TokensIdMap and TokensIdMap[i]
			if entry and entry.End and entry.End <= now then
				TokensIdMap[i] = nil
				bucket_token[i] = nil
				if entry.Bucket1 then entry.Bucket1[i] = nil end
				if entry.Bucket2 then entry.Bucket2[i] = nil end
				continue
			end
			if not ignore_height and math.abs(pos.Y - sy) > 6 then
				continue
			end

			local px, pz = pos.X, pos.Z
			local dx = px - sx
			local dz = pz - sz
			local distance = dx * dx + dz * dz

			if nearestd and distance >= nearestd then
				continue
			end
			if xflame and has_range then
				local rx = px - ox
				local rz = pz - oz
				if rx * rx + rz * rz > range_sq then
					continue
				end
			end
			if avoid and Hit(avoid, start_pos, pos) then
				continue
			end

			id_bucket = bucket_token
			id = i
			nearest = pos
			nearestd = distance
		end

		local bucket_buff = bucket.BuffToken
		if next(bucket_buff) ~= nil then
			local now_sec = os.time()
			local nearest_time

			for i, data in bucket_buff do
				local entry = TokensIdMap and TokensIdMap[i]
				if entry and entry.End and entry.End <= now then
					TokensIdMap[i] = nil
					bucket_buff[i] = nil
					continue
				end
				local pos = data.Pos
				if not ignore_height and math.abs(pos.Y - sy) > 6 then
					continue
				end

				local px, pz = pos.X, pos.Z
				local dx = px - sx
				local dz = pz - sz
				local distance = dx * dx + dz * dz

				if nearestd and distance >= nearestd then
					continue
				end

				local tile = GetBuffTile(data.Name)
				local time_left = if tile then (tile.TimerDur - (now_sec - tile.TimerStart)) else 0
				local time_left_p = if tile then (time_left / tile.TimerDur) else 0

				if time_left > 4 or (nearest_time and time_left_p >= nearest_time) then
					continue
				end
				if has_range then
					local rx = px - ox
					local rz = pz - oz
					if rx * rx + rz * rz > range_sq then
						continue
					end
				end
				if avoid and Hit(avoid, start_pos, pos) then
					continue
				end

				nearest_time = time_left_p
				id_bucket = bucket_buff
				id = i
				nearest = pos
				nearestd = distance
			end
		end
	end

	return if nearest and id then FarmParticle(nearest, 4, id_bucket, id, true) else true
end, true, { "IgnorePrio" })

Manager.EnabledTasks.prioritytoken = true
return nil
end

__ATLAS_MODS["@s/tasks/farm/tokens/32.token"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Bucket = Items.Field
local TokensIdMap = Items.TokensIdMap
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local CheckOverlap = __ATLAS_REQUIRE("@s/tasks/farm/avoid/31.overlap")

local FarmParticle = __ATLAS_REQUIRE("@s/movement").FarmParticle
local Hit = __ATLAS_REQUIRE("@s/utils/hit")

local function scan_prio_bucket(
	bucket,
	start_pos,
	sx,
	sy,
	sz,
	ignore_height,
	has_range,
	ox,
	oz,
	range_sq,
	avoid,
	id_bucket,
	id,
	nearest,
	nearestd,
	now
)
	for i, pos in bucket do
		local entry = TokensIdMap and TokensIdMap[i]
		if entry and entry.End and entry.End <= now then
			TokensIdMap[i] = nil
			bucket[i] = nil
			if entry.Bucket1 then entry.Bucket1[i] = nil end
			if entry.Bucket2 then entry.Bucket2[i] = nil end
			continue
		end
		if not ignore_height and math.abs(pos.Y - sy) > 6 then
			continue
		end

		local px, pz = pos.X, pos.Z
		local dx = px - sx
		local dz = pz - sz
		local distance = dx * dx + dz * dz

		if nearestd and distance >= nearestd then
			continue
		end
		if has_range then
			local rx = px - ox
			local rz = pz - oz
			if rx * rx + rz * rz > range_sq then
				continue
			end
		end
		if avoid and Hit(avoid, start_pos, pos) then
			continue
		end

		id_bucket = bucket
		id = i
		nearest = pos
		nearestd = distance
	end
	return id_bucket, id, nearest, nearestd
end

local function get_token(
	context,
	field,
	nearestd,
	start_pos
)
	local id_bucket
	local id, nearest

	local sx, sy, sz = start_pos.X, start_pos.Y, start_pos.Z
	local ignore_height = context.IgnoreHeight
	local origin = context.Origin
	local range = context.Range
	local has_range = origin ~= nil and range ~= nil
	local ox = if origin then origin.X else 0
	local oz = if origin then origin.Z else 0
	local range_sq = if range then range * range else 0
	local avoid = context.Avoid
	local skip_overlap = context.Loot or avoid ~= nil or (not StateConfig.balloons and not StateConfig.marks)
	local now = os.clock()

	if context.Loot2 or not context.Loot and StateConfig.honey_tokens then
		local bucket = field.TreatToken
		for i, pos in bucket do
			local entry = TokensIdMap and TokensIdMap[i]
			if entry and entry.End and entry.End <= now then
				TokensIdMap[i] = nil
				bucket[i] = nil
				continue
			end
			if not ignore_height and math.abs(pos.Y - sy) > 6 then
				continue
			end

			local px, pz = pos.X, pos.Z
			local dx = px - sx
			local dz = pz - sz
			local distance = dx * dx + dz * dz

			if nearestd and distance >= nearestd then
				continue
			end
			if has_range then
				local rx = px - ox
				local rz = pz - oz
				if rx * rx + rz * rz > range_sq then
					continue
				end
			end
			if avoid and Hit(avoid, start_pos, pos) then
				continue
			end

			if skip_overlap or CheckOverlap(pos) then
				id_bucket = bucket
				id = i
				nearest = pos
				nearestd = distance
			end
		end
	end

	local bucket_buff = field.BuffToken
	for i, data in bucket_buff do
		local entry = TokensIdMap and TokensIdMap[i]
		if entry and entry.End and entry.End <= now then
			TokensIdMap[i] = nil
			bucket_buff[i] = nil
			continue
		end
		local pos = data.Pos
		if not ignore_height and math.abs(pos.Y - sy) > 6 then
			continue
		end

		local px, pz = pos.X, pos.Z
		local dx = px - sx
		local dz = pz - sz
		local distance = dx * dx + dz * dz

		if nearestd and distance >= nearestd then
			continue
		end
		if has_range then
			local rx = px - ox
			local rz = pz - oz
			if rx * rx + rz * rz > range_sq then
				continue
			end
		end
		if avoid and Hit(avoid, start_pos, pos) then
			continue
		end

		if skip_overlap or CheckOverlap(pos) then
			id_bucket = bucket_buff
			id = i
			nearest = pos
			nearestd = distance
		end
	end

	local bucket_token = field.Token
	for i, pos in bucket_token do
		local entry = TokensIdMap and TokensIdMap[i]
		if entry and entry.End and entry.End <= now then
			TokensIdMap[i] = nil
			bucket_token[i] = nil
			continue
		end
		if not ignore_height and math.abs(pos.Y - sy) > 6 then
			continue
		end

		local px, pz = pos.X, pos.Z
		local dx = px - sx
		local dz = pz - sz
		local distance = dx * dx + dz * dz

		if nearestd and distance >= nearestd then
			continue
		end
		if has_range then
			local rx = px - ox
			local rz = pz - oz
			if rx * rx + rz * rz > range_sq then
				continue
			end
		end
		if avoid and Hit(avoid, start_pos, pos) then
			continue
		end

		if skip_overlap or CheckOverlap(pos) then
			id_bucket = bucket_token
			id = i
			nearest = pos
			nearestd = distance
		end
	end

	if context.IgnorePrio then
		id_bucket, id, nearest, nearestd = scan_prio_bucket(
			field.PriorityToken, start_pos, sx, sy, sz, ignore_height, has_range, ox, oz, range_sq, avoid, id_bucket, id, nearest, nearestd, now
		)
		id_bucket, id, nearest, nearestd = scan_prio_bucket(
			field.PriorityTokenLoot, start_pos, sx, sy, sz, ignore_height, has_range, ox, oz, range_sq, avoid, id_bucket, id, nearest, nearestd, now
		)
		id_bucket, id, nearest, nearestd = scan_prio_bucket(
			field.TokenLink, start_pos, sx, sy, sz, ignore_height, has_range, ox, oz, range_sq, avoid, id_bucket, id, nearest, nearestd, now
		)
	end

	return id_bucket, id, nearest, nearestd
end

Manager.Add("token", function(context)
	local root = State.Root
	local start_pos = root.Position

	local id_bucket
	local id, nearest, nearestd

	if context.IgnoreField then
		for _, field in Bucket do
			local id_bucket2, id2, nearest2, nearestd2 = get_token(context, field, nearestd, start_pos)

			if nearest2 then
				id_bucket, id, nearest, nearestd = id_bucket2, id2, nearest2, nearestd2
			end
		end
	else
		local field_name = State.FieldName
		local field = if field_name then Bucket[field_name] else nil

		if not field then
			return false
		end

		id_bucket, id, nearest, nearestd = get_token(context, field, nearestd, start_pos)
	end

	return if nearest and id then FarmParticle(nearest, 4, id_bucket, id, true) else true
end, true)

Manager.EnabledTasks.token = true
return nil
end

__ATLAS_MODS["@s/tasks/main/12.rbc"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.Values
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Field = __ATLAS_REQUIRE("@s/movement/field")
local Move = __ATLAS_REQUIRE("@s/movement").Move
local RBC = __ATLAS_REQUIRE("@s/features/rbc")
local Amulets = __ATLAS_REQUIRE("@s/features/amulets")

local upgrade_rerolls = 0
local last_gumdrop = 0
local last_eq_round = -1
local last_eq_color = nil
local last_eq_mask = nil
local last_eq_tool = nil

local function chase_bucket(bucket)
	if type(bucket) ~= "table" then
		return false
	end
	for _, ent in bucket do
		local pos = if type(ent) == "table" and ent.Model and ent.Model.PrimaryPart
			then ent.Model.PrimaryPart.Position
			elseif type(ent) == "table" and ent.Position then ent.Position
			else nil
		if pos then
			Move(pos + Vector3.new(0, 3, 0), "RBC Mob")
			return true
		end
	end
	return false
end

local function chase_rbc_mob(round)
	local want_gold = StateConfig["rbc_gold_cog"] == true
	local max_gold = if type(StateConfig["rbc_gold_cog_max"]) == "number" then StateConfig["rbc_gold_cog_max"] else 6
	if want_gold and round <= max_gold and chase_bucket(Items.GoldCog) then
		return true
	end
	return chase_bucket(Items.Cog)
		or chase_bucket(Items.CogTurret)
		or chase_bucket(Items.Mech)
		or chase_bucket(Items.MegaMech)
end

local function sync_round_equipment(round, color)
	local c = color or (if type(StateConfig["rbc_preset"]) == "string" then StateConfig["rbc_preset"] else "Red")
	local want_mask = nil
	if StateConfig["rbc_mask"] == true then
		local min_r = if type(StateConfig["rbc_mask_min_round"]) == "number" then StateConfig["rbc_mask_min_round"] else 5
		if round >= min_r then
			want_mask = if c == "Blue"
				then StateConfig["rbc_blue_mask"]
				elseif c == "Red" then StateConfig["rbc_red_mask"]
				else StateConfig["rbc_white_mask"]
		end
	end
	local want_tool = nil
	if StateConfig["rbc_tool"] == true then
		local min_r = if type(StateConfig["rbc_tool_min_round"]) == "number" then StateConfig["rbc_tool_min_round"] else 4
		if round >= min_r then
			want_tool = if c == "Blue"
				then StateConfig["rbc_blue_tool"]
				elseif c == "Red" then StateConfig["rbc_red_tool"]
				else StateConfig["rbc_white_tool"]
		end
	end

	if round == last_eq_round and c == last_eq_color and want_mask == last_eq_mask and want_tool == last_eq_tool then
		return
	end
	last_eq_round = round
	last_eq_color = c
	last_eq_mask = want_mask
	last_eq_tool = want_tool
	RBC.ApplyRoundEquipment(round, color)
end

Manager.Add("rbc", function()
	if StateConfig["rbc_enabled"] ~= true then
		Manager.EnabledTasks.rbc = nil
		return true
	end

	pcall(Amulets.StartListener)
	local ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		return true
	end

	local active = RBC.GetActiveChallenge(cache)
	if not active then
		last_eq_round = -1
		-- Try buying Robo Pass / Drives before starting a new RBC run
		if RBC.TryBuyDrivesAndPass(cache) then
			return true
		end
		local npcs = if workspace then workspace:FindFirstChild("NPCs") else nil
		local robo = if npcs then npcs:FindFirstChild("Robo Bear") else nil
		local platform = if robo then robo:FindFirstChild("Platform") else nil
		if platform and platform:IsA("BasePart") then
			if State.Console then
				State.Console.Status(true, "Starting Robo Bear Challenge")
			end
			if Move(platform.Position + Vector3.new(0, 3, 0), "Robo Bear") then
				RBC.LiveState.LastDialogStart = os.clock()
				task.wait(0.25)
				pcall(Remotes.Button, "NPCs", false, Player, robo)
				task.wait(0.6)
			end
		end
		return true
	end

	local round = if type(active.Round) == "number" then active.Round else 1
	local min_stop = if type(StateConfig["rbc_disable_at_round_min"]) == "number"
		then StateConfig["rbc_disable_at_round_min"]
		else 15
	local live = RBC.LiveState

	-- Stop / Quit round boundaries
	if StateConfig["rbc_quit_at_round"] == true and round >= min_stop then
		pcall(Remotes.Event.RoboBearRoundEnd, true)
		pcall(Remotes.Event.RoboBearClaimRewards)
		return true
	end
	if StateConfig["rbc_disable_at_round"] == true and round >= min_stop then
		Config.Set("rbc_enabled", false)
		if State.Notify then
			State.Notify("Auto RBC", `Paused at Round {round} for manual play`, { Type = "info" })
		end
		return true
	end

	-- Phase 1: Bee selection (uses real RoboBearBeeSelect event payload OR cache ActiveBeeOptions)
	local bee_opts = live.BeeOptions or active.ActiveBeeOptions
	if type(bee_opts) == "table" and #bee_opts > 0 then
		local rerolls = if type(active.RoundBeeRerolls) == "number" then active.RoundBeeRerolls else 0
		local idx, should_reroll = RBC.PickBestBeeIndex(bee_opts, rerolls, cache)
		if should_reroll then
			pcall(Remotes.Event.RoboBearReroll)
		elseif idx then
			pcall(Remotes.Event.RoboBearBeeSelect, idx)
			live.BeeOptions = nil
		end
		task.wait(0.4)
		return true
	end

	-- Phase 2: Upgrade shop (uses real RoboBearUpgradeSelect payload + cache.Eggs.Cog)
	local upg_opts = live.UpgradeOptions or (if live.Phase == "Upgrade" or active.InUpgradeShop == true then active.ActiveUpgradeOptions else nil)
	if type(upg_opts) == "table" and #upg_opts > 0 then
		local cogs = RBC.GetPlayerCogs(cache, active)
		local uidx = RBC.PickUpgradeIndex(upg_opts, cogs)
		if uidx then
			pcall(Remotes.Event.RoboBearUpgradeSelect, uidx)
			task.wait(0.35)
			local max_u_reroll = if type(StateConfig["rbc_reroll_upgrades_max"]) == "number"
				then StateConfig["rbc_reroll_upgrades_max"]
				else 2
			if StateConfig["rbc_reroll_upgrades"] == true and upgrade_rerolls < max_u_reroll then
				upgrade_rerolls += 1
				pcall(Remotes.Event.RoboBearReroll)
				task.wait(0.35)
			end
			return true
		end
		upgrade_rerolls = 0
		last_eq_round = -1
		live.UpgradeOptions = nil
		RBC.ApplyRoundEquipment(round, nil)
		RBC.ApplyRoundBoosts(cache, round)
		pcall(Remotes.Event.RoboBearRoundStart)
		task.wait(0.5)
		return true
	end

	-- Phase 3: Quest selection (uses real RoboBearQuestSelect payload with Tasks + Reward)
	local quest_opts = live.QuestOptions or active.ActiveQuestOptions
	if type(quest_opts) == "table" and #quest_opts > 0 then
		local q_rerolls = if type(active.QuestRerolls) == "number" then active.QuestRerolls else 0
		local max_q_rerolls = if live.MaxQuestRerolls > 0 then live.MaxQuestRerolls else nil
		local qidx, should_reroll = RBC.PickBestQuestIndex(quest_opts, round, q_rerolls, max_q_rerolls)
		if should_reroll then
			pcall(Remotes.Event.RoboBearReroll)
		elseif qidx then
			pcall(Remotes.Event.RoboBearQuestSelect, qidx)
			live.QuestOptions = nil
		end
		task.wait(0.4)
		return true
	end

	-- Phase 4: Challenge ended -> claim rewards (hands Cog Amulet offer to ServerOfferReward listener)
	if live.Phase == "End" or active.Completed == true or active.Failed == true then
		pcall(Remotes.Event.RoboBearClaimRewards)
		RBC.ResetLiveState()
		last_eq_round = -1
		task.wait(0.6)
		return true
	end

	-- Phase 5: Active round execution
	if State.Console then
		State.Console.Status(true, `RBC Round {round}`)
	end
	sync_round_equipment(round, active.QuestColor)

	if RBC.CheckHomepageReady(cache, round) then
		-- Digital Bee / Homepage priority field focus
	end

	if StateConfig["rbc_precise"] == true then
		local min_p = if type(StateConfig["rbc_precise_min"]) == "number" then StateConfig["rbc_precise_min"] else 5
		if round >= min_p then
			local _, combo = Remotes.GetBuffInfo("Precision")
			if not combo or combo < 10 then
				Context.MaintainPrecision = true
			end
		end
	end

	if chase_rbc_mob(round) then
		return true
	end

	local target_field = RBC.ResolveRBCField(active.QuestColor)
	if target_field ~= State.FieldName then
		Field.Set(target_field, true, true)
	end

	if StateConfig["rbc_goo_method"] == "Gumdrops" then
		local now_clk = os.clock()
		if (now_clk - last_gumdrop) >= 4 then
			last_gumdrop = now_clk
			pcall(Remotes.Event.PlayerActivesCommand, { Name = "Gumdrops" })
		end
	end

	return "farm"
end)

if StateConfig["rbc_enabled"] == true then
	Manager.EnabledTasks.rbc = true
end

return true
end

__ATLAS_MODS["@s/tasks/main/13.sprouts"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Manager = __ATLAS_REQUIRE("@s/core/manager")

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State

local State = __ATLAS_REQUIRE("@s/state")
local StateAny = State
local Context = State.Context

local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Sprouts = Items.Sprout

local Services = __ATLAS_REQUIRE("@s/services")
local Lighting = Services.Lighting
local RunService = Services.RunService
local Player = Services.LocalPlayer
local WaitWhile = Services.WaitWhile

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local IsMobReady = Remotes.IsMobReady
local Cache = Remotes.Cache

local Field = __ATLAS_REQUIRE("@s/movement/field")
local FindField = Field.Find
local SetField = Field.Set

local Movement = __ATLAS_REQUIRE("@s/movement")
local Pathfind = __ATLAS_REQUIRE("@s/movement/pathfinding").Pathfind

local Farm = __ATLAS_REQUIRE("@s/tasks").Farm
local Config = __ATLAS_REQUIRE("@s/core/config")

local plant_amount_left = 0
local current_sprout
local current_data

local function update_amount_label()
	local update = Config.GetUpdateEvent("sprouts_left")
	if update then
		update(`Amount Left: {plant_amount_left}`)
	end
end

local function update_amount(value)
	if type(value) == "number" and value >= 0 and value % 1 == 0 then
		plant_amount_left = value
	else
		plant_amount_left = 0
	end
	if StateConfig.sprouts_enabled and StateConfig.sprouts_plant and plant_amount_left > 0 then
		Manager.EnabledTasks.sprouts = true
	end
	update_amount_label()
end

Config.OnChange("sprouts_amount", update_amount)
update_amount(StateConfig.sprouts_amount)

local function get_sprout_amount()
	local amount = 0
	for _ in Sprouts do
		amount += 1
	end
	return amount
end

local function sprout_in_field(field)
	for _, data in Sprouts do
		if data.Field == field then
			return true
		end
	end
	return false
end

local function farm_sprout(instance, data, planted_by_me)
	SetField(data.Field, true)

	while not Context.Cancelled and instance.Parent and RunService.Heartbeat:Wait() do
		Farm()
	end

	if Context.Cancelled then
		return false
	end

	StateAny.TotalSprouts = (StateAny.TotalSprouts or 0) + 1
	Items.SproutLooting = true
	Context.Priority = 0

	local start = os.clock()
	local last_farmed, planted

	local options = {
		Loot = true,
	}

	while not Context.Cancelled and os.clock() - start < 20 and RunService.Heartbeat:Wait() do
		if State.Humanoid.Health == 0 then
			Context.Cancelled = nil
			Player.CharacterAdded:Wait()
			task.wait(1)
			continue
		end

		if not planted_by_me or StateConfig.sprouts_collect then
			if Farm(options) then
				last_farmed = os.clock()
			end

			if last_farmed and os.clock() - last_farmed > 1.5 then
				break
			end
		end

		if planted then
			for i, data_new in Sprouts do
				if data_new.Field == data.Field then
					Items.SproutLooting = nil
					current_sprout = i
					current_data = data_new

					local console = assert(State.Console)
					console.Status(nil, "Farming", data_new.RarityName, "Sprout in", data_new.Field)
					return farm_sprout(i, data_new, true)
				end
			end
		end

		if
			StateConfig.sprouts_enabled and StateConfig.sprouts_plant
			and StateConfig.field == data.Field
			and plant_amount_left > 0
			and (data.Field ~= "Stump Field" or not IsMobReady("StumpSnail"))
			and (data.Field ~= "Coconut Field" or not IsMobReady("CoconutCrab"))
			and (data.Field ~= "Mountain Top Field" or not Items.Mondo)
			and (not StateConfig.sprouts_plant_day and not StateConfig.sprouts_plant_night or StateConfig.sprouts_plant_night and (Lighting.ClockTime >= 19 or Lighting.ClockTime <= 5) or StateConfig.sprouts_plant_day and Lighting.ClockTime < 19 and Lighting.ClockTime > 5)
			and not sprout_in_field(data.Field)
		then
			local cache = Cache()
			local last = cache.PlayerActiveTimes["Magic Bean"]
			local amount = cache.Eggs.MagicBean

			if amount and amount > 0 and (not last or os.time() - last > 5) then
				plant_amount_left -= 1
				update_amount_label()

				Remotes.Event.PlayerActivesCommand({
					Name = "Magic Bean",
				})

				local console = assert(State.Console)
				console.Log("Planting sprout in", data.Field)

				start = os.clock()
				last_farmed = nil
				planted = true
			end
		end
	end

	Items.SproutLooting = nil
	return true
end

local function plant_sprout()
	local data = Cache()
	local magic_beans = data.Eggs.MagicBean
	local amount = get_sprout_amount()

	if magic_beans and magic_beans > 0 then
		local console = assert(State.Console)
		console.Status(nil, "Planting sprout in", StateConfig.field)
		SetField(StateConfig.field)

		if FindField(State.Root.Position) ~= StateConfig.field then
			if not Movement.GummyLeave() then
				return false
			end

			if not Pathfind(assert(State.FieldPosition), StateConfig.field) then
				return false
			end
		end

		local last = data.PlayerActiveTimes["Magic Bean"]
		if last and os.time() - last < 5 then
			WaitWhile(function()
				return not Context.Cancelled and get_sprout_amount() <= amount
			end, 5)

			if Context.Cancelled then
				return false
			end

			if get_sprout_amount() > amount then
				return true
			end
		end

		if Context.Cancelled or not State.Active or not StateConfig.sprouts_enabled
			or not StateConfig.sprouts_plant or plant_amount_left <= 0 then
			return false
		end
		plant_amount_left -= 1
		update_amount_label()

		Remotes.Event.PlayerActivesCommand({
			Name = "Magic Bean",
		})

		WaitWhile(function()
			return not Context.Cancelled and get_sprout_amount() <= amount
		end, 5)

		if Context.Cancelled then
			return false
		end

		if get_sprout_amount() > amount then
			return true
		end
	end

	return true
end

Manager.Add("sprouts", function(context)
	if not StateConfig.sprouts_enabled or (not next(Sprouts) and not (StateConfig.sprouts_plant and plant_amount_left > 0)) then
		Manager.EnabledTasks.sprouts = nil
		current_sprout = nil
		current_data = nil
		Items.SproutCurrentRarity = nil
		return true
	end

	if current_sprout and (not current_sprout.Parent or not Sprouts[current_sprout]) then
		current_sprout = nil
		current_data = nil
		Items.SproutCurrentRarity = nil
	end

	local old = current_sprout ~= nil
	if not old then
		local id
		local nearest, nearestd
		local start_pos = State.Root.Position

		for i, data in Sprouts do
			local field = data.Field
			local rarity = data.Rarity

			if
				(field == StateConfig.field or not StateConfig.sprouts_rarity_bl[data.RarityName])
				and not (
					field ~= StateConfig.field and StateConfig.sprouts_fields_bl[field]
					or field == "Stump Field" and IsMobReady("StumpSnail")
					or field == "Coconut Field" and IsMobReady("CoconutCrab")
					or field == "Mountain Top Field" and Items.Mondo
				)
			then
				local pos = data.Pos
				local dx = pos.X - start_pos.X
				local dz = pos.Z - start_pos.Z
				local distance = dx * dx + dz * dz

				if not nearest or not nearestd or rarity > nearest.Rarity or (rarity == nearest.Rarity and distance < nearestd) then
					id = i
					nearest = data
					nearestd = distance
				end
			end
		end

		if id and nearest then
			current_sprout = id
			current_data = nearest
			Items.SproutCurrentRarity = nearest.Rarity
		end
	end

	local sprout = current_sprout
	local data = current_data

	if not sprout or not data then
		if
			StateConfig.sprouts_plant
			and plant_amount_left > 0
			and (StateConfig.field ~= "Stump Field" or not IsMobReady("StumpSnail"))
			and (StateConfig.field ~= "Coconut Field" or not IsMobReady("CoconutCrab"))
			and (StateConfig.field ~= "Mountain Top Field" or not Items.Mondo)
			and (
				not StateConfig.sprouts_plant_day and not StateConfig.sprouts_plant_night
				or StateConfig.sprouts_plant_night and (Lighting.ClockTime >= 19 or Lighting.ClockTime <= 5)
				or StateConfig.sprouts_plant_day and Lighting.ClockTime < 19 and Lighting.ClockTime > 5
			)
		then
			return plant_sprout()
		end

		return true
	end

	if not old then
		local console = assert(State.Console)
		console.Status(nil, "Farming", data.RarityName, "Sprout in", data.Field)
	end

	return farm_sprout(sprout, data)
end)
return nil
end

__ATLAS_MODS["@s/tasks/main/14.puffshrooms"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Field = __ATLAS_REQUIRE("@s/movement/field")
local FindField = Field.Find
local Move = __ATLAS_REQUIRE("@s/movement").Move
local Quests = __ATLAS_REQUIRE("@s/features/quests")

local function is_boss_blocking_field(field_name)
	if field_name == "Stump Field" and Remotes.IsMobReady("StumpSnail") then
		return true
	elseif field_name == "Coconut Field" and Remotes.IsMobReady("CoconutCrab") then
		return true
	elseif field_name == "Mountain Top Field" and Items.Mondo ~= nil then
		return true
	end
	return false
end

local RARITY_RANK = {
	Common = 1,
	Rare = 2,
	Epic = 3,
	Legendary = 4,
	Mythic = 5,
}











local function parse_rarity(name)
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







local PUFF_CACHE_TTL = 1.0
local model_cache = setmetatable({}, { __mode = "k" })

local function get_puff_refs(model)
	local now = os.clock()
	local cached = model_cache[model]
	if cached and (now - cached.CachedAt) < PUFF_CACHE_TTL then
		return cached
	end

	local part = nil
	local stem = model:FindFirstChild("Puffball Stem")
	if stem and stem:IsA("BasePart") then
		part = stem
	elseif model:IsA("Model") and model.PrimaryPart then
		part = model.PrimaryPart
	end

	local labels = {}
	if type(model.GetDescendants) == "function" then
		for _, desc in model:GetDescendants() do
			if not part and desc:IsA("BasePart") then
				part = desc
			elseif desc:IsA("TextLabel") then
				table.insert(labels, desc)
			end
		end
	end

	local refs = {
		Part = part,
		Labels = labels,
		CachedAt = now,
	}
	model_cache[model] = refs
	return refs
end

local function parse_puff_model(model)
	local refs = get_puff_refs(model)
	local part = refs.Part
	if not part then
		return nil
	end
	local pos = part.Position

	local field = FindField(pos)
	if not field then
		return nil
	end

	local level = 1
	local time_left = 120
	for _, label in refs.Labels do
		local txt = label.Text
		local lvl_match = string.match(txt, "[Ll]vl%.?%s*(%d+)") or string.match(txt, "[Ll]evel%s*(%d+)")
		if lvl_match then
			level = tonumber(lvl_match) or level
		end
		local mm, ss = string.match(txt, "(%d+):(%d+)")
		if mm and ss then
			time_left = (tonumber(mm) or 0) * 60 + (tonumber(ss) or 0)
		end
	end

	local rarity, rank = parse_rarity(model.Name)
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

local function needs_blessing_maintain()
	if StateConfig["puffs_maintain"] ~= true then
		return false
	end
	local ok, tile = pcall(Remotes.GetBuffTile, "Puffshroom Blessing")
	if not ok or type(tile) ~= "table" then
		return true
	end
	local combo = if type(tile.Combo) == "number" then tile.Combo else 0
	if combo < 100 then
		return true
	end
	if type(tile.TimerStart) == "number" and type(tile.TimerDur) == "number" then
		local now = if workspace and type(workspace.GetServerTimeNow) == "function"
			then workspace:GetServerTimeNow()
			else os.time()
		return ((tile.TimerStart + tile.TimerDur) - now) < 120
	end
	return false
end

local function get_quest_puff_fields()
	if StateConfig["quest_enabled"] ~= true or StateConfig["quest_puffs"] ~= true then
		return nil
	end
	local list = Quests.State.Puffshrooms
	if type(list) ~= "table" or #list == 0 then
		return nil
	end
	local wanted = {}
	for _, q in list do
		if type(q.Field) == "string" and q.Field ~= "" then
			wanted[q.Field] = true
		else
			wanted["*"] = true
		end
	end
	return wanted
end

local function select_best_puffshroom(puffs)
	local enabled = StateConfig["puffs_enabled"] == true
	local quest_fields = get_quest_puff_fields()
	if not enabled and not quest_fields then
		return nil
	end

	local maintain = enabled and needs_blessing_maintain()
	local min_lvl = if type(StateConfig["puffs_min_lvl"]) == "number" then StateConfig["puffs_min_lvl"] else 1
	local max_lvl = if type(StateConfig["puffs_max_lvl"]) == "number" then StateConfig["puffs_max_lvl"] else 15
	local min_time = if type(StateConfig["puffs_min_time"]) == "number" then StateConfig["puffs_min_time"] else 30
	local min_rarity_name = if type(StateConfig["puffs_min_rarity"]) == "string"
		then StateConfig["puffs_min_rarity"]
		else "Common"
	local min_rank = if maintain then 1 else (RARITY_RANK[min_rarity_name] or 1)
	local bl = StateConfig["puffs_fields_bl"]
	local prio_fields = StateConfig["puffs_priority_fields"]
	local high_lvl = StateConfig["puffs_high_lvl_priority"] == true

	local best = nil
	local best_score = -math.huge

	for _, puff in puffs do
		if puff.TimeLeft < min_time then
			continue
		end
		if is_boss_blocking_field(puff.Field) then
			continue
		end

		local matches_quest = quest_fields ~= nil and (quest_fields["*"] == true or quest_fields[puff.Field] == true)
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

local function scan_puffshrooms()
	local out = {}
	local happenings = if workspace then workspace:FindFirstChild("Happenings") else nil
	local folder = if happenings then happenings:FindFirstChild("Puffshrooms") else nil
	if not folder then
		return out
	end
	for _, child in folder:GetChildren() do
		local info = parse_puff_model(child)
		if info then
			table.insert(out, info)
		end
	end
	return out
end

Manager.Add("puffshrooms", function()
	local enabled = StateConfig["puffs_enabled"] == true
	local quest_fields = get_quest_puff_fields()
	if not enabled and not quest_fields then
		Manager.EnabledTasks.puffshrooms = nil
		return true
	end

	local puffs = scan_puffshrooms()
	local target = select_best_puffshroom(puffs)
	if not target then
		-- Follow landing puffshroom spores if no spawned puffshroom matched yet
		local spores = Items.PuffshroomSpore
		if enabled and type(spores) == "table" then
			local bl = StateConfig["puffs_fields_bl"]
			local now = os.clock()
			for pos, sdata in spores do
				if type(sdata) == "table" and sdata.End > now then
					local sfield = sdata.Field or FindField(pos)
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

if StateConfig["puffs_enabled"] == true then
	Manager.EnabledTasks.puffshrooms = true
end

return {
	ParsePuffModel = parse_puff_model,
	SelectBestPuffshroom = select_best_puffshroom,
	ScanPuffshrooms = scan_puffshrooms,
	IsBossBlockingField = is_boss_blocking_field,
	RarityRank = RARITY_RANK,
}
end

__ATLAS_MODS["@s/tasks/main/15.passives"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local GetBuffInfo = __ATLAS_REQUIRE("@s/remotes").GetBuffInfo

Manager.Add("interrupt", function(context)
	local farming_field = State.FarmingField
	local root = State.Root

	if not farming_field or (root.Position - farming_field.Position).Magnitude > 200 then
		return true
	end

	if
		StateConfig.scorching and (Items.Scorching and Items.Scorching >= 26 or GetBuffInfo("Scorching Star Aura"))
		or StateConfig.pop_star and GetBuffInfo("Pop Star Aura")
		or StateConfig.gummy_star and GetBuffInfo("Gummy Star Aura")
	then
		context.Passive = true
		return true
	end

	return true
end)
return nil
end

__ATLAS_MODS["@s/tasks/main/16.guiding"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Field = __ATLAS_REQUIRE("@s/movement/field")
local FindField = Field.Find

local function is_field_allowed(field_name)
	local bl = StateConfig.guidingfieldsbl
	if type(bl) == "table" and bl[field_name] == true then
		return false
	end
	return true
end

local function get_guiding_field()
	for inst in Items.Guiding do
		if not inst or not inst.Parent then
			Items.Guiding[inst] = nil
			continue
		end
		local pos = if inst:IsA("BasePart")
			then inst.Position
			elseif inst.Parent and inst.Parent:IsA("BasePart") then inst.Parent.Position
			else nil
		if pos then
			local fname = FindField(pos)
			if fname and is_field_allowed(fname) then
				return fname
			end
		end
	end
	return nil
end

Manager.Add("guiding", function()
	if StateConfig.guiding ~= true then
		Manager.EnabledTasks.guiding = nil
		return true
	end

	local field_name = get_guiding_field()
	if not field_name then
		Manager.EnabledTasks.guiding = nil
		return true
	end

	if field_name ~= State.FieldName then
		Field.Set(field_name, true, true)
	end

	if State.Console then
		State.Console.Status(true, `Farming Guiding Star ({field_name})`)
	end
	return "farm"
end)

return true
end

__ATLAS_MODS["@s/tasks/main/17.vicious"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Field = __ATLAS_REQUIRE("@s/movement/field")
local Move = __ATLAS_REQUIRE("@s/movement").Move
local WalkTo = __ATLAS_REQUIRE("@s/movement/walk").WalkTo
local BossLoot = __ATLAS_REQUIRE("@s/features/boss_loot")

local VICIOUS_FIELDS = {
	"Pepper Patch",
	"Mountain Top Field",
	"Cactus Field",
	"Rose Field",
	"Spider Field",
	"Clover Field",
}

local UP_3 = Vector3.new(0, 3, 0)
local last_kill_utc_day = nil

local function get_utc_day()
	local d = os.date("!*t")
	return `{d.year}-{d.yday}`
end

local function has_done_daily_vicious(cache)
	if type(cache) == "table" and type(cache.MonsterTimes) == "table" then
		local t = cache.MonsterTimes["ViciousDaily"] or cache.MonsterTimes["Vicious Bee"]
		if type(t) == "number" then
			local now = if workspace and type(workspace.GetServerTimeNow) == "function"
				then workspace:GetServerTimeNow()
				else os.time()
			if (now - t) < 86400 and os.date("!*t", math.floor(t)).yday == os.date("!*t", math.floor(now)).yday then
				return true
			end
		end
	end
	return last_kill_utc_day == get_utc_day()
end

local function should_fight_vicious(info, cache)
	if StateConfig["vicious"] ~= true then
		return false
	end
	local min_lvl = if type(StateConfig["vicious_min"]) == "number" then StateConfig["vicious_min"] else 1
	local max_lvl = if type(StateConfig["vicious_max"]) == "number" then StateConfig["vicious_max"] else 12
	if info.Lvl < min_lvl or info.Lvl > max_lvl then
		return false
	end
	if StateConfig["vicious_gifted"] == true and not info.Gifted then
		return false
	end
	if StateConfig["vicious_daily"] == true and has_done_daily_vicious(cache) then
		if not (StateConfig["vicious_ignore"] == true and info.Gifted) then
			return false
		end
	end
	return true
end

local function find_hidden_spike()
	local particles = if workspace then workspace:FindFirstChild("Particles") else nil
	if not particles then
		return nil, nil
	end
	for _, inst in particles:GetChildren() do
		if inst.Name == "Vicious" and inst:IsA("BasePart") then
			local fname = Field.Find(inst.Position)
			if fname then
				return inst.Position, fname
			end
		end
	end
	return nil, nil
end

Manager.Add("vicious", function()
	if StateConfig["vicious"] ~= true then
		Manager.EnabledTasks.vicious = nil
		return true
	end

	local info = Items.Vicious
	if not info or not info.Instance or not info.Instance.Parent then
		-- Check for hidden night stinger spike if daily not satisfied
		local spike_pos, spike_field = find_hidden_spike()
		if spike_pos and spike_field then
			if State.Console then
				State.Console.Status(true, `Triggering Vicious Bee spike ({spike_field})`)
			end
			Move(spike_pos + UP_3, `Vicious Spike ({spike_field})`)
			task.wait(0.8)
		else
			Manager.EnabledTasks.vicious = nil
		end
		return true
	end

	local ok_c, cache = pcall(Remotes.Cache)
	if not should_fight_vicious(info, if ok_c then cache else nil) then
		return true
	end

	if State.Console then
		local tag = if info.Gifted then "Gifted Vicious Bee" else "Vicious Bee"
		State.Console.Status(true, `Fighting {tag} (Lvl {info.Lvl} — {info.Field})`)
	end

	local zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
	local zone = if zones then zones:FindFirstChild(info.Field) else nil
	if zone and zone:IsA("BasePart") then
		if not Move(zone.Position + UP_3, info.Field) then
			return false
		end
	end

	local deadline = os.clock() + 90
	local angle = 0
	local last_pos = if zone and zone:IsA("BasePart") then zone.Position + UP_3 else State.Root.Position
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Items.Vicious or not info.Instance or not info.Instance.Parent then
			last_kill_utc_day = get_utc_day()
			BossLoot.Sweep(last_pos, 55, 10, 1.2, nil, if info.Gifted then "Gifted Vicious Bee" else "Vicious Bee")
			return true
		end
		local center = if info.Root and info.Root.Parent then info.Root.Position else State.Root.Position
		last_pos = center
		angle += 1.0
		local target = Vector3.new(center.X + math.cos(angle) * 18, center.Y, center.Z + math.sin(angle) * 18)
		WalkTo(State.Humanoid, State.Root, target, 4)
		task.wait(0.25)
	end

	return true
end)

return {
	ViciousFields = VICIOUS_FIELDS,
	ShouldFightVicious = should_fight_vicious,
	FindHiddenSpike = find_hidden_spike,
}
end

__ATLAS_MODS["@s/tasks/main/18.combat"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Field = __ATLAS_REQUIRE("@s/movement/field")
local Move = __ATLAS_REQUIRE("@s/movement").Move
local Tween = __ATLAS_REQUIRE("@s/movement/tween")
local Walk = __ATLAS_REQUIRE("@s/movement/walk")
local WalkTo = Walk.WalkTo
local BossLoot = __ATLAS_REQUIRE("@s/features/boss_loot")








-- Verified verbatim against BSS workspace.MonsterSpawners (23 spawners)
local BUG_RUN_LIST = {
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

local COMBAT_KEYS = {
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

-- Verified White Tunnel corridor from navmesh [2993] (284,6,-46) -> [2994] (403,6,-37) -> east wall ~507
local TUNNEL_ENTRY = Vector3.new(284, 6, -46)
local TUNNEL_MIN_X = 288
local TUNNEL_MAX_X = 498
local TUNNEL_MIN_Z = -50
local TUNNEL_MAX_Z = -34
local TUNNEL_KITE_DIST = 34 -- BSS Tunnel Bear AttackRadius=15, WalkSpeed=6, AttackPower=1000
local TUNNEL_DANGER_DIST = 26
local TUNNEL_SLIP_WALL_MARGIN = 12
local TUNNEL_WALL_OFFSET_Z = 7.5
local TUNNEL_PROBE_X = 485

-- Verified King Beetle Lair floor from navmesh nodes 199..278 (X=121..238, Z=149..240, Y=2; flat, zero obstacles)
local KING_BEETLE_ARENA = Vector3.new(180, 4, 194)
local KING_BEETLE_SAFE_MIN_X = 134
local KING_BEETLE_SAFE_MAX_X = 225
local KING_BEETLE_SAFE_MIN_Z = 162
local KING_BEETLE_SAFE_MAX_Z = 227
local KING_BEETLE_BOUNDS = {
	MinX = 124,
	MaxX = 235,
	MinZ = 151,
	MaxZ = 237,
	MinY = 0,
	MaxY = 12,
}
-- Counter-clockwise diamond inside cave floor: 15-21 studs from every wall, >=23.5 studs from center
-- (BSS King Beetle AttackRadius=17, TargetingDistance=28, AimingPeriod=2.4s, LungePower=60)
local KING_BEETLE_DIAMOND = {
	Vector3.new(180, 4, 164), -- North
	Vector3.new(142, 4, 194), -- West
	Vector3.new(180, 4, 224), -- South
	Vector3.new(218, 4, 194), -- East
}
local KING_BEETLE_AVOID_SQ = 18 * 18
local KING_BEETLE_DANGER_DIST = 24
local KING_BEETLE_REV_HYSTERESIS_SQ = 64
local KING_BEETLE_REV_COOLDOWN = 1.0
local BOSS_MAX_TWEEN_SPEED = 36 -- capped evasion speed so bees stay locked & boss proximity is reactive
local BOSS_MIN_TWEEN_SPEED = 16
local UP_3 = Vector3.new(0, 3, 0)
local BUFF_WL_KEYS = {
	stingers = "stingers_wl",
	starsaw = "starsaw_wl",
}

local last_stinger = 0
local last_starsaw = 0
local last_oil = 0
local mondo_was_alive = false
local mondo_loot_until = 0
local snowbear_was_alive = false
local snowbear_last_pos = nil
local roboparty_was_alive = false
local roboparty_last_pos = nil

local function can_use_combat_buff(kind, boss_label)
	if StateConfig[kind] ~= true then
		return false
	end
	local wl = StateConfig[BUFF_WL_KEYS[kind] or `{kind}_wl`]
	if type(wl) == "table" and next(wl) ~= nil then
		return wl[boss_label] == true
	end
	return true
end

local function ensure_baby_love()
	if StateConfig["baby_love"] ~= true then
		return true
	end
	if Remotes.GetBuffInfo("Baby Love") then
		return true
	end
	local deadline = os.clock() + 18
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if Remotes.GetBuffInfo("Baby Love") then
			return true
		end
		if StateConfig["baby_love_farm"] == true then
			local fname = State.FieldName
			local bucket = if fname and Items.Field then Items.Field[fname] else nil
			local buff_tokens = if bucket then bucket.BuffToken else nil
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

local function any_combat_enabled()
	for _, k in COMBAT_KEYS do
		if StateConfig[k] == true then
			return true
		end
	end
	return false
end

local function maybe_use_combat_buffs(boss_label)
	local now = os.clock()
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

local function find_field_part(field_name)
	local zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
	local zone = if zones then zones:FindFirstChild(field_name) else nil
	if zone and zone:IsA("BasePart") then
		return zone
	end
	return nil
end

local function point_to_segment_dist_sq(
	px,
	pz,
	ax,
	az,
	bx,
	bz
)
	local abx = bx - ax
	local abz = bz - az
	local ab_len_sq = abx * abx + abz * abz
	if ab_len_sq <= 1e-6 then
		local dx = px - ax
		local dz = pz - az
		return dx * dx + dz * dz
	end
	local t = math.clamp(((px - ax) * abx + (pz - az) * abz) / ab_len_sq, 0, 1)
	local cx = ax + abx * t
	local cz = az + abz * t
	local dx = px - cx
	local dz = pz - cz
	return dx * dx + dz * dz
end

local function choose_next_diamond_step(
	vertices,
	cur_idx,
	dir,
	player_pos,
	boss_pos,
	next_rev_ok,
	now
)
	local count = #vertices
	local cand_fwd = ((cur_idx - 1 + dir) % count) + 1
	if not boss_pos or now < next_rev_ok then
		return cand_fwd, dir, next_rev_ok
	end

	local cand_rev = ((cur_idx - 1 - dir) % count) + 1
	local fv = vertices[cand_fwd]
	local rv = vertices[cand_rev]
	local px, pz = player_pos.X, player_pos.Z
	local bx, bz = boss_pos.X, boss_pos.Z
	local clr_fwd = point_to_segment_dist_sq(bx, bz, px, pz, fv.X, fv.Z)
	local clr_rev = point_to_segment_dist_sq(bx, bz, px, pz, rv.X, rv.Z)

	if clr_fwd < KING_BEETLE_AVOID_SQ and clr_rev > clr_fwd + KING_BEETLE_REV_HYSTERESIS_SQ then
		return cand_rev, -dir, now + KING_BEETLE_REV_COOLDOWN
	end
	return cand_fwd, dir, next_rev_ok
end

local function find_live_boss(item_key, name_substr)
	local tracked = (Items)[item_key]
	if tracked and tracked.Parent then
		local root = tracked:FindFirstChild("HumanoidRootPart") or tracked:FindFirstChildWhichIsA("BasePart")
		if root and root:IsA("BasePart") then
			return tracked, root.Position
		end
		return tracked, nil
	end
	local monsters = if workspace then workspace:FindFirstChild("Monsters") else nil
	if monsters then
		for _, m in monsters:GetChildren() do
			if string.find(m.Name, name_substr, 1, true) then
				local target = m:FindFirstChild("Target")
				if target and target:IsA("ObjectValue") and target.Value ~= nil and target.Value ~= Player then
					continue
				end
				local root = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")
				if root and root:IsA("BasePart") then
					return m, root.Position
				end
				return m, nil
			end
		end
	end
	return nil, nil
end

local function circle_fight(
	spawner,
	center,
	radius,
	max_sec,
	boss_label,
	item_key
)
	local cx, cy, cz = center.X, center.Y, center.Z
	local deadline = os.clock() + max_sec
	local angle = 0
	local saw_boss = false
	local missing_since = nil
	local last_boss_pos = nil

	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Remotes.IsMobReady(spawner) then
			return true, last_boss_pos
		end
		if boss_label and item_key then
			local live, pos = find_live_boss(item_key, boss_label)
			if live then
				saw_boss = true
				missing_since = nil
				if pos then
					last_boss_pos = pos
				end
			elseif saw_boss then
				local now = os.clock()
				if not missing_since then
					missing_since = now
				elseif (now - missing_since) >= 0.5 then
					return true, last_boss_pos
				end
			end
		end
		if boss_label then
			maybe_use_combat_buffs(boss_label)
		end
		angle += 0.9
		local target = Vector3.new(cx + math.cos(angle) * radius, cy, cz + math.sin(angle) * radius)
		WalkTo(State.Humanoid, State.Root, target, 4)
		task.wait(0.25)
	end
	return not Remotes.IsMobReady(spawner), last_boss_pos
end

local function resolve_boss_tween_speed(raw_speed)
	local spd = if type(raw_speed) == "number" then raw_speed else BOSS_MAX_TWEEN_SPEED
	return math.clamp(spd, BOSS_MIN_TWEEN_SPEED, BOSS_MAX_TWEEN_SPEED)
end

local function get_root_yaw(root)
	local cur_cf = (root).CFrame
	if cur_cf and typeof(cur_cf) == "CFrame" and type((CFrame).Angles) == "function" then
		local ok, _, ry = pcall(function()
			local _, y = cur_cf:ToOrientation()
			return nil, y
		end)
		if ok and type(ry) == "number" then
			return ry
		end
	end
	return nil
end

local BOSS_TURN_RATE = 10.0

local function step_boss_move(
	humanoid,
	root,
	target,
	dt,
	use_tween,
	spd,
	cur_yaw
)
	local pos = root.Position
	local dx = target.X - pos.X
	local dz = target.Z - pos.Z
	local dist = math.sqrt(dx * dx + dz * dz)
	if dist <= 0.25 then
		pcall(function()
			humanoid:Move(Vector3.zero, false)
		end)
		return cur_yaw
	end

	if use_tween then
		pcall(function()
			humanoid:Move(Vector3.zero, false)
		end)
		local step = math.min(dist, spd * dt)
		local scale = step / dist
		local nx = pos.X + dx * scale
		local nz = pos.Z + dz * scale
		local next_pos = Vector3.new(nx, pos.Y, nz)
		local next_yaw = cur_yaw
		if Tween and Tween.LookYaw and Tween.StepYaw and (not Tween.ShouldAutoRotate or Tween.ShouldAutoRotate()) then
			local desired_yaw = Tween.LookYaw(dx, dz)
			local base_yaw = cur_yaw or get_root_yaw(root) or desired_yaw
			next_yaw = Tween.StepYaw(base_yaw, desired_yaw, BOSS_TURN_RATE, dt)
		else
			next_yaw = get_root_yaw(root) or cur_yaw
		end
		pcall(function()
			if typeof((root).CFrame) == "CFrame" then
				if next_yaw and type((CFrame).Angles) == "function" then
					root.CFrame = CFrame.new(next_pos) * (CFrame).Angles(0, next_yaw, 0)
				else
					root.CFrame = CFrame.new(next_pos)
				end
			else
				root.Position = next_pos
			end
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
		return next_yaw
	else
		local inv = 1 / dist
		humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
		return cur_yaw
	end
end

local function wait_boss_step(use_tween)
	if use_tween and Tween and Tween.WaitVisualStep then
		return math.clamp(Tween.WaitVisualStep(), 1 / 240, 0.08)
	end
	local rs = Services.RunService
	local sig = if rs then (if use_tween then rs.Heartbeat else rs.PreRender) else nil
	if sig then
		local raw_dt = sig:Wait()
		if type(raw_dt) == "number" and raw_dt > 0 then
			return math.clamp(raw_dt, 1 / 240, 0.08)
		end
		return 1 / 60
	end
	task.wait(0.03)
	return 0.03
end

local function compute_king_beetle_step(
	vertices,
	cur_idx,
	dir,
	player_pos,
	boss_pos,
	next_rev_ok,
	now
)
	local count = #vertices
	local target_idx = cur_idx
	local cur_v = vertices[target_idx]
	local vdx = cur_v.X - player_pos.X
	local vdz = cur_v.Z - player_pos.Z
	if (vdx * vdx + vdz * vdz) <= 25 then
		target_idx, dir, next_rev_ok = choose_next_diamond_step(
			vertices,
			target_idx,
			dir,
			player_pos,
			boss_pos,
			next_rev_ok,
			now
		)
	end

	local goal = vertices[target_idx]
	local evading = false
	if boss_pos then
		local bdx = player_pos.X - boss_pos.X
		local bdz = player_pos.Z - boss_pos.Z
		local bdist_sq = bdx * bdx + bdz * bdz
		if bdist_sq < (KING_BEETLE_DANGER_DIST * KING_BEETLE_DANGER_DIST) then
			evading = true
			-- Flip direction along the diamond if the current heading moves toward the beetle
			target_idx, dir, next_rev_ok = choose_next_diamond_step(
				vertices,
				cur_idx,
				dir,
				player_pos,
				boss_pos,
				next_rev_ok,
				now
			)
			local t_goal = vertices[target_idx]
			local bdist = math.sqrt(math.max(bdist_sq, 1e-4))
			local ax, az = bdx / bdist, bdz / bdist
			local gdx, gdz = t_goal.X - player_pos.X, t_goal.Z - player_pos.Z
			local gdist = math.sqrt(math.max(gdx * gdx + gdz * gdz, 1e-4))
			local tx, tz = gdx / gdist, gdz / gdist
			-- Blend strong away-push (75%) with diamond tangent (25%) clamped safely inside cave floor
			local ex = math.clamp(player_pos.X + (ax * 0.75 + tx * 0.25) * 20, KING_BEETLE_SAFE_MIN_X, KING_BEETLE_SAFE_MAX_X)
			local ez = math.clamp(player_pos.Z + (az * 0.75 + tz * 0.25) * 20, KING_BEETLE_SAFE_MIN_Z, KING_BEETLE_SAFE_MAX_Z)
			goal = Vector3.new(ex, cur_v.Y, ez)
		end
	end

	return goal, target_idx, dir, next_rev_ok, evading
end

local function compute_tunnel_bear_step(
	player_pos,
	boss_pos,
	slip_dir,
	away_dir
)
	-- Probe calmly east from west entry (284) ONLY until Tunnel Bear spawns (never walk blind to 507)
	if not boss_pos then
		local center_z = if player_pos.X < 360 then -45 else -40
		return Vector3.new(TUNNEL_PROBE_X, player_pos.Y, center_z), 0, away_dir, false, false
	end

	local px, pz = player_pos.X, player_pos.Z
	local bx, bz = boss_pos.X, boss_pos.Z
	local lane_z = math.clamp(bz, TUNNEL_MIN_Z, TUNNEL_MAX_Z)
	local dx = px - bx
	local dz = pz - bz
	local dist = math.sqrt(dx * dx + dz * dz)

	-- Complete active wall-slip bypass until safely past Tunnel Bear on the open side
	if slip_dir ~= 0 then
		if dx * slip_dir >= 18 then
			return Vector3.new(math.clamp(bx + slip_dir * TUNNEL_KITE_DIST, TUNNEL_MIN_X, TUNNEL_MAX_X), player_pos.Y, lane_z),
				0,
				slip_dir,
				false,
				false
		end
		local edge_z = math.clamp(bz + (if pz >= bz then TUNNEL_WALL_OFFSET_Z else -TUNNEL_WALL_OFFSET_Z), TUNNEL_MIN_Z, TUNNEL_MAX_Z)
		local past_x = math.clamp(bx + slip_dir * 42, TUNNEL_MIN_X, TUNNEL_MAX_X)
		return Vector3.new(past_x, player_pos.Y, edge_z), slip_dir, slip_dir, false, true
	end

	local dir = if dx < -0.5 then -1 elseif dx > 0.5 then 1 else away_dir
	local cornered_west = dir < 0 and (px - TUNNEL_MIN_X) <= TUNNEL_SLIP_WALL_MARGIN
	local cornered_east = dir > 0 and (TUNNEL_MAX_X - px) <= TUNNEL_SLIP_WALL_MARGIN
	if (cornered_west or cornered_east) and dist < (TUNNEL_DANGER_DIST + 4) then
		local new_dir = -dir
		local edge_z = math.clamp(bz + (if pz >= bz then TUNNEL_WALL_OFFSET_Z else -TUNNEL_WALL_OFFSET_Z), TUNNEL_MIN_Z, TUNNEL_MAX_Z)
		local past_x = math.clamp(bx + new_dir * 42, TUNNEL_MIN_X, TUNNEL_MAX_X)
		return Vector3.new(past_x, player_pos.Y, edge_z), new_dir, new_dir, true, true
	end

	-- Maintain safe 34-stud standoff along X (19 studs clear of AttackRadius=15, inside bee DPS range)
	local kite_x = math.clamp(bx + dir * TUNNEL_KITE_DIST, TUNNEL_MIN_X, TUNNEL_MAX_X)
	local evading = dist < TUNNEL_DANGER_DIST
	return Vector3.new(kite_x, player_pos.Y, lane_z), 0, dir, false, evading
end

local function diamond_fight(
	spawner,
	vertices,
	max_sec,
	boss_label,
	item_key
)
	local deadline = os.clock() + max_sec
	local cur_idx = 1
	local dir = 1
	local next_rev_ok = 0
	local saw_boss = false
	local missing_since = nil
	local last_boss_pos = nil
	local cached_boss = nil
	local cached_boss_root = nil
	local boss_yaw = if State.Root then get_root_yaw(State.Root) else nil

	-- Start at the vertex closest to where the player entered
	if State.Root then
		local rpos = State.Root.Position
		local best_d_sq = math.huge
		for i, v in vertices do
			local dx, dz = v.X - rpos.X, v.Z - rpos.Z
			local d_sq = dx * dx + dz * dz
			if d_sq < best_d_sq then
				best_d_sq = d_sq
				cur_idx = i
			end
		end
	end

	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Remotes.IsMobReady(spawner) then
			return true, last_boss_pos
		end

		local boss_pos = nil
		if cached_boss and cached_boss.Parent and cached_boss_root and cached_boss_root.Parent then
			boss_pos = cached_boss_root.Position
		else
			local live, pos = find_live_boss(item_key, boss_label)
			cached_boss = live
			if live then
				local br = live:FindFirstChild("HumanoidRootPart") or live:FindFirstChildWhichIsA("BasePart")
				cached_boss_root = if br and br:IsA("BasePart") then br else nil
			else
				cached_boss_root = nil
			end
			boss_pos = pos
		end

		if cached_boss and cached_boss.Parent then
			saw_boss = true
			missing_since = nil
			if boss_pos then
				last_boss_pos = boss_pos
			end
		elseif saw_boss then
			local now = os.clock()
			if not missing_since then
				missing_since = now
			elseif (now - missing_since) >= 0.5 then
				return true, last_boss_pos
			end
		end

		maybe_use_combat_buffs(boss_label)

		local root = State.Root
		local humanoid = State.Humanoid
		if not root or not humanoid or humanoid.Health <= 0 then
			break
		end

		local use_tween = StateConfig["tween_enabled"] == true
		local spd = resolve_boss_tween_speed(StateConfig["tween_speed"])
		local dt = wait_boss_step(use_tween)
		local goal
		goal, cur_idx, dir, next_rev_ok = compute_king_beetle_step(
			vertices,
			cur_idx,
			dir,
			root.Position,
			boss_pos or last_boss_pos,
			next_rev_ok,
			os.clock()
		)
		boss_yaw = step_boss_move(humanoid, root, goal, dt, use_tween, spd, boss_yaw)
	end

	if State.Humanoid then
		pcall(function()
			State.Humanoid:Move(Vector3.zero, false)
		end)
	end
	return not Remotes.IsMobReady(spawner), last_boss_pos
end

local function run_tunnel_bear()
	if StateConfig["tunnel_bear"] ~= true or not Remotes.IsMobReady("TunnelBear") then
		return false
	end
	if State.Console then
		State.Console.Status(true, "Fighting Tunnel Bear")
	end
	ensure_baby_love()
	-- Drop safely into west entrance (284,6,-46) — NEVER walk blind into Tunnel Bear at 507!
	if not Move(TUNNEL_ENTRY, "Tunnel Bear") then
		return false
	end

	local deadline = os.clock() + 145
	local saw_boss = false
	local missing_since = nil
	local last_boss_pos = nil
	local cached_boss = nil
	local cached_boss_root = nil
	local slip_dir = 0
	local away_dir = -1
	local killed = false
	local boss_yaw = if State.Root then get_root_yaw(State.Root) else nil

	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Remotes.IsMobReady("TunnelBear") then
			killed = true
			break
		end

		local boss_pos = nil
		if cached_boss and cached_boss.Parent and cached_boss_root and cached_boss_root.Parent then
			boss_pos = cached_boss_root.Position
		else
			local live, pos = find_live_boss("TunnelBear", "Tunnel Bear")
			cached_boss = live
			if live then
				local br = live:FindFirstChild("HumanoidRootPart") or live:FindFirstChildWhichIsA("BasePart")
				cached_boss_root = if br and br:IsA("BasePart") then br else nil
			else
				cached_boss_root = nil
			end
			boss_pos = pos
		end

		if cached_boss and cached_boss.Parent then
			saw_boss = true
			missing_since = nil
			if boss_pos then
				last_boss_pos = boss_pos
			end
		elseif saw_boss then
			local now = os.clock()
			if not missing_since then
				missing_since = now
			elseif (now - missing_since) >= 0.5 then
				killed = true
				break
			end
		end

		maybe_use_combat_buffs("Tunnel Bear")

		local root = State.Root
		local humanoid = State.Humanoid
		if not root or not humanoid or humanoid.Health <= 0 then
			break
		end

		local use_tween = StateConfig["tween_enabled"] == true
		local spd = resolve_boss_tween_speed(StateConfig["tween_speed"])
		local dt = wait_boss_step(use_tween)
		local goal, should_jump
		goal, slip_dir, away_dir, should_jump = compute_tunnel_bear_step(
			root.Position,
			boss_pos or last_boss_pos,
			slip_dir,
			away_dir
		)
		if should_jump and Walk and Walk.Jump then
			Walk.Jump()
		end
		boss_yaw = step_boss_move(humanoid, root, goal, dt, use_tween, spd, boss_yaw)
	end

	if State.Humanoid then
		pcall(function()
			State.Humanoid:Move(Vector3.zero, false)
		end)
	end
	if killed then
		local fallback_pos = if State.Root then State.Root.Position else TUNNEL_ENTRY
		BossLoot.Sweep(last_boss_pos or fallback_pos, 85, 12, 1.4, nil, "Tunnel Bear")
	end
	return killed
end

local function run_king_beetle()
	if StateConfig["king_beetle"] ~= true or not Remotes.IsMobReady("King Beetle Cave") then
		return false
	end
	if State.Console then
		State.Console.Status(true, "Fighting King Beetle")
	end
	ensure_baby_love()
	if not Move(KING_BEETLE_DIAMOND[1], "King Beetle") then
		return false
	end
	local killed, last_boss_pos = diamond_fight("King Beetle Cave", KING_BEETLE_DIAMOND, 60, "King Beetle", "KingBeetle")
	if killed then
		BossLoot.Sweep(last_boss_pos or KING_BEETLE_ARENA, 55, 12, 1.2, KING_BEETLE_BOUNDS, "King Beetle")
	end
	return killed
end

local function run_coconut_crab()
	if StateConfig["crab"] ~= true or not Remotes.IsMobReady("CoconutCrab") then
		return false
	end
	local zone = find_field_part("Coconut Field")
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
	local killed = circle_fight("CoconutCrab", zone.Position + Vector3.new(0, 3, 12), 14, 180, "Coconut Crab", "CocoCrab")
	if killed then
		BossLoot.Sweep(zone.Position + UP_3, 65, 14, 1.8, nil, "Coconut Crab")
	end
	return killed
end

local function run_mondo_chick()
	if StateConfig["mondo"] ~= true then
		return false
	end
	local now_t = os.date("!*t")
	local max_min = if type(StateConfig["mondo_time"]) == "number" then StateConfig["mondo_time"] else 15
	local prep = StateConfig["mondo_prep"] == true
	local prep_sec = if type(StateConfig["mondo_prep_time"]) == "number" then StateConfig["mondo_prep_time"] else 20

	local in_window = now_t.min < max_min or (prep and now_t.min == 59 and (60 - now_t.sec) <= prep_sec)
	if not in_window then
		return false
	end

	local mondo_alive = Items.Mondo ~= nil and Items.Mondo.Parent ~= nil
	if not mondo_alive then
		local monsters_folder = if workspace then workspace:FindFirstChild("Monsters") else nil
		if monsters_folder then
			for _, m in monsters_folder:GetChildren() do
				if string.find(m.Name, "Mondo Chick", 1, true) then
					mondo_alive = true
					break
				end
			end
		end
	end
	local zone = find_field_part("Mountain Top Field")
	if mondo_alive then
		mondo_was_alive = true
	elseif mondo_was_alive then
		mondo_was_alive = false
		if StateConfig["mondo_loot"] == true then
			mondo_loot_until = os.clock() + 14
			if zone then
				if State.FieldName ~= "Mountain Top Field" then
					Field.Set("Mountain Top Field", true, true)
				end
				BossLoot.Sweep(zone.Position + UP_3, 65, 14, 1.8, nil, "Mondo Chick")
				return "farm"
			end
		end
	end

	if not mondo_alive and os.clock() < mondo_loot_until and StateConfig["mondo_loot"] == true then
		if State.FieldName ~= "Mountain Top Field" then
			Field.Set("Mountain Top Field", true, true)
		end
		if State.Console then
			State.Console.Status(true, "Collecting Mondo Chick Loot")
		end
		return "farm"
	end

	if not mondo_alive and not (prep and now_t.min == 59) then
		return false
	end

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
	if State.FieldName ~= "Mountain Top Field" then
		Field.Set("Mountain Top Field", true, true)
	end

	maybe_use_combat_buffs("Mondo Chick")
	task.wait(0.25)
	return "farm"
end

local function run_snowbear()
	if StateConfig["snowbear"] ~= true or not Remotes.IsBeesmas then
		return false
	end
	local zone = find_field_part("Spider Field")
	if not zone then
		return false
	end
	local active_bear = nil
	if type(Items.Snowbear) == "table" then
		for m in Items.Snowbear do
			if m and m.Parent then
				active_bear = m
				break
			end
		end
	end
	if not active_bear then
		if snowbear_was_alive then
			snowbear_was_alive = false
			BossLoot.Sweep(snowbear_last_pos or (zone.Position + UP_3), 55, 10, 1.2, nil, "Snowbear")
			snowbear_last_pos = nil
		end
		local toys = if workspace then workspace:FindFirstChild("Toys") else nil
		local toy = if toys then toys:FindFirstChild("Snowbear") else nil
		local platform = if toy then toy:FindFirstChild("Platform") else nil
		if toy and platform and platform:IsA("BasePart") then
			local ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, toy)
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

	snowbear_was_alive = true
	if State.Console then
		State.Console.Status(true, "Fighting Snowbear")
	end
	if not Move(zone.Position + Vector3.new(0, 3, 0), "Spider Field (Snowbear)") then
		return false
	end
	maybe_use_combat_buffs("Snowbear")
	local root = active_bear:FindFirstChild("HumanoidRootPart") or active_bear:FindFirstChildWhichIsA("BasePart")
	local center = if root and root:IsA("BasePart") then root.Position else zone.Position
	snowbear_last_pos = center
	WalkTo(State.Humanoid, State.Root, center + Vector3.new(16, 0, 0), 4)
	task.wait(0.35)
	return true
end

local PARTY_BUCKETS = {
	{ Name = "Party Cogmower", Key = "PartyCog" },
	{ Name = "Party Cogturret", Key = "PartyCogTurret" },
	{ Name = "Party Mechsquito", Key = "PartyMech" },
	{ Name = "Party Mega Mechsquito", Key = "PartyMegaMech" },
}

local function run_robo_party()
	if StateConfig["roboparty"] ~= true and StateConfig["roboparty_spawn"] ~= true then
		return false
	end
	if not Remotes.IsBeesmas then
		return false
	end

	if StateConfig["roboparty_spawn"] == true then
		local toys = if workspace then workspace:FindFirstChild("Toys") else nil
		local cake = if toys then toys:FindFirstChild("Robo Party Cake") else nil
		local platform = if cake then cake:FindFirstChild("Platform") else nil
		if cake and platform and platform:IsA("BasePart") then
			local ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, cake)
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
	local bl = StateConfig["roboparty_mobs_bl"]
	for _, spec in PARTY_BUCKETS do
		if type(bl) == "table" and bl[spec.Name] == true then
			continue
		end
		local bucket = (Items)[spec.Key]
		if type(bucket) == "table" then
			for _, ent in bucket do
				local pos = if type(ent) == "table" and ent.Model and ent.Model.PrimaryPart
					then ent.Model.PrimaryPart.Position
					elseif type(ent) == "table" and ent.Position then ent.Position
					else nil
				if pos then
					roboparty_was_alive = true
					roboparty_last_pos = pos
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
	if roboparty_was_alive then
		roboparty_was_alive = false
		BossLoot.Sweep(roboparty_last_pos or (if State.Root then State.Root.Position else Vector3.zero), 45, 6, 0.9, nil, "Robo Party")
		roboparty_last_pos = nil
		return true
	end
	return false
end

local function run_bug_run()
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
		local zone = find_field_part(bug.Field)
		if not zone then
			continue
		end

		if State.Console then
			State.Console.Status(true, `Killing {bug.Label} ({bug.Field})`)
		end
		if not Move(zone.Position + UP_3, bug.Field) then
			continue
		end

		local killed = circle_fight(bug.Spawner, zone.Position + UP_3, 12, 18, nil)
		if killed then
			BossLoot.Sweep(zone.Position + UP_3, 40, 6, 0.8, nil, bug.Label)
		end
		return true
	end
	return false
end

Manager.Add("combat", function()
	if not any_combat_enabled() then
		Manager.EnabledTasks.combat = nil
		return true
	end

	local mondo_res = run_mondo_chick()
	if mondo_res then
		return mondo_res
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
	KingBeetleArena = KING_BEETLE_ARENA,
	KingBeetleBounds = KING_BEETLE_BOUNDS,
	KingBeetleDiamond = KING_BEETLE_DIAMOND,
	TunnelEntry = TUNNEL_ENTRY,
	BossMaxTweenSpeed = BOSS_MAX_TWEEN_SPEED,
	ResolveBossTweenSpeed = resolve_boss_tween_speed,
	PointToSegmentDistSq = point_to_segment_dist_sq,
	ChooseNextDiamondStep = choose_next_diamond_step,
	ComputeKingBeetleStep = compute_king_beetle_step,
	ComputeTunnelBearStep = compute_tunnel_bear_step,
	RunKingBeetle = run_king_beetle,
	RunTunnelBear = run_tunnel_bear,
}
end

__ATLAS_MODS["@s/tasks/main/19.windy"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Field = __ATLAS_REQUIRE("@s/movement/field")
local Move = __ATLAS_REQUIRE("@s/movement").Move
local WalkTo = __ATLAS_REQUIRE("@s/movement/walk").WalkTo
local BossLoot = __ATLAS_REQUIRE("@s/features/boss_loot")

local UP_3 = Vector3.new(0, 3, 0)
local daily_kills = 0
local daily_day = nil
local consecutive_defeats = 0

local function sync_day()
	local d = os.date("!*t")
	local tag = `{d.year}-{d.yday}`
	if daily_day ~= tag then
		daily_day = tag
		daily_kills = 0
	end
end

local function parse_windy_level(name)
	local m = string.match(name, "%d+")
	return if m then (tonumber(m) or 1) else 1
end

local function should_fight_windy(level)
	if StateConfig["windy"] ~= true then
		return false
	end
	sync_day()
	local max_kills = if type(StateConfig["windy_max_kills"]) == "number" then StateConfig["windy_max_kills"] else 5
	if daily_kills >= max_kills then
		return false
	end
	if StateConfig["windy_degrade"] == true and consecutive_defeats >= 3 then
		return false
	end
	local min_lvl = if type(StateConfig["windy_min"]) == "number" then StateConfig["windy_min"] else 1
	local max_lvl = if type(StateConfig["windy_max"]) == "number" then StateConfig["windy_max"] else 25
	return level >= min_lvl and level <= max_lvl
end

local function find_active_windy()
	for model in Items.WindyMob do
		if model and model.Parent then
			local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
			if root and root:IsA("BasePart") then
				local lvl = parse_windy_level(model.Name)
				return model, root.Position, lvl, Field.Find(root.Position)
			end
		end
	end

	local npcs = if workspace then workspace:FindFirstChild("NPCBees") else nil
	if npcs then
		for _, child in npcs:GetChildren() do
			if string.find(child.Name, "Windy", 1, true) then
				local pos = if child:IsA("BasePart")
					then child.Position
					elseif child:IsA("Model") and child.PrimaryPart then child.PrimaryPart.Position
					else nil
				if pos then
					return child, pos, parse_windy_level(child.Name), Field.Find(pos)
				end
			end
		end
	end
	return nil, nil, 0, nil
end

local function maybe_donate_cloud_vials()
	if StateConfig["vials_donate"] ~= true or StateConfig["toys_enabled"] ~= true then
		return false
	end
	local ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" or type(cache.Eggs) ~= "table" then
		return false
	end
	local vials = cache.Eggs["CloudVial"] or 0
	local min_vials = if type(StateConfig["vials_min"]) == "number" then StateConfig["vials_min"] else 5
	if vials < min_vials then
		return false
	end

	local last = if type(Remotes.StatTools) == "table" and type(Remotes.StatTools.GetLastCooldownTime) == "function"
		then Remotes.StatTools.GetLastCooldownTime(cache, "WindShrine")
		else nil
	local now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()
	if type(last) == "number" and (now - last) < 3600 then
		return false
	end

	local npcs = if workspace then workspace:FindFirstChild("NPCs") else nil
	local shrine = if npcs then npcs:FindFirstChild("Wind Shrine") else nil
	local platform = if shrine then shrine:FindFirstChild("Platform") else nil
	if not platform or not platform:IsA("BasePart") then
		return false
	end

	if State.Console then
		State.Console.Status(true, `Donating {vials} Cloud Vial(s) to Wind Shrine`)
	end
	if not Move(platform.Position + Vector3.new(0, 3, 0), "Wind Shrine") then
		return false
	end
	pcall(Remotes.Event.WindShrineDonation, "CloudVial", math.min(vials, 10))
	pcall(Remotes.Event.WindShrineTrigger)
	task.wait(0.8)
	return true
end

local function find_hidden_windy_cloud()
	local clouds = if workspace then workspace:FindFirstChild("Clouds") else nil
	if not clouds then
		return nil, nil
	end
	for _, cloud in clouds:GetChildren() do
		local is_windy = string.find(cloud.Name, "Windy", 1, true) ~= nil
			or cloud:FindFirstChild("WindyCloud", true) ~= nil
		if is_windy then
			local part = if cloud:IsA("BasePart") then cloud else cloud:FindFirstChildWhichIsA("BasePart")
			if part then
				local fname = Field.Find(part.Position)
				if fname and Field.FieldNames[fname] then
					return part.Position, fname
				end
			end
		end
	end
	return nil, nil
end

Manager.Add("windy", function()
	if StateConfig["windy"] ~= true and StateConfig["vials_donate"] ~= true then
		Manager.EnabledTasks.windy = nil
		return true
	end

	if maybe_donate_cloud_vials() then
		return true
	end

	if StateConfig["windy"] ~= true then
		return true
	end

	local model, pos, lvl, field_name = find_active_windy()
	if not model or not pos then
		local cloud_pos, cloud_field = find_hidden_windy_cloud()
		if cloud_pos and cloud_field then
			if State.Console then
				State.Console.Status(true, `Waking Windy Bee cloud ({cloud_field})`)
			end
			Move(cloud_pos + UP_3, `Windy Cloud ({cloud_field})`)
			task.wait(0.8)
		end
		return true
	end
	if not should_fight_windy(lvl) then
		return true
	end

	if State.Console then
		State.Console.Status(true, `Fighting Windy Bee (Lvl {lvl}{if field_name then ` — {field_name}` else ""})`)
	end
	if not Move(pos + UP_3, field_name or "Windy Bee") then
		return false
	end

	local deadline = os.clock() + 60
	local angle = 0
	local cached_root = nil
	local last_pos = pos
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not model.Parent then
			sync_day()
			daily_kills += 1
			consecutive_defeats += 1
			BossLoot.Sweep(last_pos, 55, 10, 1.2, nil, "Windy Bee")
			return true
		end
		if not cached_root or not cached_root.Parent then
			local r = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
			cached_root = if r and r:IsA("BasePart") then r else nil
		end
		local center = if cached_root then cached_root.Position else pos
		last_pos = center
		angle += 0.9
		local target = Vector3.new(center.X + math.cos(angle) * 16, center.Y, center.Z + math.sin(angle) * 16)
		WalkTo(State.Humanoid, State.Root, target, 4)
		task.wait(0.25)
	end
	return true
end)

if StateConfig["windy"] == true or StateConfig["vials_donate"] == true then
	Manager.EnabledTasks.windy = true
end

return {
	ShouldFightWindy = should_fight_windy,
	ParseWindyLevel = parse_windy_level,
	MaybeDonateCloudVials = maybe_donate_cloud_vials,
	ResetCounters = function()
		daily_kills = 0
		consecutive_defeats = 0
	end,
}
end

__ATLAS_MODS["@s/tasks/main/2.menus"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local StateQuests = __ATLAS_REQUIRE("@s/features/quests").State
local Field = __ATLAS_REQUIRE("@s/movement/field")

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Services = __ATLAS_REQUIRE("@s/services")
local RunService = Services.RunService
local Player = Services.LocalPlayer

local MemoryMatch = __ATLAS_REQUIRE("@s/features/memory_match")
local MinigameLayer = Player.PlayerGui.ScreenGui.MinigameLayer

local Dialog = Player.PlayerGui.ScreenGui.NPC
local Options = Dialog.OptionFrame

local SecureCall = __ATLAS_REQUIRE("@s/remotes/secure_call")
local Mask = Player.PlayerGui.Camera.Controllers.NPC

local function DoDialog()
	local t1 = State.Task1
	local rbc = StateConfig.rbc_enabled == true and t1 ~= nil and t1.Name == "rbc"
	local cancel = not rbc
	local first = rbc

	--[[ if
		rbc
		and not string.find(Dialog.TextBox.Text, "BEEP", 1, true)
		and not string.find(Dialog.TextBox.Text, "Welcome User", 1, true)
	then
		window.ToggleSwitch(tabs.rbc.enabled, false)
		cancel = true
		first = nil
	end ]]

	while Dialog.Visible and RunService.Heartbeat:Wait() do
		if Context.Cancelled then
			return false
		end

		if Options.Visible then
			local option = Options.Option1
			local found_cancel = false

			if cancel then
				for _, v in Options:GetChildren() do
					if v:IsA("TextButton") and v.Visible and string.find(v.Text, "Cancel", 1, true) then
						found_cancel = true
						option = v
						break
					end
				end
			elseif first and string.find(option.Text, "Present", 1, true) and Options.Option2.Visible then
				option = Options.Option2
			end

			if not first or not found_cancel then
				local new_option = if Options.Option3.Visible
					then Options.Option3
					elseif Options.Option2.Visible then Options.Option2
					else nil

				if new_option then
					option = new_option
				end
			end

			local conns = getconnections(option.MouseButton1Click)
			for _, conn in conns do
				local fn = conn.Function
				if fn then
					SecureCall(fn, Mask)
				end
			end
		else
			local conns = getconnections(Dialog.ButtonOverlay.MouseButton1Click)
			for _, conn in conns do
				local fn = conn.Function
				if fn then
					SecureCall(fn, Mask)
				end
			end
		end
	end

	return true
end

Manager.Add("menus", function(context)
	--[[ const pos = State.Root.Position
	if
		min
		and max
		and pos.X >= min.X
		and pos.X <= max.X
		and pos.Y >= min.Y
		and pos.Y <= max.Y
		and pos.Z >= min.Z
		and pos.Z <= max.Z
		and antchallenge(context, min, max)
	then
		return true
	end ]]

	if Dialog.Visible then
		--todo StateQuests.Current = nil
		--StateQuests.LastCheck = 0

		local ok = DoDialog()
		task.wait(0.25)

		if not ok then
			return false
		end
	end

	if MinigameLayer.Visible then
		for _, match_game in MinigameLayer:GetChildren() do
			if not match_game:IsA("ImageLabel") then
				continue
			end

			local grids = match_game:FindFirstChild("GuiGrid")
			local chances = match_game:FindFirstChild("ChancesFrame")
			local chances_label = if chances then chances:FindFirstChild("CountLabel") else nil

			if
				grids
				and chances_label
				and match_game.Position.Y.Scale ~= 1
				and chances_label:IsA("TextLabel")
				and chances_label.Text ~= "0"
			then
				for _, grid in ipairs(grids:GetChildren()) do
					if grid:FindFirstChild("MemoryMatchGuiSlot") then
						MemoryMatch()

						--in case there are other menus after like quests
						return false
					end
				end
			end
		end
	end

	return true
end)
Manager.EnabledTasks.menus = true

return {
	Dialog = Dialog,
	DoDialog = DoDialog,
}
end

__ATLAS_MODS["@s/tasks/main/20.quests"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local ConfigValues = __ATLAS_REQUIRE("@s/core/config").Values

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local SecureCall = Remotes.SecureCall
local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer
local ReplicatedStorage = Services.ReplicatedStorage

local Quests = __ATLAS_REQUIRE("@s/features/quests")
local StateQuests = Quests.State
local Field = __ATLAS_REQUIRE("@s/movement/field")
local Move = __ATLAS_REQUIRE("@s/movement").Move
local WalkTo = __ATLAS_REQUIRE("@s/movement/walk").WalkTo
local Shops = __ATLAS_REQUIRE("@s/movement/shops")
local Equip = __ATLAS_REQUIRE("@s/features/equipment").Equip
local DoMemoryMatch = __ATLAS_REQUIRE("@s/features/memory_match")
local Menus = __ATLAS_REQUIRE("@s/tasks/main/2.menus")
local Webhook = __ATLAS_REQUIRE("@s/integrations/webhook")
local HiveCells = __ATLAS_REQUIRE("@s/utils/hive_cells")

local QUEST_MOB_TARGETS = {
	Ladybug = { Spawner = "Ladybug Bush", Field = "Clover Field" },
	["Rhino Beetle"] = { Spawner = "Rhino Bush", Field = "Clover Field" },
	Spider = { Spawner = "Spider Cave", Field = "Spider Field" },
	Mantis = { Spawner = "ForestMantis1", Field = "Pine Tree Forest" },
	Scorpion = { Spawner = "RoseBush", Field = "Rose Field" },
	Werewolf = { Spawner = "WerewolfCave", Field = "Cactus Field" },
	["King Beetle"] = { Spawner = "King Beetle Cave", Field = "Clover Field" },
	["Tunnel Bear"] = { Spawner = "TunnelBear", Field = "White HQ" },
	["Coconut Crab"] = { Spawner = "CoconutCrab", Field = "Coconut Field" },
}

local MEMORY_MATCH_BOARDS = {
	"Memory Match",
	"Mega Memory Match",
	"Extreme Memory Match",
}

local DEFAULT_COLOR_FIELDS = {
	Blue = "Pine Tree Forest",
	Red = "Rose Field",
	White = "Spider Field",
}

local BEAR_KEY_BY_NPC = {
	["Bee Bear"] = "beebear",
	["Spirit Bear"] = "spiritbear",
	["Gummy Bear"] = "gummybear",
	["Onett"] = "onett",
	["Dapper Bear"] = "dapperbear",
	["Science Bear"] = "sciencebear",
	["Black Bear"] = "blackbear",
	["Mother Bear"] = "motherbear",
	["Panda Bear"] = "pandabear",
	["Brown Bear"] = "brownbear",
	["Polar Bear"] = "polarbear",
	["Bucko Bee"] = "buckobee",
	["Riley Bee"] = "rileybee",
	["Honey Bee"] = "honeybee",
}

local BEAR_SUBSTR_KEYS = {
	{ Match = "Bee Bear", Key = "beebear" },
	{ Match = "Gummy Bear", Key = "gummybear" },
	{ Match = "Spirit Bear", Key = "spiritbear" },
	{ Match = "Dapper Bear", Key = "dapperbear" },
	{ Match = "Science Bear", Key = "sciencebear" },
	{ Match = "Black Bear", Key = "blackbear" },
	{ Match = "Mother Bear", Key = "motherbear" },
	{ Match = "Panda Bear", Key = "pandabear" },
	{ Match = "Brown Bear", Key = "brownbear" },
	{ Match = "Polar Bear", Key = "polarbear" },
	{ Match = "Bucko Bee", Key = "buckobee" },
	{ Match = "Riley Bee", Key = "rileybee" },
	{ Match = "Honey Bee", Key = "honeybee" },
	{ Match = "Onett", Key = "onett" },
}

local FIELD_PRIMARY_COLOR = {
	["Pine Tree Forest"] = "Blue",
	["Blue Flower Field"] = "Blue",
	["Bamboo Field"] = "Blue",
	["Stump Field"] = "Blue",
	["Rose Field"] = "Red",
	["Pepper Patch"] = "Red",
	["Strawberry Field"] = "Red",
	["Mushroom Field"] = "Red",
	["Spider Field"] = "White",
	["Pumpkin Patch"] = "White",
	["Pineapple Patch"] = "White",
	["Dandelion Field"] = "White",
	["Sunflower Field"] = "White",
	["Coconut Field"] = "White",
}

-- Rare/Mythic/Event bees are never overwritten by automatic quest Royal Jelly
local PROTECTED_BEES = {
	Fuzzy = true, Buoyant = true, Precise = true, Spicy = true, Tadpole = true, Vector = true,
	Bear = true, Cobalt = true, Crimson = true, Digital = true, Festive = true, Gummy = true,
	Photon = true, Puppy = true, Tabby = true, Vicious = true, Windy = true,
}

local RAGE_FIELDS = { "Spider Field", "Clover Field", "Rose Field" }
local EMPTY_TABLE = {}

local REFRESH_INTERVAL = 5
local CLAIM_CHECK_INTERVAL = 5
local PRIORITY_SCAN_INTERVAL = 2
local last_refresh = 0
local last_claim_check = -math.huge
local last_gumdrop_use = 0
local last_priority_step = 0
local last_priority_scan = -math.huge
local active_quest_field = nil

local function field_matches_color(field_name, color)
	if type(field_name) ~= "string" or type(color) ~= "string" then
		return false
	end
	if color == "Blue" and type(Field.ListBlue) == "function" then
		local list = Field.ListBlue()
		if type(list) == "table" and #list > 0 then
			return table.find(list, field_name) ~= nil
		end
	elseif color == "Red" and type(Field.ListRed) == "function" then
		local list = Field.ListRed()
		if type(list) == "table" and #list > 0 then
			return table.find(list, field_name) ~= nil
		end
	elseif color == "White" and type(Field.ListWhite) == "function" then
		local list = Field.ListWhite()
		if type(list) == "table" and #list > 0 then
			return table.find(list, field_name) ~= nil
		end
	end
	return FIELD_PRIMARY_COLOR[field_name] == color
end

local function has_any_true(tbl)
	if type(tbl) ~= "table" then
		return false
	end
	for _, v in tbl do
		if v == true then
			return true
		end
	end
	return false
end

local function resolve_quest_field(quest)
	if type(quest.Field) == "string" and Field.FieldNames[quest.Field] then
		return quest.Field
	end
	if type(quest.Color) == "string" then
		local col = quest.Color
		local pref = nil
		if col == "Blue" then
			pref = ConfigValues["quest_best_blue_field"]
		elseif col == "Red" then
			pref = ConfigValues["quest_best_red_field"]
		elseif col == "White" then
			pref = ConfigValues["quest_best_white_field"]
		end
		if type(pref) == "string" and pref ~= "Auto" and Field.FieldNames[pref] then
			return pref
		end
		return DEFAULT_COLOR_FIELDS[col]
	end
	return nil
end

local function has_any_claim_enabled()
	return has_any_true(StateConfig.quest_claim)
end

local function is_quest_complete(progress)
	if type(progress) ~= "table" or #progress == 0 then
		return false
	end
	for _, p in progress do
		if type(p) ~= "table" or type(p[1]) ~= "number" or p[1] < 1 then
			return false
		end
	end
	return true
end

local function try_claim_completed_quests(cache_override, progress_out)
	local claim_map = StateConfig.quest_claim
	if not has_any_true(claim_map) then
		return false
	end

	local cache = cache_override
	if type(cache) ~= "table" then
		local ok, fetched = pcall(Remotes.Cache)
		if not ok or type(fetched) ~= "table" then
			return false
		end
		cache = fetched
	end
	if type(cache.Quests) ~= "table" or type(cache.Quests.Active) ~= "table" then
		return false
	end

	local npcs_folder = if workspace then workspace:FindFirstChild("NPCs") else nil
	if not npcs_folder then
		return false
	end

	for _, active_q in cache.Quests.Active do
		if Context.Cancelled or not State.Active then
			return false
		end

		local qdata = Remotes.QuestData[active_q.Name]
		if not qdata or type(qdata.NPC) ~= "string" or claim_map[qdata.NPC] ~= true then
			continue
		end

		local tasks = qdata.Tasks
		local prog_ok, progress = pcall(Remotes.QuestProgress, tasks, cache, active_q.StartValues, qdata.Name)
		if prog_ok and type(progress) == "table" and progress_out then
			progress_out[active_q.Name] = progress
		end
		if not prog_ok or not is_quest_complete(progress) then
			continue
		end

		local npc_obj = npcs_folder:FindFirstChild(qdata.NPC)
		local platform = if npc_obj then npc_obj:FindFirstChild("Platform") else nil
		if not npc_obj or not platform or not platform:IsA("BasePart") then
			continue
		end

		if State.Console then
			State.Console.Status(true, `Claiming quest: {qdata.Name} ({qdata.NPC})`)
		end

		if not Move(platform.Position + Vector3.new(0, 3, 0), qdata.NPC) then
			continue
		end
		-- Only throttle idle claim scans; an attempted NPC claim already yields via Move/wait.
		last_claim_check = -math.huge
		if Context.Cancelled or not State.Active then
			return false
		end

		task.wait(0.25)
		local interacted, result = pcall(Remotes.Button, "NPCs", false, Player, npc_obj)
		if not interacted or result == false then return false end
		task.wait(0.4)
		if Context.Cancelled or not State.Active or type(Menus.DoDialog) ~= "function" then return false end
		local dialog_ok, completed = pcall(Menus.DoDialog)
		if not dialog_ok or not completed then return false end

		-- A dialog can close without awarding the quest. Only announce a
		-- completion after the active quest list confirms it.
		task.wait(0.4)
		local refreshed, updated = pcall(Remotes.Cache)
		if not refreshed or type(updated) ~= "table" or type(updated.Quests) ~= "table"
			or type(updated.Quests.Active) ~= "table" then return false end
		for _, remaining in updated.Quests.Active do
			if remaining.Name == active_q.Name then return false end
		end

		local title = qdata.Name
		if type(qdata.DisplayName) == "string" then
			title = qdata.DisplayName
		elseif type(qdata.DisplayName) == "function" then
			local tok, tval = pcall(SecureCall, qdata.DisplayName, ReplicatedStorage.Gui.QuestMenu.QuestMenuData, cache)
			if tok and type(tval) == "string" then
				title = tval
			end
		end

		if type(Webhook.NotifyQuestDone) == "function" then
			task.spawn(Webhook.NotifyQuestDone, qdata.NPC, title)
		end
		last_refresh = 0
		last_claim_check = -math.huge
		active_quest_field = nil
		return true
	end

	return false
end

local function get_bear_rank(npc)
	if StateConfig.quest_bear_priority ~= true or type(npc) ~= "string" then
		return 100
	end
	local key = BEAR_KEY_BY_NPC[npc]
	if not key then
		for _, entry in BEAR_SUBSTR_KEYS do
			if string.find(npc, entry.Match, 1, true) then
				key = entry.Key
				break
			end
		end
	end
	if not key then
		return 100
	end
	local val = ConfigValues[`quest_bear_prio_{key}`]
	return if type(val) == "number" then val else 100
end

local function find_hive_cell(cache, filter_fn)
	local found_c, found_r, found_cell = nil, nil, nil
	HiveCells.ForEachCell(cache, function(c, r, cell)
		if HiveCells.GetBeeType(cell) and filter_fn(c, r, cell) then
			found_c, found_r, found_cell = c, r, cell
			return true
		end
		return false
	end)
	return found_c, found_r, found_cell
end

local function is_bee_rj_allowed(cell)
	local bee_type = HiveCells.GetBeeType(cell)
	if not bee_type then
		return false
	end
	if HiveCells.HasTrait(cell, "Gifted") then
		return false
	end
	if PROTECTED_BEES[bee_type] then
		return false
	end
	local bl = ConfigValues["quest_rj_bee_bl"]
	local full_name = bee_type .. "Bee"
	if type(bl) == "table" and (bl[full_name] == true or bl[bee_type] == true) then
		return false
	end
	return true
end

local function any_bee_filter(_c, _r, _cell)
	return true
end

local function rj_bee_filter(_c, _r, cell)
	return is_bee_rj_allowed(cell)
end

local function try_priority_quests(cache_override)
	local now = os.clock()
	if now - last_priority_step < 3 then
		return false
	end
	if #StateQuests.Priority == 0 then
		return false
	end

	local cache = cache_override
	if type(cache) ~= "table" then
		local ok, fetched = pcall(Remotes.Cache)
		if not ok or type(fetched) ~= "table" then
			return false
		end
		cache = fetched
	end

	local spawn_pos = if Player and Player.SpawnPos and Player.SpawnPos.Value
		then Player.SpawnPos.Value.Position
		else nil

	local toys_checked = false
	local toys_folder = nil
	local function get_toys()
		if not toys_checked then
			toys_checked = true
			toys_folder = if workspace then workspace:FindFirstChild("Toys") else nil
		end
		return toys_folder
	end

	local ordered = {}
	local prio_xmas = StateConfig.quest_xmas_prio == true
	for idx, q in StateQuests.Priority do
		if q.Type ~= "Rage" then
			table.insert(ordered, {
				q = q,
				idx = idx,
				xmas = if prio_xmas and q.Theme == "Xmas" then 0 else 1,
				rank = get_bear_rank(q.NPC),
				prog = if type(q.ProgressRatio) == "number" then q.ProgressRatio else 0,
			})
		end
	end
	table.sort(ordered, function(a, b)
		if a.xmas ~= b.xmas then return a.xmas < b.xmas end
		if a.rank ~= b.rank then return a.rank < b.rank end
		if math.abs(a.prog - b.prog) > 1e-4 then return a.prog > b.prog end
		return a.idx < b.idx
	end)

	for _, entry in ordered do
		local q = entry.q
		if Context.Cancelled or not State.Active then
			return false
		end

		if q.Type == "Feed" and StateConfig.quest_feed_bees == true then
			local item_name = if type(q.Item) == "string" then q.Item else "Treat"
			local have = if type(cache.Eggs) == "table" then (cache.Eggs[item_name] or 0) else 0
			if have > 0 and spawn_pos then
				local col, row = find_hive_cell(cache, any_bee_filter)
				if col and row and Move(spawn_pos, "Hive (Quest Feed)") then
					last_priority_step = now
					local feed_qty = math.min(have, 50)
					pcall(Remotes.Event.ConstructHiveCellFromEgg, col, row, item_name, feed_qty)
					task.wait(0.4)
					return true
				end
			end
		elseif q.Type == "Level" and StateConfig.quest_level_bees == true then
			-- Find lowest-level bee in hive
			local best_c, best_r, best_lvl = nil, nil, math.huge
			HiveCells.ForEachCell(cache, function(c, r, cell)
				if HiveCells.GetBeeType(cell) then
					local lvl = if type(cell.Lvl) == "number" then cell.Lvl else 1
					if lvl < best_lvl then
						best_lvl = lvl
						best_c = c
						best_r = r
					end
				end
				return false
			end)
			if best_c and best_r and spawn_pos then
				local treats = if type(cache.Eggs) == "table" then (cache.Eggs.Treat or 0) else 0
				if treats < 50 and StateConfig.quest_treats == true then
					if Move(Shops.TreatShop, "Treat Shop (Quest Level)") then
						last_priority_step = now
						pcall(Remotes.Event.ItemPackageEvent, "Purchase", { Category = "Eggs", Type = "Treat", Amount = 100 })
						task.wait(0.4)
						return true
					end
				elseif treats > 0 and Move(spawn_pos, "Hive (Quest Level)") then
					last_priority_step = now
					local ok_b, need = pcall(Remotes.Event.GetBondToLevel, best_c, best_r, "Treat")
					local qty = if ok_b and type(need) == "number" and need > 0
						then math.min(treats, math.ceil(need / 10))
						else math.min(treats, 50)
					pcall(Remotes.Event.ConstructHiveCellFromEgg, best_c, best_r, "Treat", qty)
					task.wait(0.4)
					return true
				end
			end
		elseif q.Type == "RJ" and StateConfig.quest_rj == true then
			local rj_count = if type(cache.Eggs) == "table" then (cache.Eggs.RoyalJelly or 0) else 0
			if rj_count > 0 and spawn_pos then
				local col, row = find_hive_cell(cache, rj_bee_filter)
				if col and row and Move(spawn_pos, "Hive (Quest RJ)") then
					last_priority_step = now
					pcall(Remotes.Event.ConstructHiveCellFromEgg, col, row, "RoyalJelly", 1)
					task.wait(0.5)
					return true
				end
			end
		elseif q.Type == "Tool" and type(q.Tool) == "string" and StateConfig.quest_tools == true then
			last_priority_step = now
			pcall(Equip, q.Tool)
		elseif q.Type == "Share" and StateConfig.quest_share_beans == true then
			local beans = if type(cache.Eggs) == "table" then (cache.Eggs.JellyBeans or 0) else 0
			if beans > 0 and State.FieldName and Field.Find(State.Root.Position) == State.FieldName then
				last_priority_step = now
				pcall(Remotes.Event.PlayerActivesCommand, { Name = "Jelly Beans" })
				return true
			end
		elseif q.Type == "Craft" and StateConfig.quest_craft == true then
			-- Idle Blender only: never cancel user's active craft or spend Tickets
			if cache.BlenderState == nil and type(q.Item) == "string" and q.Item ~= "" then
				local toys = get_toys()
				local blender = if toys then toys:FindFirstChild("Blender") else nil
				local platform = if blender then blender:FindFirstChild("Platform") else nil
				local target_pos = if platform and platform:IsA("BasePart")
					then platform.Position + Vector3.new(0, 3, 0)
					else Shops.BadgeBearersGuild
				if Move(target_pos, "Blender (Quest Craft)") then
					last_priority_step = now
					local remaining = if type(q.Progress) == "table" and type(q.Progress[2]) == "number"
						then math.clamp(math.ceil(q.Progress[2]), 1, 25)
						else 1
					pcall(Remotes.Event.BlenderCommand, "PlaceOrder", {
						Recipe = (q.Item:gsub("[%s%-]", "")),
						Count = remaining,
					})
					task.wait(0.5)
					return true
				end
			end
		elseif q.Type == "Mob" and StateConfig.quest_mobs == true and type(q.MonsterType) == "string" then
			local mob = QUEST_MOB_TARGETS[q.MonsterType]
			if mob and Remotes.IsMobReady(mob.Spawner) then
				local zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
				local zone = if zones then zones:FindFirstChild(mob.Field) else nil
				if zone and zone:IsA("BasePart") and Move(zone.Position + Vector3.new(0, 3, 0), `Quest Mob: {q.MonsterType}`) then
					last_priority_step = now
					local deadline = os.clock() + 14
					local angle = 0
					while os.clock() < deadline and State.Active and not Context.Cancelled and Remotes.IsMobReady(mob.Spawner) do
						angle += 0.9
						WalkTo(State.Humanoid, State.Root, zone.Position + Vector3.new(math.cos(angle) * 12, 3, math.sin(angle) * 12), 4)
						task.wait(0.25)
					end
					return true
				end
			end
		elseif q.Type == "Toy" and StateConfig.quest_toys == true and type(q.Toy) == "string" then
			local toys = get_toys()
			local toy_obj = if toys then toys:FindFirstChild(q.Toy) else nil
			local platform = if toy_obj then toy_obj:FindFirstChild("Platform") else nil
			if toy_obj and platform and platform:IsA("BasePart") then
				local ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, toy_obj)
				if ok_t and color ~= "Red" and disabled ~= true and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true)) then
					if Move(platform.Position + Vector3.new(0, 3, 0), `Quest Toy: {q.Toy}`) then
						last_priority_step = now
						task.wait(0.25)
						pcall(Remotes.Button, "Toys", false, Player, toy_obj)
						task.wait(0.5)
						return true
					end
				end
			end
		elseif q.Type == "Match" and StateConfig.quest_memory_match == true then
			local toys = get_toys()
			if toys then
				for _, board_name in ipairs(MEMORY_MATCH_BOARDS) do
					local board = toys:FindFirstChild(board_name)
					local platform = if board then board:FindFirstChild("Platform") else nil
					if board and platform and platform:IsA("BasePart") then
						local ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, board)
						if ok_t and color ~= "Red" and disabled ~= true and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true)) then
							if Move(platform.Position + Vector3.new(0, 3, 0), `Quest Match: {board_name}`) then
								last_priority_step = now
								task.wait(0.25)
								pcall(Remotes.Button, "Toys", false, Player, board)
								task.wait(0.6)
								pcall(DoMemoryMatch)
								return true
							end
						end
					end
				end
			end
		elseif q.Type == "Donate" and StateConfig.quest_windshrine == true then
			local last = if type(Remotes.StatTools) == "table" and type(Remotes.StatTools.GetLastCooldownTime) == "function"
				then Remotes.StatTools.GetLastCooldownTime(cache, "WindShrine")
				else nil
			local now_srv = if workspace and type(workspace.GetServerTimeNow) == "function"
				then workspace:GetServerTimeNow()
				else os.time()
			if type(last) ~= "number" or (now_srv - last) >= 3600 then
				local eggs = if type(cache.Eggs) == "table" then cache.Eggs else EMPTY_TABLE
				local item_key = if type(q.Item) == "string" and (eggs[q.Item] or 0) > 0
					then q.Item
					elseif (eggs.Treat or 0) > 0 then "Treat"
					else nil
				local npcs = if workspace then workspace:FindFirstChild("NPCs") else nil
				local shrine = if npcs then npcs:FindFirstChild("Wind Shrine") else nil
				local platform = if shrine then shrine:FindFirstChild("Platform") else nil
				if item_key and platform and platform:IsA("BasePart") and Move(platform.Position + Vector3.new(0, 3, 0), "Wind Shrine (Quest)") then
					last_priority_step = now
					pcall(Remotes.Event.WindShrineDonation, item_key, 1)
					pcall(Remotes.Event.WindShrineTrigger)
					task.wait(0.8)
					return true
				end
			end
		end
	end

	return false
end

local function count_field_overlap(field_name)
	local count = 0
	for _, q in StateQuests.List do
		if q.Type == "Farm" or q.Type == "Goo" or q.Type == "Blooms" or q.Type == "Duped" then
			if type(q.Field) == "string" and q.Field == field_name then
				count += 1
			elseif type(q.Field) ~= "string" and type(q.Color) == "string" and field_matches_color(field_name, q.Color) then
				count += 1
			end
		end
	end
	if StateConfig.quest_rage_tokens == true and table.find(RAGE_FIELDS, field_name) ~= nil then
		for _, q in StateQuests.Priority do
			if q.Type == "Rage" then
				count += 1
				break
			end
		end
	end
	return count
end

local function resolve_synergy_field(quest)
	if quest.Type == "Rage" then
		local best_rf = nil
		local best_ov = -1
		for _, field_name in RAGE_FIELDS do
			if Field.FieldNames[field_name] then
				local ov = count_field_overlap(field_name)
				if ov > best_ov then
					best_ov = ov
					best_rf = field_name
				end
			end
		end
		return best_rf
	end

	if type(quest.Field) == "string" and Field.FieldNames[quest.Field] then
		return quest.Field
	end

	if type(quest.Color) == "string" then
		-- Prefer a specific active quest field of the same color so both quests advance simultaneously
		local best_syn = nil
		local best_ov = 0
		for _, other in StateQuests.List do
			if type(other.Field) == "string" and Field.FieldNames[other.Field] and field_matches_color(other.Field, quest.Color) then
				local ov = count_field_overlap(other.Field)
				if ov > best_ov then
					best_ov = ov
					best_syn = other.Field
				end
			end
		end
		if best_syn then
			return best_syn
		end
	end

	return resolve_quest_field(quest)
end

local function score_farm_candidate(q, target_field, overlap)
	local score = 0
	if StateConfig.quest_xmas_prio == true and q.Theme == "Xmas" then
		score += 100000
	end
	if StateConfig.quest_bear_priority == true then
		score += (100 - math.clamp(get_bear_rank(q.NPC), 1, 100)) * 1000
	end
	score += overlap * 250
	if q.Type2 == "Field" or (type(q.Field) == "string" and q.Field ~= "") then
		score += 60
	elseif q.Type == "Rage" then
		score += 30
	end
	local prog = if type(q.ProgressRatio) == "number"
		then math.clamp(q.ProgressRatio, 0, 1)
		elseif type(q.Progress) == "table" and type(q.Progress[1]) == "number" then math.clamp(q.Progress[1], 0, 1)
		else 0
	score += prog * 150
	if active_quest_field ~= nil and target_field == active_quest_field then
		score += 40
	end
	return score
end

local function pick_farm_quest()
	local best = nil
	local best_field = nil
	local best_overlap = 0
	local best_score = -math.huge

	for _, q in StateQuests.List do
		if q.Type == "Farm" or q.Type == "Goo" or q.Type == "Blooms" or q.Type == "Duped" then
			local tf = resolve_synergy_field(q)
			if tf then
				local ov = math.max(1, count_field_overlap(tf))
				local sc = score_farm_candidate(q, tf, ov)
				if sc > best_score then
					best_score = sc
					best = q
					best_field = tf
					best_overlap = ov
				end
			end
		end
	end

	if StateConfig.quest_rage_tokens == true then
		for _, q in StateQuests.Priority do
			if q.Type == "Rage" then
				local tf = resolve_synergy_field(q)
				if tf then
					local ov = math.max(1, count_field_overlap(tf))
					local sc = score_farm_candidate(q, tf, ov)
					if sc > best_score then
						best_score = sc
						best = q
						best_field = tf
						best_overlap = ov
					end
				end
			end
		end
	end

	active_quest_field = best_field
	return best, best_field, best_overlap
end

local function reset_quest_selection()
	active_quest_field = nil
end

Manager.Add("quests", function()
	local enabled = StateConfig.quest_enabled == true
	local can_claim = has_any_claim_enabled()

	if not enabled and not can_claim then
		Manager.EnabledTasks.quests = nil
		return true
	end

	local now = os.clock()
	local tick_cache = nil
	local tick_progress = nil
	local function get_tick_cache()
		if tick_cache ~= nil then
			return tick_cache
		end
		local ok, fetched = pcall(Remotes.Cache)
		if ok and type(fetched) == "table" then
			tick_cache = fetched
			return fetched
		end
		return nil
	end

	-- 1. Claim completed quests first (throttled to avoid per-tick Cache + QuestProgress churn)
	if can_claim and (now - last_claim_check) >= CLAIM_CHECK_INTERVAL then
		last_claim_check = now
		local cache = get_tick_cache()
		if cache then
			tick_progress = {}
			if try_claim_completed_quests(cache, tick_progress) then
				return true
			end
		end
	end

	if not enabled then
		return true
	end

	-- 2. Refresh parsed quest objectives periodically (reuses tick cache + progress)
	if now - last_refresh >= REFRESH_INTERVAL then
		last_refresh = now
		last_priority_scan = -math.huge
		local cache = get_tick_cache()
		if cache then
			pcall(Quests.Refresh, cache, tick_progress)
		end
	end

	-- 2b. Handle non-pollen priority objectives (Feed / Level / RJ / Tool / Share)
	if #StateQuests.Priority > 0 and (now - last_priority_scan) >= PRIORITY_SCAN_INTERVAL then
		local cache = get_tick_cache()
		if cache and try_priority_quests(cache) then
			last_priority_scan = -math.huge
			return true
		end
		last_priority_scan = now
	end

	-- 3. Override farming field for active Farm/Goo/Blooms/Duped/Rage quest objective
	if (Context).FarmClaimed then
		return true
	end
	local quest, resolved_field, overlap = pick_farm_quest()
	if not quest then
		return true
	end

	local target_field = resolved_field or resolve_quest_field(quest)
	if not target_field then
		return true
	end

	if target_field ~= State.FieldName then
		Field.Set(target_field, true, true)
	end

	if
		quest.Type == "Goo"
		and ConfigValues["quest_goo_method"] == "Gumdrops"
		and (now - last_gumdrop_use) >= 4
		and Field.Find(State.Root.Position) == target_field
	then
		last_gumdrop_use = now
		pcall(Remotes.Event.PlayerActivesCommand, { Name = "Gumdrops" })
	end

	if State.Console then
		local pct = math.floor(math.clamp(quest.ProgressRatio or 0, 0, 1) * 100 + 0.5)
		local ov_txt = if overlap > 1 then `{overlap}x overlap, ` else ""
		State.Console.Status(true, `Quest: {quest.Title} -> {target_field} ({ov_txt}{pct}%)`)
	end
	return "farm"
end)

if StateConfig.quest_enabled == true or has_any_claim_enabled() then
	Manager.EnabledTasks.quests = true
end

return {
	ResolveQuestField = resolve_quest_field,
	IsQuestComplete = is_quest_complete,
	PickFarmQuest = pick_farm_quest,
	ResetQuestSelection = reset_quest_selection,
	IsBeeRJAllowed = is_bee_rj_allowed,
	GetBearRank = get_bear_rank,
	TryPriorityQuests = try_priority_quests,
}
end

__ATLAS_MODS["@s/tasks/main/21.ant"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer
local Move = __ATLAS_REQUIRE("@s/movement").Move
local WalkTo = __ATLAS_REQUIRE("@s/movement/walk").WalkTo
local Quests = __ATLAS_REQUIRE("@s/features/quests")

local ANT_ARENA_CENTER = Vector3.new(96, 33, 495)
local ANT_X, ANT_Y, ANT_Z = ANT_ARENA_CENTER.X, ANT_ARENA_CENTER.Y, ANT_ARENA_CENTER.Z
local UP_3 = Vector3.new(0, 3, 0)
local last_stinger = 0
local last_starsaw = 0

local function wants_ant_challenge()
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

local function has_ant_pass(cache)
	return type(cache) == "table" and type(cache.Eggs) == "table" and (cache.Eggs["AntPass"] or 0) > 0
end

local function maybe_use_ant_combat_buffs()
	local now = os.clock()
	if StateConfig["stingers"] == true and (now - last_stinger) >= 28 then
		local wl = StateConfig["stingers_wl"]
		if type(wl) ~= "table" or not next(wl) or wl["Ant Challenge"] == true then
			if not Remotes.GetBuffInfo("Stinger") then
				last_stinger = now
				pcall(Remotes.Event.PlayerActivesCommand, { Name = "Stinger" })
			end
		end
	end
	if StateConfig["starsaw"] == true and (now - last_starsaw) >= 28 then
		local wl = StateConfig["starsaw_wl"]
		if type(wl) ~= "table" or not next(wl) or wl["Ant Challenge"] == true then
			if not Remotes.GetBuffInfo("Star Saw") then
				last_starsaw = now
				pcall(Remotes.Event.PlayerActivesCommand, { Name = "Stinger" })
			end
		end
	end
end

local function try_buy_ant_pass()
	if StateConfig["ant_buy_pass"] ~= true then
		return false
	end
	local toys = if workspace then workspace:FindFirstChild("Toys") else nil
	local dispenser = if toys then (toys:FindFirstChild("Ant Pass Dispenser") or toys:FindFirstChild("Free Ant Pass Dispenser")) else nil
	local platform = if dispenser then dispenser:FindFirstChild("Platform") else nil
	if platform and platform:IsA("BasePart") then
		if Move(platform.Position + Vector3.new(0, 3, 0), "Buy Ant Pass") then
			task.wait(0.25)
			pcall(Remotes.Button, "Toys", false, Player, dispenser)
			task.wait(0.5)
			return true
		end
	end
	local ok = pcall(Remotes.Event.ItemPackageEvent, "Purchase", { Category = "Eggs", Type = "AntPass", Amount = 1 })
	return ok
end

Manager.Add("antchallenge", function()
	if not wants_ant_challenge() then
		Manager.EnabledTasks.antchallenge = nil
		return true
	end

	local ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		return true
	end

	if not has_ant_pass(cache) then
		if not try_buy_ant_pass() then
			return true
		end
	end

	local toys = if workspace then workspace:FindFirstChild("Toys") else nil
	local gate = if toys then toys:FindFirstChild("Ant Challenge") else nil
	local platform = if gate then gate:FindFirstChild("Platform") else nil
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

	local deadline = os.clock() + 135
	local grace_end = deadline - 125
	local angle = 0
	while State.Active and not Context.Cancelled do
		local now = os.clock()
		if now >= deadline then
			break
		end
		if now > grace_end and not Remotes.GetBuffInfo("Ant Challenge") then
			break
		end
		maybe_use_ant_combat_buffs()
		angle += 0.85
		local target = Vector3.new(ANT_X + math.cos(angle) * 26, ANT_Y, ANT_Z + math.sin(angle) * 14)
		WalkTo(State.Humanoid, State.Root, target, 4)
		task.wait(0.2)
	end

	return true
end)

if StateConfig["ant"] == true then
	Manager.EnabledTasks.antchallenge = true
end

return {
	WantsAntChallenge = wants_ant_challenge,
	HasAntPass = has_ant_pass,
	TryBuyAntPass = try_buy_ant_pass,
}
end

__ATLAS_MODS["@s/tasks/main/22.planters"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local HttpService = Services.HttpService
local Field = __ATLAS_REQUIRE("@s/movement/field")
local FindField = Field.Find
local Move = __ATLAS_REQUIRE("@s/movement").Move
local Quests = __ATLAS_REQUIRE("@s/features/quests")

local MAX_ACTIVE_PLANTERS = 3
local NECTAR_MAX_DUR = 86400
local REWARD_COOLDOWN_SEC = 36 * 86400
local REWARD_LOG_PATH = "atlas/_planter_rewards.json"
local DEGRADATION_WINDOW_SEC = 24 * 3600

-- Verified against BSS ReplicatedStorage/PlanterTypes.luau & EggTypes/init.luau
local PLANTER_DISPLAY_TO_KEY = {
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

local KEY_TO_DISPLAY = {}
local KEY_TO_EGG_KEY = {}
for disp, key in PLANTER_DISPLAY_TO_KEY do
	KEY_TO_DISPLAY[key] = disp
	KEY_TO_EGG_KEY[key] = key .. "Planter"
end

local NECTAR_FIELDS = {
	comforting = { "Dandelion Field", "Bamboo Field", "Pine Tree Forest" },
	motivating = { "Mushroom Field", "Blue Flower Field", "Spider Field", "Stump Field", "Rose Field" },
	satisfying = { "Sunflower Field", "Pineapple Patch", "Pumpkin Patch" },
	refreshing = { "Blue Flower Field", "Strawberry Field", "Coconut Field" },
	invigorating = { "Clover Field", "Cactus Field", "Mountain Top Field", "Pepper Patch" },
}

local NECTAR_KEYS = { "comforting", "motivating", "satisfying", "refreshing", "invigorating" }

local NECTAR_BUFF_NAMES = {
	comforting = "Comforting Nectar",
	motivating = "Motivating Nectar",
	satisfying = "Satisfying Nectar",
	refreshing = "Refreshing Nectar",
	invigorating = "Invigorating Nectar",
}








local MONTHLY_REWARDS = {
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

local PLANTER_POLL_INTERVAL = 3

local planted_seen_at = {}
local field_harvest_times = {}
local reward_timestamps = {}
local reward_timestamps_version = 0
local cached_summary_str = nil
local cached_summary_ver = -1
local cached_summary_at = 0
local cached_summary_valid_until = 0
local rewards_loaded = false
local active_cycle_idx = 1
local finishing_cycle = false
local last_idle_log = 0
local last_planter_poll = -math.huge
local last_poll_method = ""
local active_farm_field = nil

local function load_reward_timestamps()
	if rewards_loaded then
		return
	end
	rewards_loaded = true
	if type(isfile) == "function" and type(readfile) == "function" and isfile(REWARD_LOG_PATH) then
		local ok, raw = pcall(readfile, REWARD_LOG_PATH)
		if ok and type(raw) == "string" then
			local dok, parsed = pcall(HttpService.JSONDecode, HttpService, raw)
			if dok and type(parsed) == "table" then
				reward_timestamps = parsed
				reward_timestamps_version += 1
			end
		end
	end
end

local function save_reward_timestamps()
	if type(writefile) ~= "function" then
		return
	end
	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, reward_timestamps)
	if ok and type(encoded) == "string" then
		pcall(writefile, REWARD_LOG_PATH, encoded)
	end
end

local function is_field_degraded(cache, field_name)
	if StateConfig["planters_nectar_ignore_field_degradation"] == true then
		return false
	end
	if type(cache) == "table" and type(cache.PlanterDegradation) == "table" then
		local deg = cache.PlanterDegradation[field_name]
		if type(deg) == "number" and deg >= 2 then
			return true
		end
	end
	local log = field_harvest_times[field_name]
	if type(log) ~= "table" then
		return false
	end
	local cutoff = os.time() - DEGRADATION_WINDOW_SEC
	local recent = 0
	for _, ts in log do
		if ts >= cutoff then
			recent += 1
		end
	end
	return recent >= 3
end

local function record_harvest_telemetry(planter)
	local field_name = if planter.Pos then FindField(planter.Pos) else nil
	local now = os.time()
	if field_name then
		local log = field_harvest_times[field_name] or {}
		local cutoff = now - DEGRADATION_WINDOW_SEC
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

	local disp = KEY_TO_DISPLAY[tostring(planter.Type)]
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

local function has_planter_in_inventory(cache, planter_key)
	if type(cache) ~= "table" or type(cache.Eggs) ~= "table" then
		return false
	end
	local egg_key = KEY_TO_EGG_KEY[planter_key] or (planter_key .. "Planter")
	local count = cache.Eggs[egg_key]
	return type(count) == "number" and count > 0
end

local function pick_monthly_reward_plan(cache, deployed, occupied_fields)
	if StateConfig["planters_rewards_enabled"] ~= true then
		return nil, nil
	end
	load_reward_timestamps()
	local now = os.time()
	local targets = StateConfig["planters_rewards_targets"]
	local do_swirled = StateConfig["planters_rewards_swirled"] == true
	local do_caustic = StateConfig["planters_rewards_caustic"] == true
	local swirled_p = StateConfig["planters_rewards_swirled_p"]
	local caustic_p = StateConfig["planters_rewards_caustic_p"]

	for _, spec in MONTHLY_REWARDS do
		if type(targets) == "table" and next(targets) and targets[spec.Id] ~= true then
			continue
		end
		if spec.Wax == "Swirled" then
			if not do_swirled then
				continue
			end
			if type(swirled_p) == "table" and next(swirled_p) and swirled_p[spec.Planter] ~= true then
				continue
			end
		else
			if not do_caustic then
				continue
			end
			if type(caustic_p) == "table" and next(caustic_p) and caustic_p[spec.Planter] ~= true then
				continue
			end
		end

		local last = reward_timestamps[spec.Id]
		if type(last) == "number" and (now - last) < REWARD_COOLDOWN_SEC then
			continue
		end

		local pkey = PLANTER_DISPLAY_TO_KEY[spec.Planter]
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

local function pick_quest_planter_plan(cache, deployed, occupied_fields)
	if StateConfig["quest_enabled"] ~= true or StateConfig["quest_planters"] ~= true then
		return nil, nil
	end
	local qlist = Quests.State.Planters
	if type(qlist) ~= "table" or #qlist == 0 then
		return nil, nil
	end

	local allowed = StateConfig["quest_allowed_planters"]
	local function pick_allowed_planter(specific)
		if type(specific) == "string" and PLANTER_DISPLAY_TO_KEY[specific] then
			local pk = PLANTER_DISPLAY_TO_KEY[specific]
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
			local disp = pick_allowed_planter(q.Planter)
			if disp then
				return disp, q.Field
			end
		elseif type(q.NectarType) == "string" then
			local nkey = string.lower(q.NectarType)
			local fields = NECTAR_FIELDS[nkey]
			local disp = pick_allowed_planter(q.Planter)
			if fields and disp then
				for _, fname in fields do
					if not occupied_fields[fname] and Field.FieldNames[fname] then
						return disp, fname
					end
				end
			end
		elseif type(q.Planter) == "string" then
			local disp = pick_allowed_planter(q.Planter)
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

local function get_active_planters()
	local out = {}
	if type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
		return nil
	end
	local ok, list = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
	if not ok or type(list) ~= "table" then
		return nil
	end
	local now = os.time()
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

local function is_smoking(planter)
	if type(planter) ~= "table" or not planter.PotModel then
		return false
	end
	local ok, found = pcall(function()
		for _, desc in planter.PotModel:GetDescendants() do
			if desc:IsA("ParticleEmitter") and desc.Enabled then
				local n = desc.Name:lower()
				if n:find("smoke", 1, true) or n:find("puff", 1, true) then
					return true
				end
			end
		end
		return false
	end)
	return ok and found == true
end

local function find_field_part(field_name)
	local zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
	local zone = if zones then zones:FindFirstChild(field_name) else nil
	if zone and zone:IsA("BasePart") then
		return zone
	end
	return nil
end

-- List order changes when a planter is collected. Only use a slot matching
-- both the configured planter type and one of its selected fields.
local function manual_slot(planter)
	local field = if planter.Pos then FindField(planter.Pos) else nil
	if not field then return nil end
	for i = 1, 3 do
		local prefix = `planters_manual_planter{i}_`
		local display = StateConfig[prefix .. "planter"]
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

local function cycle_matches(planter, index)
	local field = if planter.Pos then FindField(planter.Pos) else nil
	if not field then return false end
	local prefix = `planters_cycles_cycle{index}_`
	for i = 1, 3 do
		local display = StateConfig[prefix .. "planter" .. tostring(i)]
		if type(display) == "string" and PLANTER_DISPLAY_TO_KEY[display] == planter.Type
			and StateConfig[prefix .. "field" .. tostring(i)] == field then
			return true
		end
	end
	return false
end

local function select_cycle(start)
	for offset = 0, 4 do
		local index = (start - 1 + offset) % 5 + 1
		local prefix = `planters_cycles_cycle{index}_`
		for i = 1, 3 do
			local display = StateConfig[prefix .. "planter" .. tostring(i)]
			if type(display) == "string" and PLANTER_DISPLAY_TO_KEY[display] then
				active_cycle_idx = index
				return true
			end
		end
	end
	return false
end

local function should_harvest(planter, method)
	local growth = if type(planter.GrowthPercent) == "number" then planter.GrowthPercent * 100 else 0
	local now = os.time()
	local seen = if type(planter.ActorID) == "number" then planted_seen_at[planter.ActorID] or now else now
	local elapsed_hours = (now - seen) / 3600

	local ignore_smoking = false
	local use_pct = true
	local target_pct = 100
	local use_time = false
	local target_hours = 4

	if method == "Manual" then
		local slot_idx = manual_slot(planter)
		if not slot_idx then return false end
		local prefix = `planters_manual_planter{slot_idx}_`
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
		if not cycle_matches(planter, active_cycle_idx) then return false end
		local prefix = `planters_cycles_cycle{active_cycle_idx}_`
		ignore_smoking = StateConfig[prefix .. "ignore_smoking"] == true
		use_pct = StateConfig[prefix .. "harvest_at_percentage"] == true
		target_pct = if type(StateConfig[prefix .. "harvest_at"]) == "number" then StateConfig[prefix .. "harvest_at"] else 100
		use_time = StateConfig[prefix .. "harvest_after_time"] == true
		target_hours = if type(StateConfig[prefix .. "time_to_harvest"]) == "number" then StateConfig[prefix .. "time_to_harvest"] else 2
	else
		return false
	end

	-- Check growth/time thresholds before scanning PotModel:GetDescendants() for smoke
	local ready = (use_pct and growth >= target_pct) or (use_time and elapsed_hours >= target_hours)
	if not ready then
		return false
	end
	if ignore_smoking and is_smoking(planter) then
		return false
	end
	return true
end

local function harvest_planter(planter)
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
	local ok = pcall(Remotes.Event.PlanterModelCollect, planter.ActorID)
	if ok then
		record_harvest_telemetry(planter)
		planted_seen_at[planter.ActorID] = nil
		task.wait(0.8)
	end
	return ok
end

local function plant_in_field(display_name, field_name)
	local zone = find_field_part(field_name)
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
	local ok = pcall(Remotes.Event.PlayerActivesCommand, { Name = display_name })
	task.wait(0.6)
	return ok
end

local function get_nectar_remaining_hours(key, now)
	local buff_name = NECTAR_BUFF_NAMES[key]
	if not buff_name then
		return 0
	end
	local ok, tile = pcall(Remotes.GetBuffTile, buff_name)
	if not ok or type(tile) ~= "table" then
		return 0
	end
	if type(tile.TimerStart) == "number" and type(tile.TimerDur) == "number" then
		local rem = math.clamp((tile.TimerStart + tile.TimerDur) - now, 0, NECTAR_MAX_DUR)
		return rem / 3600
	end
	return 0
end

local function compare_nectar_candidates(a, b)
	if a.Prio == b.Prio then
		return a.Remaining < b.Remaining
	end
	return a.Prio < b.Prio
end

local function build_occupied(active)
	local deployed_types = {}
	local occupied_fields = {}
	for _, p in active do
		deployed_types[tostring(p.Type)] = true
		if p.Pos then
			local fname = FindField(p.Pos)
			if fname then
				occupied_fields[fname] = true
			end
		end
	end
	return deployed_types, occupied_fields
end

local function pick_manual_plan(cache, deployed, occupied_fields)
	for i = 1, 3 do
		local prefix = `planters_manual_planter{i}_`
		if StateConfig[prefix .. "plant"] ~= true then
			continue
		end
		local disp = StateConfig[prefix .. "planter"]
		if type(disp) ~= "string" then
			continue
		end
		local pkey = PLANTER_DISPLAY_TO_KEY[disp]
		if not pkey or deployed[pkey] or not has_planter_in_inventory(cache, pkey) then
			continue
		end
		for f = 1, 4 do
			local fname = StateConfig[prefix .. "field" .. tostring(f)]
			if type(fname) == "string" and fname ~= "None" and not occupied_fields[fname] then
				return disp, fname
			end
		end
	end
	return nil, nil
end

local function pick_nectar_plan(cache, deployed, occupied_fields)
	local allowed_planters = StateConfig["planters_nectar_allowed_planters"]
	local chosen_disp = nil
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

	local now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()

	local candidates = {}
	for _, key in NECTAR_KEYS do
		if StateConfig[`planters_nectar_{key}`] ~= true then
			continue
		end
		local min_hrs = if type(StateConfig[`planters_nectar_{key}_min`]) == "number" then StateConfig[`planters_nectar_{key}_min`] else 16
		local rem_hrs = get_nectar_remaining_hours(key, now)
		if rem_hrs < min_hrs then
			local prio = if type(StateConfig[`planters_nectar_{key}_p`]) == "number" then StateConfig[`planters_nectar_{key}_p`] else 5
			table.insert(candidates, { Key = key, Prio = prio, Remaining = rem_hrs })
		end
	end
	if #candidates == 0 then
		return nil, nil
	end
	if #candidates > 1 then
		table.sort(candidates, compare_nectar_candidates)
	end

	local fields_bl = StateConfig["planters_nectar_fields_bl"]
	local has_bl = type(fields_bl) == "table"
	for _, c in candidates do
		local field_list = NECTAR_FIELDS[c.Key]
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

local function pick_cycle_plan(cache, deployed, occupied_fields)
	local prefix = `planters_cycles_cycle{active_cycle_idx}_`
	for i = 1, 3 do
		local disp = StateConfig[prefix .. "planter" .. tostring(i)]
		local fname = StateConfig[prefix .. "field" .. tostring(i)]
		if type(disp) == "string" and disp ~= "None" and type(fname) == "string" and fname ~= "None" then
			local pkey = PLANTER_DISPLAY_TO_KEY[disp]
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

	local method = if type(StateConfig["planters_method"]) == "string" then StateConfig["planters_method"] else "Manual"
	local want_farm_field = (method == "Manual" and StateConfig["planters_manual_farm_field"] == true)
		or (method == "Nectar" and StateConfig["planters_nectar_farm_field"] == true)

	local now_clk = os.clock()
	if last_poll_method == method and (now_clk - last_planter_poll) < PLANTER_POLL_INTERVAL then
		if want_farm_field and active_farm_field and not (Context).FarmClaimed then
			if active_farm_field ~= State.FieldName then
				Field.Set(active_farm_field, true, true)
			end
			return "farm"
		end
		return true
	end
	last_planter_poll = now_clk
	last_poll_method = method

	local ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		return true
	end

	local active = get_active_planters()
	if not active then return true end
	if method ~= "Cycles" then
		finishing_cycle = false
	elseif not finishing_cycle and not select_cycle(active_cycle_idx) then
		return true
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
				finishing_cycle = method == "Cycles"
				last_planter_poll = -math.huge
			end
		end
	end

	-- 2. Plant if below 3 active planters
	local refreshed = if harvested_any then get_active_planters() else active
	if not refreshed or Context.Cancelled or not State.Active or StateConfig["planters_enabled"] ~= true
		or StateConfig["planters_method"] ~= method then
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
		local deployed, occupied_fields = build_occupied(refreshed)
		local disp, fname
		disp, fname = pick_quest_planter_plan(cache, deployed, occupied_fields)
		if not disp or not fname then
			disp, fname = pick_monthly_reward_plan(cache, deployed, occupied_fields)
		end
		if not disp or not fname then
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
	if want_farm_field and not (Context).FarmClaimed then
		for _, planter in refreshed do
			if planter.Pos and (type(planter.GrowthPercent) ~= "number" or planter.GrowthPercent < 1) then
				local fname = FindField(planter.Pos)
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

local function GetMonthlyRewardSummary()
	load_reward_timestamps()
	local now = os.time()
	if
		cached_summary_str ~= nil
		and cached_summary_ver == reward_timestamps_version
		and now >= cached_summary_at
		and now < cached_summary_valid_until
	then
		return cached_summary_str
	end

	local ready_swirled, ready_caustic = 0, 0
	local soonest_sec = nil
	for _, spec in MONTHLY_REWARDS do
		local last = reward_timestamps[spec.Id]
		if type(last) ~= "number" or (now - last) >= REWARD_COOLDOWN_SEC then
			if spec.Wax == "Swirled" then
				ready_swirled += 1
			else
				ready_caustic += 1
			end
		else
			local rem = REWARD_COOLDOWN_SEC - (now - last)
			if not soonest_sec or rem < soonest_sec then
				soonest_sec = rem
			end
		end
	end
	local next_txt = if soonest_sec
		then ` | Next cooldown: {math.floor(soonest_sec / 86400)}d {math.floor((soonest_sec % 86400) / 3600)}h`
		else ""
	local summary = `Wax Ready — Swirled: {ready_swirled}/9, Caustic: {ready_caustic}/9{next_txt}`

	cached_summary_str = summary
	cached_summary_ver = reward_timestamps_version
	cached_summary_at = now
	if soonest_sec then
		local ttl = if soonest_sec < 3600 then soonest_sec else (soonest_sec % 3600) + 1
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
end

__ATLAS_MODS["@s/tasks/main/24.star_amulet"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.Values
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer
local Shops = __ATLAS_REQUIRE("@s/movement/shops")
local Move = __ATLAS_REQUIRE("@s/movement").Move
local Amulets = __ATLAS_REQUIRE("@s/features/amulets")

local SINGLE_COST = 10_000_000_000
local DOUBLE_COST = 500_000_000_000
local GENERATOR_TOY_NAME = "Supreme Star Amulet Generator"

local rolling_active = false
local yesno_hooked = false

local function is_double_passive_prompt(prompt)
	if type(prompt) ~= "string" then
		return false
	end
	local low = prompt:lower()
	return low:find("500 billion", 1, true) ~= nil and low:find("2 passive", 1, true) ~= nil
end

local function ensure_yesno_hook()
	if yesno_hooked then
		return
	end
	local events = Remotes.Events
	local rf = if events and type(events.FindFirstChild) == "function"
		then events:FindFirstChild("YesNoPromptPopUp")
		elseif type(events) == "table" then events.YesNoPromptPopUp
		else nil
	if not rf then
		return
	end

	local ok, orig = pcall(function()
		return (rf).OnClientInvoke
	end)
	if not ok then
		return
	end

	local set_ok = pcall(function()
		(rf).OnClientInvoke = function(prompt, ...)
			if rolling_active and StateConfig["star_amulet"] == true and is_double_passive_prompt(prompt) then
				return StateConfig["star_amulet_double"] == true
			end
			if type(orig) == "function" then
				return orig(prompt, ...)
			end
			return false
		end
	end)
	if set_ok then
		yesno_hooked = true
	end
end

Manager.Add("star_amulet", function()
	if StateConfig["star_amulet"] ~= true then
		Manager.EnabledTasks.star_amulet = nil
		return true
	end

	pcall(Amulets.StartListener)
	ensure_yesno_hook()

	local cost = if StateConfig["star_amulet_double"] == true then DOUBLE_COST else SINGLE_COST
	local honey = if Player and Player.CoreStats and Player.CoreStats.Honey then Player.CoreStats.Honey.Value else 0
	if honey < cost then
		Config.Set("star_amulet", false)
		if State.Notify then
			State.Notify("Star Amulet", "Not enough Honey to roll Star Amulet", { Type = "warning" })
		end
		return true
	end

	local toys = if workspace then workspace:FindFirstChild("Toys") else nil
	local generator = if toys then toys:FindFirstChild(GENERATOR_TOY_NAME) else nil
	local platform = if generator then generator:FindFirstChild("Platform") else nil
	local target_pos = if platform and platform:IsA("BasePart")
		then platform.Position + Vector3.new(0, 3, 0)
		else Shops.MasterRoomShop

	if State.Console then
		State.Console.Status(true, "Rolling Supreme Star Amulet")
	end
	if not Move(target_pos, GENERATOR_TOY_NAME) then
		return false
	end
	if Context.Cancelled or not State.Active then
		return false
	end

	-- Verified against Workspace/Toys/Supreme Star Amulet Generator/ServerEffect.luau:
	-- Triggered via ToyEvent / Activatables.Toys.ButtonEffect (ItemPackages.Amulet.CanPurchase is always false)
	rolling_active = true
	if generator then
		pcall(Remotes.Button, "Toys", false, Player, generator)
	else
		pcall(Remotes.Event.ToyEvent, GENERATOR_TOY_NAME)
	end
	task.wait(1.4)
	rolling_active = false
	return true
end)

if StateConfig["star_amulet"] == true then
	Manager.EnabledTasks.star_amulet = true
end

return {
	GeneratorToyName = GENERATOR_TOY_NAME,
	IsDoublePassivePrompt = is_double_passive_prompt,
}
end

__ATLAS_MODS["@s/tasks/main/25.toys"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer
local Lighting = Services.Lighting
local Field = __ATLAS_REQUIRE("@s/movement/field")
local Move = __ATLAS_REQUIRE("@s/movement").Move
local Tween = __ATLAS_REQUIRE("@s/movement/tween")
local GlideTo = Tween.GlideTo
local HoldAt = Tween.HoldAt
local WalkTo = __ATLAS_REQUIRE("@s/movement/walk").WalkTo
local DoMemoryMatch = __ATLAS_REQUIRE("@s/features/memory_match")
local WindShrine = __ATLAS_REQUIRE("@s/features/wind_shrine")
local Stickers = __ATLAS_REQUIRE("@s/features/stickers")
local Beequips = __ATLAS_REQUIRE("@s/features/beequips")
local RBC = __ATLAS_REQUIRE("@s/features/rbc")

local LOOT_DROP_TOYS = {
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

local UP_3 = Vector3.new(0, 3, 0)
local SWEEP_RANGE_SQ = 42 * 42

local EXTRA_BOOST_ITEMS = {
	{ Name = "Loaded Dice", Key = "LoadedDice" },
	{ Name = "Smooth Dice", Key = "SmoothDice" },
	{ Name = "Field Dice", Key = "FieldDice" },
	{ Name = "Glitter", Key = "Glitter" },
}






local FIELD_BOOST_KEYS = {}

local function sweep_nearby_toy_loot(origin, duration_sec)
	local collectibles = if workspace then workspace:FindFirstChild("Collectibles") else nil
	if not collectibles then
		return
	end
	local ox, oy, oz = origin.X, origin.Y, origin.Z
	local deadline = os.clock() + duration_sec
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		local best_tok = nil
		local best_pos = nil
		local best_dist_sq = SWEEP_RANGE_SQ
		for _, tok in collectibles:GetChildren() do
			if tok:IsA("BasePart") and tok.Transparency < 0.9 then
				local pos = tok.Position
				local dy = pos.Y - oy
				if dy >= -10 and dy <= 10 then
					local dx = pos.X - ox
					local dz = pos.Z - oz
					local d_sq = dx * dx + dy * dy + dz * dz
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
				local target_tok = best_tok
				local tok_done = function()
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










local TOY_LIST = {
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
local function is_night_active()
	local platforms = if workspace then workspace:FindFirstChild("Platforms") else nil
	local night_platforms = if platforms then platforms:FindFirstChild("NightPlatforms") else nil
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

	local ok, clock_time = pcall(function()
		return Lighting.ClockTime
	end)
	if ok and type(clock_time) == "number" then
		return clock_time >= 18.5 or clock_time <= 5.5
	end
	return false
end

local function is_booster_allowed(toy_name)
	local allowed = StateConfig["boosters_allowed"]
	if type(allowed) ~= "table" or not next(allowed) then
		return true
	end
	return allowed[toy_name] == true
end

local function is_gather_interrupt_allowed(category)
	if StateConfig["toys_interrupt"] ~= true then
		return false
	end
	local wl = StateConfig["toys_int_wl"]
	if type(wl) ~= "table" or not next(wl) then
		return true
	end
	return wl[category] == true
end

local function get_field_boost_info(field_name, now_override)
	local now = if now_override
		then now_override
		elseif workspace and type(workspace.GetServerTimeNow) == "function" then workspace:GetServerTimeNow()
		else os.time()
	local keys = FIELD_BOOST_KEYS[field_name]
	if not keys then
		local short = field_name:gsub(" Field$", ""):gsub(" Patch$", ""):gsub(" Forest$", "")
		keys = {
			Full = `{field_name} Boost`,
			Short = `{short} Boost`,
		}
		FIELD_BOOST_KEYS[field_name] = keys
	end
	local tile = Remotes.GetBuffTile(keys.Full) or Remotes.GetBuffTile(keys.Short)
	if type(tile) ~= "table" then
		return 0, 0
	end
	local combo = if type(tile.Combo) == "number" then tile.Combo else 0
	local rem = if type(tile.TimerStart) == "number" and type(tile.TimerDur) == "number"
		then math.max(0, (tile.TimerStart + tile.TimerDur) - now)
		else 0
	return combo, rem
end

local function try_field_boosters(cache)
	if StateConfig["boosters_enabled"] ~= true then
		return nil
	end
	local in_rbc = RBC.GetActiveChallenge(cache) ~= nil
	if RBC.ShouldSuppressOutsideRBC("boosters", in_rbc) then
		return nil
	end
	local bl = StateConfig["boosters_fields_bl"]
	local min_boost = if type(StateConfig["boosters_min"]) == "number" then StateConfig["boosters_min"] else 1
	local wanted_boost = if type(StateConfig["boosters_wanted"]) == "number" then StateConfig["boosters_wanted"] else 1
	local min_dice_time = if type(StateConfig["boosters_dice_time"]) == "number" then StateConfig["boosters_dice_time"] else 90
	local require_fb = StateConfig["boosters_required"] == true
	local now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()

	local best_field = nil
	local best_stack = 0
	local best_rem = 0
	for _, fname in Field.AllFields do
		if not Field.FieldNames[fname] or (type(bl) == "table" and bl[fname] == true) then
			continue
		end
		local stack, rem = get_field_boost_info(fname, now)
		if stack > best_stack then
			best_stack = stack
			best_rem = rem
			best_field = fname
		end
	end

	-- Use Dice / Glitter boosters when allowed and below wanted boost
	local allowed = StateConfig["boosters_allowed"]
	local can_use_extra = not require_fb or best_stack > 0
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

local function try_gummy_beacon()
	if StateConfig["gummy_beacon"] ~= true then
		return nil
	end
	local toys_folder = if workspace then workspace:FindFirstChild("Toys") else nil
	local beacon = if toys_folder then toys_folder:FindFirstChild("Gummy Beacon") else nil
	if beacon and StateConfig["gummy_beacon_activate"] == true then
		local platform = beacon:FindFirstChild("Platform")
		if platform and platform:IsA("BasePart") then
			local ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, beacon)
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

	local bl = StateConfig["gummy_beacon_fields_bl"]
	for _, fname in Field.AllFields do
		if Field.FieldNames[fname] and not (type(bl) == "table" and bl[fname] == true) then
			return fname
		end
	end
	return nil
end

local function is_toy_ready(
	toy,
	toy_times,
	now,
	toys_folder_override,
	in_rbc_override
)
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
				local ok_c, cache = pcall(Remotes.Cache)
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

	local last = toy_times[toy.ToyName]
	if type(last) == "number" and (now - last) < toy.Cooldown then
		return false
	end

	local toys_folder = toys_folder_override or workspace:FindFirstChild("Toys")
	local obj = if toys_folder then toys_folder:FindFirstChild(toy.ToyName) else nil
	if not obj then
		return false
	end

	local ok, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, obj)
	if not ok then
		return false
	end
	if color == "Red" or disabled == true then
		return false
	end
	if type(text) == "string" then
		local lower = text:lower()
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

	local ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" or type(cache.ToyTimes) ~= "table" then
		return true
	end

	local now = workspace:GetServerTimeNow()
	local toy_times = cache.ToyTimes
	local toys_folder = workspace:FindFirstChild("Toys")
	if not toys_folder then
		return true
	end
	local in_rbc = RBC.GetActiveChallenge(cache) ~= nil

	for _, toy in TOY_LIST do
		if Context.Cancelled or not State.Active or StateConfig["toys_enabled"] ~= true then
			return false
		end

		if not is_toy_ready(toy, toy_times, now, toys_folder, in_rbc) then
			continue
		end

		local obj = toys_folder:FindFirstChild(toy.ToyName)
		local platform = if obj then obj:FindFirstChild("Platform") else nil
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
	if Stickers.TryNectarCondenser() then
		return true
	end
	if Beequips.TryBuyDapperBeequips() then
		return true
	end
	if Beequips.TryDeleteBeequips(cache) > 0 then
		return true
	end

	-- Optional boosted / Winds / Gummy Beacon field focus
	if not (Context).FarmClaimed then
		local boost_field = try_field_boosters(cache) or WindShrine.FindBestWindsField() or try_gummy_beacon()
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
end

__ATLAS_MODS["@s/tasks/main/26.hive"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Hive = __ATLAS_REQUIRE("@s/features/hive")

local function any_hive_enabled()
	return StateConfig["hive_gifted_basic"] == true
		or StateConfig["hive_rj"] == true
		or StateConfig["hive_mutations"] == true
		or StateConfig["hive_lvl_up"] == true
end

local IDLE_RETRY_INTERVAL = 2
local idle_until = 0

Manager.Add("hive", function()
	if not any_hive_enabled() then
		Manager.EnabledTasks.hive = nil
		idle_until = 0
		return true
	end

	local now = os.clock()
	if now < idle_until then
		return true
	end

	local ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		idle_until = now + IDLE_RETRY_INTERVAL
		return true
	end

	if State.Console then
		State.Console.Status(true, "Running Hive Automation")
	end

	if Hive.StepGiftedBasic(cache) or Hive.StepAutoRJ(cache) or Hive.StepMutations(cache) or Hive.StepLevelUpHive(cache) then
		idle_until = 0
		return true
	end
	idle_until = now + IDLE_RETRY_INTERVAL
	return true
end)

if any_hive_enabled() then
	Manager.EnabledTasks.hive = true
end

return {
	AnyHiveEnabled = any_hive_enabled,
}
end

__ATLAS_MODS["@s/tasks/main/27.badges"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Services = __ATLAS_REQUIRE("@s/services")
local Field = __ATLAS_REQUIRE("@s/movement/field")

-- Canonical BSS field-to-badge names verified against ReplicatedStorage/Badges/init.luau
local FIELD_TO_BADGE = {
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
local DEFAULT_TIER_GOALS = {
	[0] = 10_000,
	[1] = 100_000,
	[2] = 1_000_000,
	[3] = 25_000_000,
	[4] = 250_000_000,
}

local GLOBAL_BADGES = {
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

local ALL_BADGE_NAMES = {}
for _, bname in FIELD_TO_BADGE do
	table.insert(ALL_BADGE_NAMES, bname)
end
for _, bname in GLOBAL_BADGES do
	table.insert(ALL_BADGE_NAMES, bname)
end

local EMPTY_TABLE = {}
local BADGE_PICK_INTERVAL = 5

local last_claim_check = 0
local last_badge_pick = 0
local last_badge_field = nil
local last_badge_prio = nil
local last_badge_bl = nil
local badge_pick_valid = false

local function get_badges_module()
	local rs = Services.ReplicatedStorage
	local mod = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("Badges") else nil
	if mod then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			return res
		end
	end
	return nil
end

local function claim_collectible_badges(cache)
	if StateConfig["badges_claim"] ~= true then
		return 0
	end
	local now = os.clock()
	if now - last_claim_check < 15 then
		return 0
	end
	last_claim_check = now

	local badges_mod = get_badges_module()
	if not badges_mod or type(badges_mod.GetSetData) ~= "function" then
		return 0
	end

	local claimed = 0
	for _, bname in ALL_BADGE_NAMES do
		local ok, set_data = pcall(badges_mod.GetSetData, bname, cache)
		if ok and type(set_data) == "table" and set_data.Collectible == true then
			local cok = pcall(Remotes.Event.BadgeEvent, "Collect", bname)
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

local function pick_badge_field(cache)
	local bl = StateConfig["badges_bl"]
	local has_bl = type(bl) == "table"
	local prio = if type(StateConfig["badges_prio"]) == "string"
		then StateConfig["badges_prio"]
		else "Lowest Pollen Needed"

	local badges_tbl = if type(cache) == "table" and type(cache.Badges) == "table" then cache.Badges else EMPTY_TABLE
	local totals = if type(cache) == "table" and type(cache.Totals) == "table" then cache.Totals else EMPTY_TABLE
	local zone_pollen = if type(totals.ZonePollen) == "table" then totals.ZonePollen else EMPTY_TABLE
	local badges_mod = get_badges_module()

	local best_field = nil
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
			local ok, set_data = pcall(badges_mod.GetSetData, badge_key, cache)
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
	local farm_on = StateConfig["badges"] == true
	local claim_on = StateConfig["badges_claim"] == true
	if not farm_on and not claim_on then
		Manager.EnabledTasks.badges = nil
		badge_pick_valid = false
		last_badge_field = nil
		return true
	end

	local now = os.clock()
	local need_claim = claim_on and (now - last_claim_check) >= 15
	local cur_prio = StateConfig["badges_prio"]
	local cur_bl = StateConfig["badges_bl"]
	local need_pick = farm_on
		and (
			not badge_pick_valid
			or (now - last_badge_pick) >= BADGE_PICK_INTERVAL
			or cur_prio ~= last_badge_prio
			or cur_bl ~= last_badge_bl
			or (last_badge_field ~= nil and type(cur_bl) == "table" and cur_bl[last_badge_field] == true)
		)

	if not need_claim and not need_pick then
		if farm_on and last_badge_field and not (State.Context).FarmClaimed then
			if last_badge_field ~= State.FieldName then
				Field.Set(last_badge_field, true, true)
			end
			return "farm"
		end
		return true
	end

	local ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		return true
	end

	local claimed = 0
	if need_claim then
		claimed = claim_collectible_badges(cache)
	end

	if not farm_on or (State.Context).FarmClaimed then
		return true
	end

	if need_pick or claimed > 0 then
		last_badge_field = pick_badge_field(cache)
		last_badge_pick = now
		last_badge_prio = cur_prio
		last_badge_bl = cur_bl
		badge_pick_valid = true
	end

	local target_field = last_badge_field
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
end

__ATLAS_MODS["@s/tasks/main/28.progression"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").Values
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Progression = __ATLAS_REQUIRE("@s/features/progression")

local CHECK_INTERVAL = 5
local last_check = -math.huge

Manager.Add("progression", function()
	if StateConfig["prog"] ~= true then
		Manager.EnabledTasks.progression = nil
		last_check = -math.huge
		return true
	end
	local now = os.clock()
	if (now - last_check) < CHECK_INTERVAL then
		return true
	end
	last_check = now
	local ok, cache = pcall(Remotes.Cache)
	if ok and type(cache) == "table" then
		if Progression.TryStepProgression(cache) then
			last_check = -math.huge
		end
	end
	return true
end)

if StateConfig["prog"] == true then
	Manager.EnabledTasks.progression = true
end

return true
end

__ATLAS_MODS["@s/tasks/main/30.follow"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Field = __ATLAS_REQUIRE("@s/movement/field")
local Services = __ATLAS_REQUIRE("@s/services")

local StateFollow



 = {}

local last_target = nil

local function is_valid_target(target)
	return type(target) == "string" and target ~= "" and target ~= "None"
end

local function find_target_root(target_name)
	local players = Services.Players
	if players and type(players.FindFirstChild) == "function" then
		local player = players:FindFirstChild(target_name)
		if not player and type(players.GetPlayers) == "function" then
			local lower = string.lower(target_name)
			for _, p in players:GetPlayers() do
				if
					(type(p.Name) == "string" and string.lower(p.Name) == lower)
					or (type(p.DisplayName) == "string" and string.lower(p.DisplayName) == lower)
				then
					player = p
					break
				end
			end
		end
		if player then
			local char = player.Character or (if workspace then workspace:FindFirstChild(player.Name) else nil)
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			return true, (if root and root:IsA("BasePart") then root else nil)
		end
	end

	local ws_model = if workspace then workspace:FindFirstChild(target_name) else nil
	if ws_model then
		local root = ws_model:FindFirstChild("HumanoidRootPart")
		return true, (if root and root:IsA("BasePart") then root else nil)
	end

	return false, nil
end

Manager.Add("follow", function(context)
	local target = StateConfig.follow
	if not is_valid_target(target) then
		StateFollow.Field = nil
		StateFollow.Following = nil
		StateFollow.Followed = nil
		last_target = nil
		Manager.EnabledTasks.follow = nil
		return true
	end

	if target ~= last_target then
		last_target = target
		StateFollow.Field = nil
		StateFollow.Following = nil
		StateFollow.Followed = nil
	end

	if (context).FarmClaimed then
		return true
	end

	if not StateFollow.Following then
		local found, root = find_target_root(target)
		if not found then
			StateFollow.Field = nil
		elseif root then
			local field = Field.Find(root.Position)
			local bl = StateConfig.follow_fields_bl
			if field and field ~= StateFollow.Field and not (type(bl) == "table" and bl[field]) then
				StateFollow.Field = field
			end
		end
	end

	local field = StateFollow.Field
	if field then
		if not StateConfig.follow_sprinkler_only or State.SprinklersField ~= field then
			if field ~= State.FieldName then
				Field.Set(field, true, true)
			end

			if State.Console then
				State.Console.Status(true, "Following player in", field)
			end

			return "farm"
		elseif StateConfig.follow_sprinkler_only then
			context.IgnoreSprinklers = true
		end
	end

	return true
end)

if is_valid_target(StateConfig.follow) then
	Manager.EnabledTasks.follow = true
end

return StateFollow
end

__ATLAS_MODS["@s/tasks/main/39.setfield"] = function()
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local StateConfig = __ATLAS_REQUIRE("@s/core/config").State
local Field = __ATLAS_REQUIRE("@s/movement/field")
local State = __ATLAS_REQUIRE("@s/state")

Manager.Add("setfield", function(context)
	if (context).FarmClaimed then
		return true
	end
	local field = StateConfig.field

	if field ~= State.FieldName then
		Field.Set(field, true, true)
	end

	local console = assert(State.Console)
	console.Status(true, `Farming {field}`)
	return "farm"
end)

Manager.EnabledTasks.setfield = true
return true
end

__ATLAS_MODS["@s/tasks/setup"] = function()
-- Auto-generated by .vscode/gen_task_requires.luau; do not edit manually.

-- tabs
__ATLAS_REQUIRE("@s/tasks/tabs/1.home")
__ATLAS_REQUIRE("@s/tasks/tabs/2.farming")
__ATLAS_REQUIRE("@s/tasks/tabs/3.combat")
__ATLAS_REQUIRE("@s/tasks/tabs/5.planters")
__ATLAS_REQUIRE("@s/tasks/tabs/10.config")

-- main
__ATLAS_REQUIRE("@s/tasks/main/2.menus")
__ATLAS_REQUIRE("@s/tasks/main/12.rbc")
__ATLAS_REQUIRE("@s/tasks/main/13.sprouts")
__ATLAS_REQUIRE("@s/tasks/main/14.puffshrooms")
__ATLAS_REQUIRE("@s/tasks/main/15.passives")
__ATLAS_REQUIRE("@s/tasks/main/16.guiding")
__ATLAS_REQUIRE("@s/tasks/main/17.vicious")
__ATLAS_REQUIRE("@s/tasks/main/18.combat")
__ATLAS_REQUIRE("@s/tasks/main/19.windy")
__ATLAS_REQUIRE("@s/tasks/main/20.quests")
__ATLAS_REQUIRE("@s/tasks/main/21.ant")
__ATLAS_REQUIRE("@s/tasks/main/22.planters")
__ATLAS_REQUIRE("@s/tasks/main/24.star_amulet")
__ATLAS_REQUIRE("@s/tasks/main/25.toys")
__ATLAS_REQUIRE("@s/tasks/main/26.hive")
__ATLAS_REQUIRE("@s/tasks/main/27.badges")
__ATLAS_REQUIRE("@s/tasks/main/28.progression")
__ATLAS_REQUIRE("@s/tasks/main/30.follow")
__ATLAS_REQUIRE("@s/tasks/main/39.setfield")

-- farm
__ATLAS_REQUIRE("@s/tasks/farm/1.convert")
__ATLAS_REQUIRE("@s/tasks/farm/2.mask")
__ATLAS_REQUIRE("@s/tasks/farm/3.movetofield")
__ATLAS_REQUIRE("@s/tasks/farm/avoid/4.mondo")
__ATLAS_REQUIRE("@s/tasks/farm/avoid/5.snail")
__ATLAS_REQUIRE("@s/tasks/farm/avoid/6.vicious")
__ATLAS_REQUIRE("@s/tasks/farm/avoid/7.aphid")
__ATLAS_REQUIRE("@s/tasks/farm/avoid/8.mobs")
__ATLAS_REQUIRE("@s/tasks/farm/falling/9.combo")
__ATLAS_REQUIRE("@s/tasks/farm/11.sprinklers")
__ATLAS_REQUIRE("@s/tasks/farm/12.materials")
__ATLAS_REQUIRE("@s/tasks/farm/red/13.xflame")
__ATLAS_REQUIRE("@s/tasks/farm/red/14.xflamelineup")
__ATLAS_REQUIRE("@s/tasks/farm/red/15.preciseavoid")
__ATLAS_REQUIRE("@s/tasks/farm/red/16.precisemaintain")
__ATLAS_REQUIRE("@s/tasks/farm/falling/17.showers")
__ATLAS_REQUIRE("@s/tasks/farm/red/18.precise")
__ATLAS_REQUIRE("@s/tasks/farm/duped/19.dupedsmiley")
__ATLAS_REQUIRE("@s/tasks/farm/duped/20.dupedbear")
__ATLAS_REQUIRE("@s/tasks/farm/particles/21.petals")
__ATLAS_REQUIRE("@s/tasks/farm/duped/22.dupedtokens")
__ATLAS_REQUIRE("@s/tasks/farm/falling/23.coconuts")
__ATLAS_REQUIRE("@s/tasks/farm/tokens/24.tokenlink")
__ATLAS_REQUIRE("@s/tasks/farm/tokens/25.prioritytoken")
__ATLAS_REQUIRE("@s/tasks/farm/plane/26.clouds")
__ATLAS_REQUIRE("@s/tasks/farm/particles/27.blooms")
__ATLAS_REQUIRE("@s/tasks/farm/plane/28.fuzzbombs")
__ATLAS_REQUIRE("@s/tasks/farm/particles/29.bubbles")
__ATLAS_REQUIRE("@s/tasks/farm/red/30.flames")
__ATLAS_REQUIRE("@s/tasks/farm/avoid/31.overlap")
__ATLAS_REQUIRE("@s/tasks/farm/tokens/32.token")
__ATLAS_REQUIRE("@s/tasks/farm/particles/33.leaves")
__ATLAS_REQUIRE("@s/tasks/farm/avoid/34.flower")

return true
end

__ATLAS_MODS["@s/tasks/tabs/1.home"] = function()
local Player = __ATLAS_REQUIRE("@s/services").LocalPlayer
local Tasks = __ATLAS_REQUIRE("@s/core/tasks")

local Config = __ATLAS_REQUIRE("@s/core/config")
local GetUpdateEvent = Config.GetUpdateEvent
local OnChange = Config.OnChange

local format = __ATLAS_REQUIRE("@s/utils/format")
local FormatNum = format.FormatNum
local FormatTime = format.FormatTime

local uptime = GetUpdateEvent("uptime")
local server_uptime = GetUpdateEvent("server_uptime")
local session_honey = GetUpdateEvent("session_honey")
local honey_per_hour = GetUpdateEvent("honey_per_hour")

if not uptime or not server_uptime or not session_honey or not honey_per_hour then
	return false
end

local honey = Player.CoreStats.Honey
local server_time = workspace.ServerTime

local honey_start = honey.Value
local start = os.clock()

Tasks.Add("home", function()
	while true do
		local elapsed = os.clock() - start
		local gained = honey.Value - honey_start

		uptime(`Uptime: {FormatTime(elapsed)}`)
		server_uptime(`Server Uptime: {FormatTime(server_time.Value)}`)
		session_honey(`Session Honey: {FormatNum(gained)}`)
		honey_per_hour(`Honey Per Hour: {FormatNum(gained / math.max(elapsed, 1) * 3600)}`)
		task.wait(1)
	end
end)

OnChange("reset_stats", function()
	start = os.clock()
	honey_start = honey.Value
end)

return true
end

__ATLAS_MODS["@s/tasks/tabs/10.config"] = function()
local UpdateConfigLabels = __ATLAS_REQUIRE("@s/ui_config_actions/10.config")
UpdateConfigLabels()
return true
end

__ATLAS_MODS["@s/tasks/tabs/2.farming"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Tasks = __ATLAS_REQUIRE("@s/core/tasks")
local Manager = __ATLAS_REQUIRE("@s/core/manager")

local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.State

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local SecureCall = Remotes.SecureCall

local LocalCollect = Remotes.LocalCollect
local ClickManager = Remotes.ClickManager

local function autofarm(value)
	Context.Cancelled = true

	if type(value) == "boolean" then
		Manager.Cancel("sprinklers", value, State.Task2, "Cancelled2", true)
	end

	if value and not Tasks.Get("autodig") then
		Tasks.Add("autodig", function()
			while true do
				if State.StopDig then
					task.wait(0.1)
					continue
				end

				SecureCall(LocalCollect.Run, ClickManager)
				local t = SecureCall(LocalCollect.GetCollectorCooldown, ClickManager)
				task.wait(t)
			end
		end)
	elseif not value then
		Tasks.Cancel("autodig")
	end
end

Config.OnChange("autofarm", autofarm)
autofarm(StateConfig.autofarm)

-- These listeners have to start even when the saved value equals the schema default.
local Clouds = __ATLAS_REQUIRE("@s/listeners/events/clouds")
local Flowers = __ATLAS_REQUIRE("@s/listeners/events/flowers")
local Sprouts = __ATLAS_REQUIRE("@s/listeners/events/sprouts")
local function sync_clouds()
	Clouds(StateConfig.clouds == true)
end
local function sync_leaves()
	Flowers(StateConfig.leaves == true)
end
Config.OnChange("clouds", sync_clouds)
Config.OnChange("leaves", sync_leaves)
Config.OnChange("sprouts_enabled", Sprouts)
Config.OnChange("sprouts_plant", Sprouts)
sync_clouds()
sync_leaves()
Sprouts()

if type(StateConfig.follow) == "string" and StateConfig.follow ~= "" and StateConfig.follow ~= "None" then
	Manager.EnabledTasks.follow = true
end

return true
end

__ATLAS_MODS["@s/tasks/tabs/3.combat"] = function()
local Tasks = __ATLAS_REQUIRE("@s/core/tasks")
local Config = __ATLAS_REQUIRE("@s/core/config")
local GetUpdateEvent = Config.GetUpdateEvent
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local FormatTime = __ATLAS_REQUIRE("@s/utils/format").FormatTime

local BOSSES = {
	{ Id = "boss_commando", Label = "Commando Chick", Spawner = "Commando Chick" },
	{ Id = "boss_crab", Label = "Coconut Crab", Spawner = "CoconutCrab" },
	{ Id = "boss_tunnel", Label = "Tunnel Bear", Spawner = "TunnelBear" },
	{ Id = "boss_kingbeetle", Label = "King Beetle", Spawner = "King Beetle Cave" },
	{ Id = "boss_snail", Label = "Stump Snail", Spawner = "StumpSnail" },
}

local updaters = {}
for _, boss in BOSSES do
	local fn = GetUpdateEvent(boss.Id)
	if fn then
		table.insert(updaters, {
			Label = boss.Label,
			Spawner = boss.Spawner,
			Update = fn,
		})
	end
end

if #updaters == 0 then
	return false
end

Tasks.Add("combat_timers", function()
	while true do
		for _, entry in updaters do
			local remaining = Remotes.GetMobCooldown(entry.Spawner)
			if remaining == nil then
				entry.Update(`{entry.Label}: ?`)
			elseif remaining <= 0 then
				entry.Update(`{entry.Label}: Ready`)
			else
				entry.Update(`{entry.Label}: {FormatTime(remaining)}`)
			end
		end
		task.wait(1)
	end
end)

return true
end

__ATLAS_MODS["@s/tasks/tabs/5.planters"] = function()
local Tasks = __ATLAS_REQUIRE("@s/core/tasks")
local Config = __ATLAS_REQUIRE("@s/core/config")
local GetUpdateEvent = Config.GetUpdateEvent
local Remotes = __ATLAS_REQUIRE("@s/remotes")

local updaters = {
	GetUpdateEvent("planter_timer_1"),
	GetUpdateEvent("planter_timer_2"),
	GetUpdateEvent("planter_timer_3"),
}

if not updaters[1] and not updaters[2] and not updaters[3] then
	return false
end

Tasks.Add("planter_timers", function()
	while true do
		local active = {}
		if type(debug) == "table" and type(debug.getupvalue) == "function" then
			local ok, list = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
			if ok and type(list) == "table" then
				for _, p in list do
					if type(p) == "table" and p.Type and p.Active ~= false and not p.Collected then
						table.insert(active, p)
					end
				end
			end
		end

		for i = 1, 3 do
			local update = updaters[i]
			if update then
				local p = active[i]
				if p then
					local pct = if type(p.GrowthPercent) == "number"
						then `{math.clamp(math.floor(p.GrowthPercent * 100), 0, 100)}%`
						else "?"
					update(`Planter {i}: {tostring(p.Type)} ({pct})`)
				else
					update(`Planter {i}: Empty`)
				end
			end
		end

		task.wait(1)
	end
end)

return true
end

__ATLAS_MODS["@s/ui_config_actions"] = function()
__ATLAS_REQUIRE("@s/ui_config_actions/1.home")
__ATLAS_REQUIRE("@s/ui_config_actions/2.farming")
__ATLAS_REQUIRE("@s/ui_config_actions/3.combat")
__ATLAS_REQUIRE("@s/ui_config_actions/4.quests")
__ATLAS_REQUIRE("@s/ui_config_actions/5.planters")
__ATLAS_REQUIRE("@s/ui_config_actions/6.toys")
__ATLAS_REQUIRE("@s/ui_config_actions/7.rbc")
__ATLAS_REQUIRE("@s/ui_config_actions/8.webhook")
__ATLAS_REQUIRE("@s/ui_config_actions/9.settings")
__ATLAS_REQUIRE("@s/ui_config_actions/10.config")
if _G.dev then
	__ATLAS_REQUIRE("@s/ui_config_actions/11.dev")
end
return __ATLAS_REQUIRE("@s/ui_config_actions/library")
end

__ATLAS_MODS["@s/ui_config_actions/1.home"] = function()
local OnChange = __ATLAS_REQUIRE("@s/core/config").OnChange
local State = __ATLAS_REQUIRE("@s/state")

OnChange("discord_copy", function()
	local notify = assert(State.Notify)
	local ok, err = pcall(setclipboard, "discord.gg/KevBAZ3SE9")
	if ok then
		notify("Discord", "Copied the invite! (discord.gg/KevBAZ3SE9)", { Type = "success" })
	else
		notify("Discord", `Clipboard unavailable: {err}`, { Type = "error" })
	end
end)

return nil
end

__ATLAS_MODS["@s/ui_config_actions/10.config"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Config = __ATLAS_REQUIRE("@s/core/config")
local GetUpdateEvent = Config.GetUpdateEvent
local OnChange = Config.OnChange

local Autoload = __ATLAS_REQUIRE("@s/utils/autoload")
local Utils = __ATLAS_REQUIRE("@s/utils/config")

local function update_config_labels()
	Config.Set("config_select", State.SelectedConfig, true)
	Config.Set("profile_select", State.SelectedProfile.Username, true)

	local loaded = GetUpdateEvent("config_loaded")
	local profile_current = GetUpdateEvent("profile_current")

	if loaded and profile_current then
		loaded(`Loaded config: {State.ActiveConfig}`)
		profile_current(`Autoload profile: {State.SelectedProfile.Autoload}`)
	end
end







local function handle_action_result(title, ok, err, options)
	local notify = assert(State.Notify)
	if not ok then
		notify("Error", err or "Config action failed", { Type = "error" })
		return
	end

	if options then
		local dropdown_id = options.CloseDropdown
		if dropdown_id then
			local event = Config.Events[dropdown_id]
			local close = if event then event.DropdownClose else nil

			if close then
				close()
			end
		end

		local message = options.Message
		if message then
			notify(title, if type(message) == "string" then message else message(), {
				Type = "success",
			})
		end
	end

	if not (options and options.SkipRefresh) then
		update_config_labels()
	end
end

local function register_action(id, title, action, options)
	OnChange(id, function()
		local ok, err = action()
		handle_action_result(title, ok, err, options)
	end)
end

local function register_input_action(
	id,
	title,
	action,
	options
)
	OnChange(id, function(value)
		if type(value) == "string" then
			local ok, err = action(value)
			handle_action_result(title, ok, err, options)
		end
	end)
end

OnChange("config_select", function(value)
	if type(value) == "string" then
		State.SelectedConfig = value
		update_config_labels()
	end
end)

register_action("config_load", "Config Loaded", function()
	return Utils.LoadConfig(State.SelectedConfig)
end, {
	Message = function()
		return `Loaded config: {State.ActiveConfig}`
	end,
})

register_action("config_duplicate", "Config Duplicated", function()
	return Utils.DuplicateConfig(State.SelectedConfig)
end, { CloseDropdown = "config_select" })

register_action("config_save", "Config Saved", function()
	return Utils.SaveToConfig(State.SelectedConfig)
end, {
	Message = function()
		return `Saved to config: {State.SelectedConfig}`
	end,
})

register_action("config_delete", "Config Deleted", function()
	return Utils.DeleteConfig(State.SelectedConfig)
end, { Message = "Deleted config", CloseDropdown = "config_select" })

register_input_action("config_create", "Config Created", Utils.CreateConfig, { CloseDropdown = "config_select" })

register_input_action("config_rename", "Config Renamed", function(value)
	return Utils.RenameConfig(State.SelectedConfig, value)
end, { CloseDropdown = "config_select" })

register_action("config_export", "Config Exported", function()
	local exported = Config.Export(false)
	local ok, err = pcall(setclipboard, exported)
	if not ok then
		return false, `Clipboard unavailable: {err}`
	end
	return true, nil
end, { Message = "Copied config to clipboard (secrets excluded)", SkipRefresh = true })

register_input_action("config_import", "Config Imported", function(value)
	return Utils.ImportJSON(value)
end, {
	Message = "Imported config from JSON",
	SkipRefresh = true,
})

register_input_action("profile_select", "Profile Selected", Autoload.Select)
register_input_action("profile_add", "Profile Added", Autoload.Add, { CloseDropdown = "profile_select" })
register_action("profile_set", "Profile Set", Autoload.Set, { Message = "Set config for profile" })

register_action(
	"profile_delete",
	"Profile Deleted",
	Autoload.Delete,
	{ Message = "Deleted autoload profile", CloseDropdown = "profile_select" }
)

return update_config_labels
end

__ATLAS_MODS["@s/ui_config_actions/11.dev"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local Move = __ATLAS_REQUIRE("@s/movement").Move

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer
local WaitWhile = Services.WaitWhile

local TeleportService = Services.TeleportService
local load = loadstring

Config.OnChange("dev_open_console", function()
	Services.StarterGui:SetCore("DevConsoleVisible", true)
end)

Config.OnChange("dev_rejoin", function()
	TeleportService:TeleportCancel()
	TeleportService:Teleport(game.PlaceId, Player)
end)

local function run_remote_tool(label, url)
	local notify = State.Notify
	local fetch_ok, src = pcall(function()
		return game:HttpGet(url)
	end)
	if not fetch_ok or type(src) ~= "string" or src == "" then
		if notify then
			notify(label, `Download failed: {src}`, { Type = "error" })
		else
			warn(`[{label}] Download failed: {src}`)
		end
		return
	end

	local fn, compile_err = load(src)
	if not fn then
		if notify then
			notify(label, `Compile failed: {compile_err}`, { Type = "error" })
		else
			warn(`[{label}] Compile failed: {compile_err}`)
		end
		return
	end

	local exec_ok, exec_err = pcall(fn)
	if not exec_ok then
		if notify then
			notify(label, `Execution failed: {exec_err}`, { Type = "error" })
		else
			warn(`[{label}] Execution failed: {exec_err}`)
		end
	end
end

Config.OnChange("dev_copy_pos", function()
	local ok, err = pcall(setclipboard, tostring(State.Root.Position))
	if not ok and State.Notify then
		State.Notify("Dev", `Clipboard unavailable: {err}`, { Type = "error" })
	end
end)

Config.OnChange("dev_open_mesh_editor", function()
	run_remote_tool("Mesh Editor", "http://localhost:5501/dist/mesh_editor.luau")
end)

Config.OnChange("dev_open_remote_spy", function()
	run_remote_tool("Remote Spy", "https://gitlab.com/upio/cobalt/-/releases/permalink/latest/downloads/Cobalt.luau")
end)

Config.OnChange("dev_open_dex", function()
	run_remote_tool("Dex", "https://raw.githubusercontent.com/Vezise/2026/main/Vez/VexExplorer/VEXExplorer.lua")
end)

do -- Waypoints
	local function waypoint_position(folder_name, name)
		local folder = workspace:FindFirstChild(folder_name)
		local object = if folder then folder:FindFirstChild(name) else nil

		if not object then
			return nil
		end

		local part
		if folder_name == "FlowerZones" then
			part = object
		elseif folder_name == "Shops" then
			local items = object:FindFirstChild("Items")
			part = if items then items:FindFirstChildWhichIsA("BasePart") else nil
		else
			part = object:FindFirstChild("Platform")
		end

		return if part and part:IsA("BasePart") then part.Position else nil
	end

	local waypoint_folders = {
		waypoint_fields = "FlowerZones",
		waypoint_npcs = "NPCs",
		waypoint_shops = "Shops",
		waypoint_toys = "Toys",
	}

	local action = {
		Text = "Stop",
		Callback = function()
			Context.Cancelled = true
		end,
	}

	for id, folder_name in waypoint_folders do
		Config.OnChange(id, function(value)
			if type(value) ~= "string" then
				return
			end

			local position = waypoint_position(folder_name, value)
			if position then
				--[[ const platforms = workspace:FindFirstChild("Platforms")
				const night_platforms = if platforms then platforms:FindFirstChild("NightPlatforms") else nil

				if night_platforms then
					for _, part in night_platforms:GetChildren() do
						if part:IsA("BasePart") then
							part.Transparency = 0
							part.CanCollide = true
						end
					end
				end ]]

				local notify = assert(State.Notify)
				Config.Set("autofarm", false)

				local dismiss = notify("Waypoint", `Moving to {value}`, {
					Persistent = true,
					Actions = { action },
				})

				WaitWhile(function()
					return State.Task1 ~= nil or State.Task2 ~= nil
				end, 2)

				Context.Cancelled = nil
				Move(position, value)
				dismiss()
			end
		end)
	end
end

return true
end

__ATLAS_MODS["@s/ui_config_actions/2.farming"] = function()
local Types = __ATLAS_REQUIRE("@s/types")

local Config = __ATLAS_REQUIRE("@s/core/config")
local OnChange = Config.OnChange
local StateConfig = Config.State

local State = __ATLAS_REQUIRE("@s/state")
local Context = State.Context

local Manager = __ATLAS_REQUIRE("@s/core/manager")
local EnabledTasks = Manager.EnabledTasks

local FaceToggle = __ATLAS_REQUIRE("@s/features/face")
local BalloonsToggle = __ATLAS_REQUIRE("@s/listeners/events/balloons")
local BloomsToggle = __ATLAS_REQUIRE("@s/listeners/functions/blooms")
local DupedToggle = __ATLAS_REQUIRE("@s/listeners/functions/duped")
local MarksToggle = __ATLAS_REQUIRE("@s/listeners/functions/marks")
local AlertsToggle = __ATLAS_REQUIRE("@s/listeners/events/alerts")
local PassivesToggle = __ATLAS_REQUIRE("@s/listeners/events/passives")
local StateFollow = __ATLAS_REQUIRE("@s/tasks/main/30.follow")

local function sync_follow_task(value)
	local active = type(value) == "string" and value ~= "" and value ~= "None"
	StateFollow.Field = nil
	StateFollow.Following = nil
	StateFollow.Followed = nil
	EnabledTasks.follow = if active then true else nil
	local t1 = State.Task1
	if t1 and (t1.Name == "setfield" or t1.Name == "follow") then
		Context.Cancelled = true
	end
end

local function sync_duped_hooks()
	local active = StateConfig.duped_tokens == true
		or StateConfig.quest_duped_tokens == true
		or StateConfig.hide_duped_tokens == true
	pcall(DupedToggle, active)
	pcall(AlertsToggle, StateConfig.duped_tokens == true or StateConfig.quest_duped_tokens == true)
end

local function sync_marks_hooks()
	local active = StateConfig.marks == true
		or StateConfig.precise_mark == true
		or StateConfig.precise_mark_stand == true
		or StateConfig.hide_marks == true
	pcall(MarksToggle, active)
end

local function sync_passives_hooks()
	local active = StateConfig.xflame == true or StateConfig.scorching == true
	pcall(PassivesToggle, active)
end

local function sync_badges_task()
	local active = StateConfig.badges == true or StateConfig.badges_claim == true
	Manager.Cancel("badges", active, State.Task1, "Cancelled", true)
end

local function sync_puffs_task()
	local active = StateConfig.puffs_enabled == true or (StateConfig.quest_enabled == true and StateConfig.quest_puffs == true)
	Manager.Cancel("puffshrooms", active, State.Task1, "Cancelled", true)
end

local function sync_blooms_hooks()
	local active = StateConfig.blooms == true
		or StateConfig.quest_near_blooms == true
		or StateConfig.face_blooms == true
		or StateConfig.hide_blooms == true
	pcall(BloomsToggle, active)
	if StateConfig.blooms == true or StateConfig.quest_near_blooms == true then
		EnabledTasks.blooms = true
	else
		EnabledTasks.blooms = nil
	end
end

local function sync_petals_task()
	if not (StateConfig.petals or StateConfig.blooms or StateConfig.quest_petals) then
		EnabledTasks.petals = nil
	end
end

do -- Features
	OnChange("field", function(value)
		local t1 = State.Task1

		if value and t1 and t1.Name == "setfield" then
			Context.Cancelled = true
		end
	end)

	OnChange("guiding", function(value)
		if not value then
			EnabledTasks.guiding = nil
		end
	end)

	OnChange("follow", sync_follow_task)

	OnChange("badges", sync_badges_task)
	OnChange("badges_claim", sync_badges_task)
	OnChange("puffs_enabled", sync_puffs_task)
	OnChange("duped_tokens", sync_duped_hooks)
	OnChange("quest_duped_tokens", sync_duped_hooks)
	OnChange("marks", sync_marks_hooks)
	OnChange("precise_mark", sync_marks_hooks)
	OnChange("precise_mark_stand", sync_marks_hooks)
	OnChange("xflame", sync_passives_hooks)
	OnChange("scorching", sync_passives_hooks)
	OnChange("blooms", function()
		sync_blooms_hooks()
		sync_petals_task()
	end)
	OnChange("quest_near_blooms", sync_blooms_hooks)
	OnChange("hide_blooms", sync_blooms_hooks)
	OnChange("petals", sync_petals_task)
	OnChange("quest_petals", sync_petals_task)

	do -- Face
		local balloons = function(value)
			BalloonsToggle(value)
			FaceToggle(value)
		end

		for _, name in { "face_balloons", "face_gballoons" } do
			OnChange(name, balloons)
		end

		for _, name in { "face_bubbles", "face_gbubbles", "face_center", "face_fires" } do
			OnChange(name, FaceToggle)
		end

		OnChange("face_blooms", function(value)
			sync_blooms_hooks()
			FaceToggle(value)
		end)
	end
end

do -- Tokens
	local simple_tasks = {
		"fuzzbombs",
		"combo",
		"coconuts",
		"showers",
	}

	for _, name in simple_tasks do
		OnChange(name, function(value)
			if not value then
				EnabledTasks[name] = nil
			end
		end)
	end

	local bubbles = function(value)
		if not StateConfig.bubbles and not StateConfig.pop_star then
			EnabledTasks.bubbles = nil
		end
	end

	OnChange("bubbles", bubbles)
	OnChange("pop_star", bubbles)
end

return true
end

__ATLAS_MODS["@s/ui_config_actions/3.combat"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local OnChange = Config.OnChange
local StateConfig = Config.Values
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local EnabledTasks = Manager.EnabledTasks
local State = __ATLAS_REQUIRE("@s/state")
local Items = __ATLAS_REQUIRE("@s/listeners/state").Items
local Amulets = __ATLAS_REQUIRE("@s/features/amulets")
local RbcMobsToggle = __ATLAS_REQUIRE("@s/listeners/functions/rbc_mobs")

local COMBAT_KEYS = {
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

local function sync_combat_task()
	local any_on = false
	for _, k in COMBAT_KEYS do
		if StateConfig[k] == true then
			any_on = true
			break
		end
	end
	Manager.Cancel("combat", any_on, State.Task1, "Cancelled", true)
	pcall(RbcMobsToggle, StateConfig["hide_bees"] == true or StateConfig["roboparty"] == true or StateConfig["rbc_enabled"] == true)
end

for _, k in COMBAT_KEYS do
	OnChange(k, sync_combat_task)
end

local function sync_windy_task()
	local active = StateConfig["windy"] == true or StateConfig["vials_donate"] == true
	Manager.Cancel("windy", active, State.Task1, "Cancelled", true)
end

OnChange("windy", sync_windy_task)
OnChange("vials_donate", sync_windy_task)

OnChange("ant", function(value)
	Manager.Cancel("antchallenge", value == true, State.Task1, "Cancelled", true)
end)

for _, ak in { "amulet_kb", "amulet_snail", "amulet_ant" } do
	OnChange(ak, function(value)
		if value == true then
			pcall(Amulets.StartListener)
		end
	end)
end

if StateConfig["amulet_kb"] == true or StateConfig["amulet_snail"] == true or StateConfig["amulet_ant"] == true then
	pcall(Amulets.StartListener)
end

OnChange("avoid_mobs", function(value)
	if not value then
		EnabledTasks.avoidmobs = nil
	end
end)

OnChange("vicious", function(value)
	if not value then
		EnabledTasks.vicious = nil
	elseif Items.Vicious then
		EnabledTasks.vicious = true
	end
end)

OnChange("aphid", function(value)
	if not value then
		EnabledTasks.avoidaphid = nil
	elseif next(Items.Aphid) then
		EnabledTasks.avoidaphid = true
	end
end)

return true
end

__ATLAS_MODS["@s/ui_config_actions/4.quests"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local OnChange = Config.OnChange
local StateConfig = Config.State
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")

local function sync_quests_task()
	local claim = StateConfig.quest_claim
	local active = StateConfig.quest_enabled == true or (type(claim) == "table" and next(claim) ~= nil)
	Manager.Cancel("quests", active, State.Task1, "Cancelled", true)
end

OnChange("quest_enabled", sync_quests_task)
OnChange("quest_claim", sync_quests_task)

return true
end

__ATLAS_MODS["@s/ui_config_actions/5.planters"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local OnChange = Config.OnChange
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local Remotes = __ATLAS_REQUIRE("@s/remotes")

local NECTAR_PRESETS = {
	Blue = {
		comforting = { Enabled = true, Prio = 1, Min = 20 },
		motivating = { Enabled = true, Prio = 2, Min = 18 },
		satisfying = { Enabled = true, Prio = 3, Min = 16 },
		refreshing = { Enabled = true, Prio = 4, Min = 12 },
		invigorating = { Enabled = false, Prio = 5, Min = 8 },
	},
	Red = {
		invigorating = { Enabled = true, Prio = 1, Min = 20 },
		refreshing = { Enabled = true, Prio = 2, Min = 18 },
		motivating = { Enabled = true, Prio = 3, Min = 16 },
		satisfying = { Enabled = true, Prio = 4, Min = 12 },
		comforting = { Enabled = false, Prio = 5, Min = 8 },
	},
	White = {
		satisfying = { Enabled = true, Prio = 1, Min = 20 },
		motivating = { Enabled = true, Prio = 2, Min = 18 },
		comforting = { Enabled = true, Prio = 3, Min = 16 },
		refreshing = { Enabled = true, Prio = 4, Min = 14 },
		invigorating = { Enabled = true, Prio = 5, Min = 10 },
	},
}

OnChange("planters_enabled", function(value)
	if type(value) == "boolean" then
		Manager.Cancel("planters", value, State.Task1, "Cancelled", true)
	end
end)

OnChange("planters_nectar_preset", function(value)
	if type(value) ~= "string" then
		return
	end
	local preset = NECTAR_PRESETS[value]
	if not preset then
		return
	end
	for key, spec in preset do
		Config.Set(`planters_nectar_{key}`, spec.Enabled, true)
		Config.Set(`planters_nectar_{key}_p`, spec.Prio, true)
		Config.Set(`planters_nectar_{key}_min`, spec.Min, true)
	end
end)

OnChange("planters_rewards_enabled", function(value)
	if value == true and Config.Values["planters_enabled"] == true then
		Manager.EnabledTasks.planters = true
	end
end)

OnChange("planters_rewards_print_timers", function()
	local notify = State.Notify
	local lines = {}
	if type(debug) == "table" and type(debug.getupvalue) == "function" then
		local ok, list = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
		if ok and type(list) == "table" then
			for _, p in list do
				if type(p) == "table" and p.Type and p.Active ~= false and not p.Collected then
					local pct = if type(p.GrowthPercent) == "number"
						then `{math.clamp(math.floor(p.GrowthPercent * 100), 0, 100)}%`
						else "?"
					table.insert(lines, `{tostring(p.Type)}: {pct}`)
				end
			end
		end
	end

	local summary = if #lines > 0 then table.concat(lines, " | ") else "No active planters deployed"
	local wax_summary = ""
	local ok_p, planters_mod = pcall(require, "@s/tasks/main/22.planters")
	if ok_p and type(planters_mod) == "table" and type(planters_mod.GetMonthlyRewardSummary) == "function" then
		local ok_w, wtxt = pcall(planters_mod.GetMonthlyRewardSummary)
		if ok_w and type(wtxt) == "string" then
			wax_summary = wtxt
		end
	end
	if State.Console then
		State.Console.Log(`Planters: {summary}`)
		if wax_summary ~= "" then
			State.Console.Log(`Planter Monthly Rewards: {wax_summary}`)
		end
	end
	if notify then
		local body = if wax_summary ~= "" then `{summary}\n{wax_summary}` else summary
		notify("Planter Timers", body, { Type = "info" })
	end
end)

return true
end

__ATLAS_MODS["@s/ui_config_actions/6.toys"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local OnChange = Config.OnChange
local StateConfig = Config.State
local GetUpdateEvent = Config.GetUpdateEvent

local State = __ATLAS_REQUIRE("@s/state")
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Player = __ATLAS_REQUIRE("@s/services").LocalPlayer
local Format = __ATLAS_REQUIRE("@s/utils/format")
local FormatNum = Format.FormatNum
local FormatTime = Format.FormatTime
local Amulets = __ATLAS_REQUIRE("@s/features/amulets")
local Beequips = __ATLAS_REQUIRE("@s/features/beequips")
local Progression = __ATLAS_REQUIRE("@s/features/progression")
local HiveCells = __ATLAS_REQUIRE("@s/utils/hive_cells")

local GINGERBREAD_COOLDOWN = 7200 -- 2 hours per gingerbread bear
local STAR_AMULET_SINGLE_COST = 10_000_000_000
local STAR_AMULET_DOUBLE_COST = 500_000_000_000

OnChange("toys_enabled", function(value)
	if type(value) == "boolean" then
		Manager.Cancel("toys", value, State.Task1, "Cancelled", true)
	end
end)

OnChange("check_gingerbread_house", function()
	local notify = assert(State.Notify)
	local ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" or type(cache.ToyTimes) ~= "table" then
		notify("Gingerbread House", "Unable to read toy cooldown cache", { Type = "error" })
		return
	end

	local last = cache.ToyTimes["Gingerbread House"]
	if type(last) ~= "number" then
		notify("Gingerbread House", "No Gingerbread House timestamp recorded yet", { Type = "info" })
		return
	end

	local elapsed = math.max(0, workspace:GetServerTimeNow() - last)
	local ready_bears = math.floor(elapsed / GINGERBREAD_COOLDOWN)
	local next_in = GINGERBREAD_COOLDOWN - (elapsed % GINGERBREAD_COOLDOWN)
	notify("Gingerbread House", `Ready: {ready_bears} bear(s) | Next in {FormatTime(next_in)}`, { Type = "success" })
end)

OnChange("windshrine_check_favour", function()
	local notify = assert(State.Notify)
	local ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		notify("Wind Shrine", "Unable to read Wind Shrine cache", { Type = "error" })
		return
	end

	local shrine = (cache).WindShrine
	local favor = if type(shrine) == "table" then (shrine.Favor or shrine.Favour) else (cache).WindShrineFavor
	if type(favor) ~= "number" then
		notify("Wind Shrine", "BSS keeps Wind Shrine favor server-side (not exposed in client cache)", { Type = "info" })
		return
	end

	notify("Wind Shrine Favor", `Current Favor: {FormatNum(favor)}`, { Type = "success" })
end)

OnChange("star_amulet_refresh", function()
	local update = GetUpdateEvent("star_amulet_rolls")
	local ok, honey = pcall(function()
		return Player.CoreStats.Honey.Value
	end)
	if not ok or type(honey) ~= "number" then
		return
	end

	local cost = if StateConfig.star_amulet_double then STAR_AMULET_DOUBLE_COST else STAR_AMULET_SINGLE_COST
	local rolls = math.floor(honey / cost)
	if update then
		update(`Available Rolls: {FormatNum(rolls)}`)
	end
end)

OnChange("hive_refresh_honey", function()
	local update = GetUpdateEvent("hive_honey_needed")
	local ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" or type((cache).Honeycomb) ~= "table" then
		return
	end

	local target_lvl = if type(StateConfig.hive_target_lvl) == "number"
		then math.clamp(math.floor(StateConfig.hive_target_lvl), 2, 25)
		else 10

	local total_bond_needed = 0
	HiveCells.ForEachCell(cache, function(_c, _r, cell)
		if HiveCells.GetBeeType(cell) then
			total_bond_needed += HiveCells.BondNeededForLevel(cell, target_lvl)
		end
		return false
	end)

	-- 1 Treat = 10 Bond = 10,000 Honey -> 1,000 Honey per Bond (before Bond From Treats bonus)
	local honey_needed = total_bond_needed * 1000
	if update then
		update(`Honey Needed: {FormatNum(honey_needed)}`)
	end
end)

if StateConfig.toys_enabled == true then
	Manager.EnabledTasks.toys = true
end

-- Star Amulet, Hive, Progression, Beequip overlay bindings
OnChange("star_amulet", function(value)
	if value == true then
		pcall(Amulets.StartListener)
	end
	Manager.Cancel("star_amulet", value == true, State.Task1, "Cancelled", true)
end)

local function sync_hive_task()
	local any_hive = StateConfig.hive_gifted_basic == true
		or StateConfig.hive_rj == true
		or StateConfig.hive_mutations == true
		or StateConfig.hive_lvl_up == true
	Manager.Cancel("hive", any_hive, State.Task1, "Cancelled", true)
end

for _, hk in { "hive_gifted_basic", "hive_rj", "hive_mutations", "hive_lvl_up" } do
	OnChange(hk, sync_hive_task)
end

OnChange("bq_real_pot", function()
	pcall(Beequips.SyncInspectorOverlays)
end)

OnChange("bq_wax_predictor", function()
	pcall(Beequips.SyncInspectorOverlays)
end)

OnChange("prog", function(value)
	Manager.Cancel("progression", value == true, State.Task1, "Cancelled", true)
	if value == true then
		Progression.ClearBackoff()
	end
	local ok, cache = pcall(Remotes.Cache)
	if ok and type(cache) == "table" then
		Progression.RefreshLabels(cache)
	end
end)

OnChange("prog_import", function(value)
	local notify = State.Notify
	if type(value) ~= "string" or value == "" then
		return
	end
	local ok, msg = Progression.ImportRoute(value)
	if notify then
		notify("Auto Progression", msg, { Type = if ok then "success" else "error" })
	end
	local cok, cache = pcall(Remotes.Cache)
	if ok and cok and type(cache) == "table" then
		Progression.RefreshLabels(cache)
	end
end)

OnChange("prog_export", function()
	local notify = State.Notify
	local json = Progression.ExportRoute()
	local ok, err = pcall(setclipboard, json)
	if notify then
		if ok then
			notify("Auto Progression", "Exported route JSON to clipboard", { Type = "success" })
		else
			notify("Auto Progression", `Clipboard unavailable: {tostring(err)}`, { Type = "error" })
		end
	end
end)

OnChange("prog_reset", function()
	Progression.ResetRoute()
	local cok, cache = pcall(Remotes.Cache)
	if cok and type(cache) == "table" then
		Progression.RefreshLabels(cache)
	end
	if State.Notify then
		State.Notify("Auto Progression", "Reset route to default Blue progression", { Type = "info" })
	end
end)

return true
end

__ATLAS_MODS["@s/ui_config_actions/7.rbc"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local OnChange = Config.OnChange
local StateConfig = Config.Values
local Manager = __ATLAS_REQUIRE("@s/core/manager")
local State = __ATLAS_REQUIRE("@s/state")
local RBC = __ATLAS_REQUIRE("@s/features/rbc")
local Amulets = __ATLAS_REQUIRE("@s/features/amulets")
local RbcEventsToggle = __ATLAS_REQUIRE("@s/listeners/events/rbc")
local RbcMobsToggle = __ATLAS_REQUIRE("@s/listeners/functions/rbc_mobs")

local function sync_rbc(enabled)
	pcall(RbcEventsToggle, enabled)
	pcall(RbcMobsToggle, enabled or StateConfig["hide_bees"] == true or StateConfig["roboparty"] == true)
	if enabled then
		pcall(Amulets.StartListener)
	end
	Manager.Cancel("rbc", enabled, State.Task1, "Cancelled", true)
end

OnChange("rbc_enabled", function(value)
	sync_rbc(value == true)
end)

OnChange("rbc_preset", function(value)
	if type(value) == "string" then
		RBC.ApplyPreset(value)
	end
end)

OnChange("amulet_cog", function(value)
	if value == true then
		pcall(Amulets.StartListener)
	end
end)

if StateConfig["rbc_enabled"] == true then
	sync_rbc(true)
elseif StateConfig["amulet_cog"] == true then
	pcall(Amulets.StartListener)
end

return true
end

__ATLAS_MODS["@s/ui_config_actions/8.webhook"] = function()
local Config = __ATLAS_REQUIRE("@s/core/config")
local OnChange = Config.OnChange
local StateConfig = Config.State
local State = __ATLAS_REQUIRE("@s/state")

local Integrations = __ATLAS_REQUIRE("@s/integrations")
local IsValidDiscordWebhook = Integrations.IsValidDiscordWebhook
local Webhook = __ATLAS_REQUIRE("@s/integrations/webhook")
local Dashboard = __ATLAS_REQUIRE("@s/integrations/dashboard")

OnChange("webhook", function(value)
	if State.Console and type(value) == "boolean" then
		Webhook.SetEnabled(value)
	end
end)

OnChange("webhook_interval", function()
	if State.Console and StateConfig.webhook then
		Webhook.SetEnabled(true)
	end
end)

OnChange("webhook_url", function(value)
	if type(value) == "string" and value ~= "" and not IsValidDiscordWebhook(value) then
		local notify = State.Notify
		if notify then
			notify("Webhook", "Invalid Discord webhook URL format", { Type = "error" })
		end
	end
end)

OnChange("webhook_graph_url", function(value)
	if type(value) == "string" and value ~= "" and not IsValidDiscordWebhook(value) then
		local notify = State.Notify
		if notify then
			notify("Graph Webhook", "Invalid Discord webhook URL format", { Type = "error" })
		end
	end
end)

OnChange("webhook_test", function()
	local notify = assert(State.Notify)
	local ok, err = Webhook.SendTest()
	if ok then
		notify("Webhook", "Sent test webhook message", { Type = "success" })
	else
		notify("Webhook", err or "Failed to send test webhook", { Type = "error" })
	end
end)

OnChange("webhook_graph_test", function()
	local notify = assert(State.Notify)
	local ok, err = Webhook.TestGraphDestination()
	if ok then
		notify("Graph Webhook", "Discord accepted the test message. Graph relay untested.", { Type = "success" })
	else
		notify("Graph Webhook", err or "Failed to send test message", { Type = "error" })
	end
end)

OnChange("dashboard", function(value)
	local enabled = value == true
	if enabled then
		local key = StateConfig.dashboard_key
		if type(key) ~= "string" or key == "" then
			if State.Notify then
				State.Notify("Dashboard", "Enter an API Key before enabling Dashboard sync", { Type = "warning" })
			end
		end
	end
	Dashboard.SetEnabled(enabled)
end)

OnChange("dashboard_key", function(value)
	if StateConfig.dashboard == true and type(value) == "string" and value ~= "" then
		Dashboard.SetEnabled(true)
	end
end)

OnChange("dashboard_copy", function()
	local notify = assert(State.Notify)
	local url = Integrations.GetUrl("", "dashboard")
	local ok, err = pcall(setclipboard, url)
	if ok then
		notify("Dashboard", `Copied dashboard link to clipboard ({url})`, { Type = "success" })
	else
		notify("Dashboard", `Clipboard unavailable: {err}`, { Type = "error" })
	end
end)

return true
end

__ATLAS_MODS["@s/ui_config_actions/9.settings"] = function()
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local Config = __ATLAS_REQUIRE("@s/core/config")
local OnChange = Config.OnChange
local Services = __ATLAS_REQUIRE("@s/services")
local RunService = Services.RunService
local Players = Services.Players
local Player = Services.LocalPlayer
local Listeners = __ATLAS_REQUIRE("@s/core/listeners")
local Websocket = __ATLAS_REQUIRE("@s/integrations/websocket")
local Diagnostics = __ATLAS_REQUIRE("@s/remotes/diagnostics")
local State = __ATLAS_REQUIRE("@s/state")
local Tween = __ATLAS_REQUIRE("@s/movement/tween")
local TweenTo = Tween.TweenTo
local ReleaseGlide = Tween.ReleaseGlide
local DupedToggle = __ATLAS_REQUIRE("@s/listeners/functions/duped")
local MarksToggle = __ATLAS_REQUIRE("@s/listeners/functions/marks")
local BloomsToggle = __ATLAS_REQUIRE("@s/listeners/functions/blooms")
local RbcMobsToggle = __ATLAS_REQUIRE("@s/listeners/functions/rbc_mobs")

local function sync_hide_duped()
	local s = Config.Values
	pcall(DupedToggle, s["hide_duped_tokens"] == true or s["duped_tokens"] == true or s["quest_duped_tokens"] == true)
end

local function sync_hide_marks()
	local s = Config.Values
	pcall(MarksToggle, s["hide_marks"] == true or s["marks"] == true or s["precise_mark"] == true or s["precise_mark_stand"] == true)
end

local function sync_hide_blooms()
	local s = Config.Values
	pcall(BloomsToggle, s["hide_blooms"] == true or s["blooms"] == true or s["quest_near_blooms"] == true or s["face_blooms"] == true)
end

local function sync_hide_bees()
	local s = Config.Values
	pcall(RbcMobsToggle, s["hide_bees"] == true or s["roboparty"] == true or s["rbc_enabled"] == true)
end

local function apply_color(value)
	if type(value) ~= "string" then
		return
	end
	local ok, color = pcall(Color3.fromHex, value)
	if ok then
		Utils.SetMainColor(color)
	end
end

local function apply_3d_rendering(value)
	if type(value) == "boolean" then
		pcall(function()
			RunService:Set3dRenderingEnabled(not value)
		end)
	end
end

local hidden_gui = nil
local was_enabled = false
local function apply_bss_ui(value)
	if type(value) ~= "boolean" then
		return
	end
	pcall(function()
		if not value then
			local previous = hidden_gui
			hidden_gui = nil
			if previous then previous.Enabled = was_enabled end
			return
		end
		local gui = Player.PlayerGui:FindFirstChild("ScreenGui")
		if gui and gui:IsA("ScreenGui") and gui ~= hidden_gui then
			hidden_gui = gui
			was_enabled = gui.Enabled
			gui.Enabled = false
		end
	end)
end

local saved_transparencies = setmetatable({}, { __mode = "k" })
local saved_flower_transparencies = setmetatable({}, { __mode = "k" })
local saved_decal_transparencies = setmetatable({}, { __mode = "k" })

local function set_character_hidden(char, hidden)
	if not char then
		return
	end
	for _, desc in char:GetDescendants() do
		if desc:IsA("BasePart") then
			if hidden then
				if saved_transparencies[desc] == nil then
					saved_transparencies[desc] = desc.LocalTransparencyModifier
				end
				desc.LocalTransparencyModifier = 1
			elseif saved_transparencies[desc] ~= nil then
				desc.LocalTransparencyModifier = saved_transparencies[desc]
				saved_transparencies[desc] = nil
			end
		end
	end
end

local function watch_player(p)
	if p == Player then return end
	Listeners.Add(`hide_character_{p.UserId}`, p.CharacterAdded:Connect(function(char)
		if Config.State.hide_other_players then set_character_hidden(char, true) end
	end))
	set_character_hidden(p.Character, true)
end

local function apply_hide_other_players(value)
	if type(value) ~= "boolean" then
		return
	end
	if value then
		Listeners.Add("hide_other_players_added", Players.PlayerAdded:Connect(watch_player))
		Listeners.Add("hide_other_players_removed", Players.PlayerRemoving:Connect(function(p)
			Listeners.Disconnect(`hide_character_{p.UserId}`)
		end))
		for _, p in Players:GetPlayers() do watch_player(p) end
	else
		Listeners.Disconnect("hide_other_players_added")
		Listeners.Disconnect("hide_other_players_removed")
		for _, p in Players:GetPlayers() do
			Listeners.Disconnect(`hide_character_{p.UserId}`)
			if p ~= Player then set_character_hidden(p.Character, false) end
		end
	end
end

local function apply_hide_flowers(value)
	if type(value) ~= "boolean" then
		return
	end
	pcall(function()
		local flowers = workspace:FindFirstChild("Flowers")
		if not flowers then
			return
		end
		for _, child in flowers:GetChildren() do
			if child:IsA("BasePart") then
				if value then
					if saved_flower_transparencies[child] == nil then
						saved_flower_transparencies[child] = child.LocalTransparencyModifier
					end
					child.LocalTransparencyModifier = 1
				elseif saved_flower_transparencies[child] ~= nil then
					child.LocalTransparencyModifier = saved_flower_transparencies[child]
					saved_flower_transparencies[child] = nil
				end
			end
		end
	end)
end

local function apply_hide_textures(value)
	if type(value) ~= "boolean" then
		return
	end
	pcall(function()
		for _, folder_name in { "Map", "FieldDecos" } do
			local folder = workspace:FindFirstChild(folder_name)
			if not folder then
				continue
			end
			for _, desc in folder:GetDescendants() do
				if desc:IsA("Decal") or desc:IsA("Texture") then
					if value then
						if saved_decal_transparencies[desc] == nil then
							saved_decal_transparencies[desc] = desc.Transparency
						end
						desc.Transparency = 1
					elseif saved_decal_transparencies[desc] ~= nil then
						desc.Transparency = saved_decal_transparencies[desc]
						saved_decal_transparencies[desc] = nil
					end
				end
			end
		end
	end)
end

OnChange("enable_websocket", function(value)
	if State.Console and type(value) == "boolean" then
		Websocket(value)
	end
end)

OnChange("run_self_test", function()
	local report = Diagnostics.Run()
	local notify = State.Notify
	if notify then
		local ntype = if report.Failed > 0 then "error" elseif report.Warned > 0 then "warning" else "success"
		notify(
			"BSS Self-Test",
			`{report.Passed}/{report.Total} PASS | {report.Warned} WARN | {report.Failed} FAIL (see Console)`,
			{ Type = ntype }
		)
	end
end)

OnChange("copy_diagnostics", function()
	local report = Diagnostics.GetLastReport() or Diagnostics.Run()
	local notify = State.Notify
	local ok, err = pcall(setclipboard, report.Text)
	if notify then
		if ok then
			notify("Diagnostics", "Copied BSS Self-Test report to clipboard", { Type = "success" })
		else
			notify("Diagnostics", `Clipboard unavailable: {tostring(err)}`, { Type = "error" })
		end
	end
end)

local saved_walkspeed = nil

local function get_target_walkspeed()
	local v = Config.Values["walkspeed_value"]
	return if type(v) == "number" then math.clamp(v, 16, 200) else 60
end

local function apply_walkspeed(enabled)
	if enabled == true then
		local hum = State.Humanoid
		if hum and saved_walkspeed == nil then
			saved_walkspeed = hum.WalkSpeed
		end
		local target = get_target_walkspeed()
		if hum and hum.Health > 0 then
			hum.WalkSpeed = target
		end
		Listeners.Add("walkspeed_loop", RunService.Heartbeat:Connect(function()
			if Config.Values["walkspeed_enabled"] ~= true then
				return
			end
			local h = State.Humanoid
			if h and h.Health > 0 then
				local spd = get_target_walkspeed()
				if math.abs(h.WalkSpeed - spd) > 0.1 then
					h.WalkSpeed = spd
				end
			end
		end))
	else
		Listeners.Disconnect("walkspeed_loop")
		local hum = State.Humanoid
		if hum and saved_walkspeed ~= nil then
			pcall(function()
				hum.WalkSpeed = saved_walkspeed
			end)
		end
		saved_walkspeed = nil
	end
end

OnChange("tween_enabled", function(value)
	State.Context.Cancelled = true
	if value ~= true and ReleaseGlide then
		pcall(ReleaseGlide)
	end
	if State.Notify then
		local spd = if type(Config.Values["tween_speed"]) == "number" then Config.Values["tween_speed"] else 65
		if value == true then
			State.Notify("Tween Movement", `Enabled ({spd} studs/s)`, { Type = "success" })
		elseif value == false then
			State.Notify("Tween Movement", "Disabled (reverted to A* walking)", { Type = "info" })
		end
	end
end)

OnChange("tween_farm", function(value)
	State.Context.Cancelled2 = true
	if value ~= true and ReleaseGlide then
		pcall(ReleaseGlide)
	end
	if value == true and Config.Values["tween_enabled"] ~= true then
		Config.Set("tween_enabled", true)
	end
end)

OnChange("tween_speed", function()
	-- Read dynamically by movement/tween.luau on every TweenTo()
end)

OnChange("tween_to_field", function()
	local notify = State.Notify
	local field_name = Config.Values["field"]
	local zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
	local zone = if zones and type(field_name) == "string" then zones:FindFirstChild(field_name) else nil
	if not zone or not zone:IsA("BasePart") then
		if notify then
			notify("Tween Movement", `Field not found: {tostring(field_name)}`, { Type = "error" })
		end
		return
	end

	local spd = if type(Config.Values["tween_speed"]) == "number" then Config.Values["tween_speed"] else 65
	if notify then
		notify("Tween Movement", `Tweening to {field_name} ({spd} studs/s)`, { Type = "info" })
	end
	State.Context.Cancelled = nil
	task.spawn(function()
		local ok = TweenTo(zone.Position + Vector3.new(0, 3.5, 0), spd, true)
		if notify and not ok then
			notify("Tween Movement", `Tween to {field_name} stopped`, { Type = "warning" })
		end
	end)
end)

OnChange("walkspeed_enabled", apply_walkspeed)

OnChange("walkspeed_value", function()
	if Config.Values["walkspeed_enabled"] == true then
		local hum = State.Humanoid
		if hum and hum.Health > 0 then
			hum.WalkSpeed = get_target_walkspeed()
		end
	end
end)

OnChange("color", apply_color)
OnChange("hide_3d_rendering", apply_3d_rendering)
OnChange("hide_bssui", apply_bss_ui)
OnChange("hide_other_players", apply_hide_other_players)
OnChange("hide_flowers", apply_hide_flowers)
OnChange("hide_textures", apply_hide_textures)
OnChange("hide_duped_tokens", sync_hide_duped)
OnChange("hide_marks", sync_hide_marks)
OnChange("hide_blooms", sync_hide_blooms)
OnChange("hide_bees", sync_hide_bees)

return {
	ApplyInitial = function()
		local s = Config.State
		apply_color(s.color)
		apply_3d_rendering(s.hide_3d_rendering)
		apply_bss_ui(s.hide_bssui)
		apply_hide_other_players(s.hide_other_players)
		apply_hide_flowers(s.hide_flowers)
		apply_hide_textures(s.hide_textures)
		sync_hide_duped()
		sync_hide_marks()
		sync_hide_blooms()
		sync_hide_bees()
		apply_walkspeed(Config.Values["walkspeed_enabled"])
		if s.enable_websocket == true then
			Websocket(true)
		end
	end,
	RestoreVisuals = function()
		if ReleaseGlide then
			pcall(ReleaseGlide)
		end
		apply_walkspeed(false)
		apply_3d_rendering(false)
		apply_bss_ui(false)
		apply_hide_other_players(false)
		apply_hide_flowers(false)
		apply_hide_textures(false)
	end,
}
end

__ATLAS_MODS["@s/ui_config_actions/library"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Modals = __ATLAS_REQUIRE("@s/ui_modals")
local Utils = __ATLAS_REQUIRE("@s/library/utils")

local Config = __ATLAS_REQUIRE("@s/core/config")
local StateConfig = Config.State
local OnChange = Config.OnChange
local SettingsActions = __ATLAS_REQUIRE("@s/ui_config_actions/9.settings")
local Webhook = __ATLAS_REQUIRE("@s/integrations/webhook")

return function(library)
	local function update_title(value)
		library.SetTitle(if type(value) == "string" then value else nil)
	end

	local ui_scale = Instance.new("UIScale")
	ui_scale.Scale = 1
	ui_scale.Parent = library.Main

	local function update_scale(value)
		local n = if type(value) == "number" then value elseif type(value) == "string" then tonumber(value) else nil
		if n and n == n then
			ui_scale.Scale = math.clamp(n, 0.5, 2.0)
		else
			ui_scale.Scale = 1
		end
	end

	local mobile_btn = nil
	local function update_mobile_toggle(value)
		local enabled = value == true
		if enabled and not mobile_btn then
			local btn = Instance.new("TextButton")
			btn.Name = "AtlasMobileToggle"
			btn.Size = UDim2.fromOffset(72, 30)
			btn.Position = UDim2.new(0, 12, 0.5, -15)
			btn.BackgroundColor3 = Utils.BackgroundColor
			btn.BorderSizePixel = 0
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 13
			btn.TextColor3 = Color3.new(1, 1, 1)
			btn.Text = "Atlas"
			btn.Active = true
			Utils.AddCorner(btn, 6)
			Utils.BindMainColor(btn)
			btn.Activated:Connect(function()
				library.Main.Visible = not library.Main.Visible
			end)
			btn.Parent = library.Screen
			mobile_btn = btn
		elseif not enabled and mobile_btn then
			mobile_btn:Destroy()
			mobile_btn = nil
			library.Main.Visible = true
		end
	end

	local bg_img = nil
	local function update_background(value)
		local asset = nil
		if type(value) == "string" and value ~= "" then
			if value:match("^rbxassetid://%d+$") then
				asset = value
			elseif value:match("^%d+$") then
				asset = `rbxassetid://{value}`
			end
		end

		if asset then
			if not bg_img then
				local img = Instance.new("ImageLabel")
				img.Name = "AtlasCustomBackground"
				img.Size = UDim2.fromScale(1, 1)
				img.BackgroundTransparency = 1
				img.ImageTransparency = 0.78
				img.ScaleType = Enum.ScaleType.Crop
				img.ZIndex = 0
				img.Parent = library.Main
				bg_img = img
			end
			(bg_img).Image = asset
		elseif bg_img then
			bg_img:Destroy()
			bg_img = nil
		end
	end

	OnChange("window_title", update_title)
	OnChange("window_scale", update_scale)
	OnChange("window_background", update_background)
	OnChange("mobile_toggle", update_mobile_toggle)

	update_title(StateConfig.window_title)
	update_scale(StateConfig.window_scale)
	update_background(StateConfig.window_background)
	update_mobile_toggle(StateConfig.mobile_toggle)
	if StateConfig.mobile_toggle and StateConfig.start_minimized then
		library.Main.Visible = false
	end

	SettingsActions.ApplyInitial()
	if StateConfig.webhook == true then
		Webhook.SetEnabled(true)
	end

	library.Screen.Destroying:Once(function()
		SettingsActions.RestoreVisuals()
	end)

	OnChange("duped_tokens_open", function()
		Modals.DupedTokens(library)
	end)

	OnChange("smiley_open", function()
		Modals.Smiley(library)
	end)

	OnChange("memorymatch_bl_open", function()
		Modals.MemoryMatch(library)
	end)

	OnChange("materials_open", function()
		Modals.Materials(library)
	end)

	OnChange("sticker_stacker_open", function()
		Modals.Stickers(library, "stacker")
	end)

	OnChange("sticker_discard_open", function()
		Modals.Stickers(library, "discard")
	end)

	OnChange("changelogs_open", function()
		Modals.Changelogs(library)
	end)

	OnChange("priority_tokens_open", function()
		Modals.PriorityTokens(library)
	end)

	OnChange("quest_bear_priority_open", function()
		Modals.BearPriority(library)
	end)

	OnChange("planters_rewards_open", function()
		Modals.PlantersRewards(library)
	end)

	OnChange("amulet_kb_open", function()
		Modals.Amulet(library, "kb")
	end)

	OnChange("amulet_snail_open", function()
		Modals.Amulet(library, "snail")
	end)

	OnChange("amulet_ant_open", function()
		Modals.Amulet(library, "ant")
	end)

	OnChange("star_amulet_open", function()
		Modals.Amulet(library, "star")
	end)

	OnChange("bqs_buy_open", function()
		Modals.Beequips(library, "buy")
	end)

	OnChange("bqs_del_open", function()
		Modals.Beequips(library, "delete")
	end)

	OnChange("hive_bee_open", function()
		Modals.HiveSlot(library)
	end)

	OnChange("hive_mutations_open", function()
		Modals.Mutations(library)
	end)

	OnChange("rbc_beepriority_open", function()
		Modals.RBC(library, "bees")
	end)

	OnChange("rbc_upgrades_open", function()
		Modals.RBC(library, "upgrades")
	end)

	OnChange("rbc_materials_open", function()
		Modals.RBC(library, "materials")
	end)

	OnChange("amulet_cog_open", function()
		Modals.Amulet(library, "cog")
	end)
end
end

__ATLAS_MODS["@s/ui_modals"] = function()
return {
	--no ui schema
	Changelogs = __ATLAS_REQUIRE("@s/ui_modals/changelogs"),

	DupedTokens = __ATLAS_REQUIRE("@s/ui_modals/duped_tokens"),
	MemoryMatch = __ATLAS_REQUIRE("@s/ui_modals/memory_match"),
	Materials = __ATLAS_REQUIRE("@s/ui_modals/materials"),
	Stickers = __ATLAS_REQUIRE("@s/ui_modals/stickers"),
	Smiley = __ATLAS_REQUIRE("@s/ui_modals/smiley"),
	PriorityTokens = __ATLAS_REQUIRE("@s/ui_modals/priority_tokens"),
	BearPriority = __ATLAS_REQUIRE("@s/ui_modals/bear_priority"),
	PlantersRewards = __ATLAS_REQUIRE("@s/ui_modals/planters_rewards"),
	Amulet = __ATLAS_REQUIRE("@s/ui_modals/amulet"),
	Beequips = __ATLAS_REQUIRE("@s/ui_modals/beequips"),
	HiveSlot = __ATLAS_REQUIRE("@s/ui_modals/hive_slot"),
	Mutations = __ATLAS_REQUIRE("@s/ui_modals/mutations"),
	RBC = __ATLAS_REQUIRE("@s/ui_modals/rbc"),

	Schemas = {
		__ATLAS_REQUIRE("@s/ui_modals/schema/duped_tokens"),
		__ATLAS_REQUIRE("@s/ui_modals/schema/memory_match"),
		__ATLAS_REQUIRE("@s/ui_modals/schema/materials"),
		__ATLAS_REQUIRE("@s/ui_modals/schema/stickers"),
		__ATLAS_REQUIRE("@s/ui_modals/schema/smiley"),
		__ATLAS_REQUIRE("@s/ui_modals/schema/priority_tokens"),
		__ATLAS_REQUIRE("@s/ui_modals/schema/bear_priority"),
		__ATLAS_REQUIRE("@s/ui_modals/schema/planters_rewards"),
		__ATLAS_REQUIRE("@s/ui_modals/schema/amulet"),
		__ATLAS_REQUIRE("@s/ui_modals/schema/beequips"),
		__ATLAS_REQUIRE("@s/ui_modals/schema/hive"),
		__ATLAS_REQUIRE("@s/ui_modals/schema/rbc"),
	},
}
end

__ATLAS_MODS["@s/ui_modals/amulet"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateFolder = __ATLAS_REQUIRE("@s/library/elements/folder")
local CreateSlider = __ATLAS_REQUIRE("@s/library/elements/slider")
local CreateSwitch = __ATLAS_REQUIRE("@s/library/elements/switch")
local AmuletSchema = __ATLAS_REQUIRE("@s/ui_modals/schema/amulet")

local TITLE_MAP = {
	kb = "King Beetle Amulet Filter",
	snail = "Shell Amulet Filter",
	ant = "Ant Amulet Filter",
	star = "Star Amulet Filter",
	cog = "Cog Amulet Filter",
}

local modal_instance

return function(library, kind)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local title = TITLE_MAP[kind] or "Amulet Filter"
	local modal = CreateModal(library.Screen, library.Main, title)
	modal_instance = modal.Instance

	local box = modal.Box
	local search = box.TextBox
	local switches = {}
	local unsubscribes = {}

	local min_id = `amulet_cfg_{kind}_min_stats`
	local cur_min = Config.Values[min_id]
	CreateSlider(box, "Minimum Matched Stats", min_id, 0, 5, if type(cur_min) == "number" then cur_min else 2, function(id, val)
		Config.Set(id, val)
	end)

	local target_folder_title = if kind == "kb"
		then "King Beetle Amulet"
		elseif kind == "snail" then "Shell Amulet"
		elseif kind == "ant" then "Ant Amulet"
		elseif kind == "star" then "Star Amulet"
		else "Cog Amulet"

	local folder_def = nil
	for _, f in AmuletSchema.Children do
		if f.Title == target_folder_title then
			folder_def = f
			break
		end
	end

	if folder_def and folder_def.Children then
		local order = 1
		for _, item in folder_def.Children do
			if item.Kind == "dropdown" and item.Values then
				order += 1
				local sub = CreateFolder(nil, item.Title, box, nil, if order == 2 then { Enabled = true } else nil)
				sub.Instance.BackgroundColor3 = Utils.ModalTabsBackColor
				sub.Instance.LayoutOrder = order

				local key = item.ID
				local saved = Config.Values[key]
				local updates = {}

				for _, choice in item.Values do
					local sw_id = `{key}_{choice}`
					local enabled = type(saved) == "table" and saved[choice] == true
					local sw = CreateSwitch(sub.Box, choice, sw_id, enabled, function(_id, value)
						local cur = Config.Values[key]
						local updated = if type(cur) == "table" then table.clone(cur) else {}
						updated[choice] = if value then true else nil
						Config.Set(key, updated)
					end)
					updates[choice] = Config.GetUpdateEvent(sw_id)
					switches[sw] = string.lower(choice) .. " " .. string.lower(item.Title)
				end

				table.insert(
					unsubscribes,
					Config.Subscribe(key, function(value)
						if type(value) == "table" then
							for choice, update in updates do
								update(value[choice] == true)
							end
						end
					end)
				)
			end
		end
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		for sw, label in switches do
			ShowIf.SetVisible(sw, string.find(label, q, 1, true) ~= nil, false)
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
		for _, unsub in unsubscribes do
			unsub()
		end
	end)
end
end

__ATLAS_MODS["@s/ui_modals/bear_priority"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateSlider = __ATLAS_REQUIRE("@s/library/elements/slider")
local BearSchema = __ATLAS_REQUIRE("@s/ui_modals/schema/bear_priority")

local modal_instance

return function(library)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local modal = CreateModal(library.Screen, library.Main, "Quest Bear Priority (1 = Highest)")
	modal_instance = modal.Instance

	local box = modal.Box
	local search = box.TextBox
	local rows = {}

	local folder = BearSchema.Children[1]
	if folder and folder.Children then
		for _, item in folder.Children do
			if item.Kind == "slider" then
				local cur = Config.Values[item.ID]
				local val = if type(cur) == "number" then cur else (item.Default or item.Min)
				local row = CreateSlider(box, item.Title, item.ID, item.Min, item.Max, val, function(id, value)
					Config.Set(id, value)
				end)
				rows[row] = string.lower(item.Title)
			end
		end
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		for row, label in rows do
			row.Visible = string.find(label, q, 1, true) ~= nil
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
	end)
end
end

__ATLAS_MODS["@s/ui_modals/beequips"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateSwitch = __ATLAS_REQUIRE("@s/library/elements/switch")
local CreateSlider = __ATLAS_REQUIRE("@s/library/elements/slider")
local BeequipSchema = __ATLAS_REQUIRE("@s/ui_modals/schema/beequips")

local modal_instance

return function(library, mode)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local is_buy = mode == "buy"
	local key = if is_buy then "beequips_to_buy" else "discard_beequips"
	local title = if is_buy then "Dapper Shop — Beequips To Buy" else "Auto Delete Beequips"
	local modal = CreateModal(library.Screen, library.Main, title)
	modal_instance = modal.Instance

	local box = modal.Box
	local search = box.TextBox
	local switches = {}
	local updates = {}

	if not is_buy then
		local cur_pot = Config.Values["bq_del_max_pot"]
		CreateSlider(box, "Max Potential To Delete (★)", "bq_del_max_pot", 1, 5, if type(cur_pot) == "number" then cur_pot else 3, function(id, val)
			Config.Set(id, val)
		end)
	end

	local folder = BeequipSchema.Children[1]
	local dd = if folder and folder.Children then folder.Children[1] else nil
	local names = if dd and dd.Kind == "dropdown" and dd.Values then dd.Values else {}
	local saved = Config.Values[key]

	for _, name in names do
		local sw_id = `{key}_{name}`
		local enabled = type(saved) == "table" and saved[name] == true
		local sw = CreateSwitch(box, name, sw_id, enabled, function(_id, value)
			local cur = Config.Values[key]
			local updated = if type(cur) == "table" then table.clone(cur) else {}
			updated[name] = if value then true else nil
			Config.Set(key, updated)
		end)
		updates[name] = Config.GetUpdateEvent(sw_id)
		switches[sw] = string.lower(name)
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		for sw, label in switches do
			sw.Visible = string.find(label, q, 1, true) ~= nil
		end
	end)

	local unsub = Config.Subscribe(key, function(value)
		if type(value) == "table" then
			for name, update in updates do
				update(value[name] == true)
			end
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
		unsub()
	end)
end
end

__ATLAS_MODS["@s/ui_modals/changelogs"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local Releases = __ATLAS_REQUIRE("@s/ui_modals/schema/changelogs")

local function add_row(box, text, heading)
	local label = Instance.new("TextLabel")
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.Font = if heading then Enum.Font.GothamBold else Enum.Font.GothamMedium
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = if heading then 14 else 13
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.Text = text
	label.Size = UDim2.new(1, 0, 0, if heading then 22 else 17)
	label.Parent = box
end

local modal_instance

return function(library)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local modal = CreateModal(library.Screen, library.Main, "Changelogs")
	modal_instance = modal.Instance

	local box = modal.Box
	box.TextBox:Destroy()

	for _, release in Releases do
		add_row(box, release.Version, true)

		for _, change in release.Changes do
			add_row(box, `• {change}`, false)
		end
	end
end
end

__ATLAS_MODS["@s/ui_modals/duped_tokens"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateSwitch = __ATLAS_REQUIRE("@s/library/elements/switch")

local Tokens = __ATLAS_REQUIRE("@s/utils/constants/duped_tokens")
local modal_instance

return function(library)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local saved = Config.State.duped_tokens_wl
	local modal = CreateModal(library.Screen, library.Main, "Allowed Duped Tokens")
	modal_instance = modal.Instance

	local box = modal.Box
	local search = box.TextBox

	local switches = {}
	local updates = {}

	for _, token in Tokens do
		local name = token.Name
		local id = `duped_tokens_wl_{name}`
		local enabled = type(saved) == "table" and saved[name] == true

		local switch = CreateSwitch(box, name, id, enabled, function(_id, value)
			local updated = table.clone(Config.State.duped_tokens_wl)
			updated[name] = if value then true else nil
			Config.Set("duped_tokens_wl", updated)
		end)

		updates[name] = Config.GetUpdateEvent(id)
		switches[switch] = string.lower(name)
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		local text = string.lower(search.Text)

		for switch, name in switches do
			switch.Visible = string.find(name, text, 1, true) ~= nil
		end
	end)

	local unsubscribe = Config.Subscribe("duped_tokens_wl", function(value)
		if type(value) == "table" then
			for name, update in updates do
				update(value[name] == true)
			end
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
		unsubscribe()
	end)
end
end

__ATLAS_MODS["@s/ui_modals/hive_slot"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local Remotes = __ATLAS_REQUIRE("@s/remotes")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local HiveCells = __ATLAS_REQUIRE("@s/utils/hive_cells")

local modal_instance

return function(library)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local modal = CreateModal(library.Screen, library.Main, "Select Hive Bee Slot (5x10)")
	modal_instance = modal.Instance

	local box = modal.Box
	box.TextBox:Destroy()

	local ok, cache = pcall(Remotes.Cache)
	local safe_cache = if ok and type(cache) == "table" then cache else {}

	local grid = Instance.new("Frame")
	grid.AutomaticSize = Enum.AutomaticSize.XY
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, 0, 0, 0)
	grid.Parent = box

	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(92, 34)
	layout.CellPadding = UDim2.fromOffset(4, 4)
	layout.FillDirectionMaxCells = 5
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	local buttons = {}

	local function refresh_selection()
		local sel_c = Config.Values["hive_slot_col"] or 1
		local sel_r = Config.Values["hive_slot_row"] or 1
		for _, entry in buttons do
			local is_sel = entry.Col == sel_c and entry.Row == sel_r
			entry.Btn.BackgroundColor3 = if is_sel then Utils.OriginalColor else Utils.ModalTabsBackColor
		end
	end

	local order = 0
	for row = 10, 1, -1 do
		for col = 1, 5 do
			order += 1
			local cell = HiveCells.GetCell(safe_cache, col, row)
			local bee_name = HiveCells.GetBeeType(cell) or "Empty"
			local lvl = if type(cell) == "table" and type(cell.Lvl) == "number" then ` L{cell.Lvl}` else ""
			local gifted = if HiveCells.HasTrait(cell, "Gifted") then "★" else ""

			local btn = Instance.new("TextButton")
			btn.LayoutOrder = order
			btn.BorderSizePixel = 0
			btn.Font = Enum.Font.GothamMedium
			btn.TextSize = 11
			btn.TextColor3 = Color3.new(1, 1, 1)
			btn.Text = `({col},{row}) {gifted}{bee_name}{lvl}`
			btn.Parent = grid
			Utils.AddCorner(btn, 4)

			btn.Activated:Connect(function()
				Config.Set("hive_slot_col", col)
				Config.Set("hive_slot_row", row)
				refresh_selection()
			end)
			table.insert(buttons, { Btn = btn, Col = col, Row = row })
		end
	end

	refresh_selection()
	modal.Instance.Destroying:Once(function()
		modal_instance = nil
	end)
end
end

__ATLAS_MODS["@s/ui_modals/materials"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local Materials = __ATLAS_REQUIRE("@s/features/materials")
local Folders = __ATLAS_REQUIRE("@s/ui_modals/schema/materials").Children
local EggTypes = __ATLAS_REQUIRE("@s/services").ReplicatedStorage.EggTypes

local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateSlider = __ATLAS_REQUIRE("@s/library/elements/slider")
local CreateSwitch = __ATLAS_REQUIRE("@s/library/elements/switch")

local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddListLayout = Utils.AddListLayout

local GAP = 4
local modal_instance

local function set_value(id, value, silent)
	Config.Set(id, value, silent)
end

return function(library)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local modal = CreateModal(library.Screen, library.Main, "Materials")
	modal_instance = modal.Instance

	local box = modal.Box
	local search = box.TextBox

	local groups = {}

	for i, folder in Folders do
		local material = Materials.List[i]
		local children = folder.Children

		if not children or #children == 0 then
			continue
		end

		local divider = Instance.new("Frame")
		divider.BackgroundColor3 = Utils.ObjectColor
		divider.BorderSizePixel = 0
		divider.Size = UDim2.new(1, -20, 0, 2)
		divider.Visible = i ~= 1
		divider.Parent = box

		local group = Instance.new("Frame")
		group.BackgroundTransparency = 1
		group.Size = UDim2.new(1, -20, 0, #children * (20 + GAP) - GAP)
		AddListLayout(group, GAP)
		group.Parent = box

		table.insert(groups, {
			Name = string.lower(folder.Title),
			Divider = divider,
			Frame = group,
		})

		for i, item in children do
			local kind = item.Kind

			if kind == "switch" or kind == "slider" then
				local id = item.ID
				local saved = Config.Values[id]
				local instance

				if kind == "switch" then
					local switch = CreateSwitch(group, item.Title, id, saved == true, set_value, item.Options)
					instance = switch

					if i == 1 then
						local egg_type = Materials.EggType(material.Name)
						local decal = EggTypes:FindFirstChild(egg_type .. "Icon")

						if decal and decal:IsA("Decal") then
							local icon = Instance.new("ImageLabel")
							icon.BackgroundTransparency = 1
							icon.Image = decal.Texture
							icon.Position = UDim2.fromOffset(25, 0)
							icon.Size = UDim2.fromOffset(20, 20)
							icon.Parent = switch

							local label = switch.TextButton.TextLabel
							label.Position = UDim2.fromOffset(50, 0)
						end
					end
				elseif kind == "slider" then
					local initial = if type(saved) == "number" then saved else item.Default or item.Min
					instance = CreateSlider(group, item.Title, id, item.Min, item.Max, initial, set_value, item.Options)
				end

				instance.Size = UDim2.new(1, 0, 0, 20)
			end
		end
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		local text = string.lower(search.Text)
		local first = true

		for _, group in groups do
			local visible = string.find(group.Name, text, 1, true) ~= nil
			group.Frame.Visible = visible
			group.Divider.Visible = visible and not first

			if visible then
				first = false
			end
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
	end)
end
end

__ATLAS_MODS["@s/ui_modals/memory_match"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local EggTypes = __ATLAS_REQUIRE("@s/services").ReplicatedStorage.EggTypes

local Remotes = __ATLAS_REQUIRE("@s/remotes")
local GameTypes = Remotes.MemoryMatchGameTypes
local StickerTypes = Remotes.StickerTypes

local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateFolder = __ATLAS_REQUIRE("@s/library/elements/folder")
local CreateSwitch = __ATLAS_REQUIRE("@s/library/elements/switch")

local map = {
	Basic = "Memory Match",
	BadgeGuild = "Mega Memory Match",
	Night = "Night Memory Match",
	["35Zone"] = "Extreme Memory Match",
	Winter = "Winter Memory Match",
}

local order = {
	"Basic",
	"BadgeGuild",
	"Night",
	"35Zone",
	"Winter",
}

local modal_instance

return function(library)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local modal = CreateModal(library.Screen, library.Main, "Memory Match Items Blacklist")
	modal_instance = modal.Instance

	local box = modal.Box
	local search = box.TextBox

	local switches = {}
	local updates = {}
	local unsubscribes = {}

	for name, data in GameTypes do
		local display_name = map[name]
		if not display_name then
			continue
		end

		--idk how to format this 😭
		local folder = CreateFolder(
			nil,
			display_name,
			box,
			nil,
			if name == "Basic"
				then {
					Enabled = true,
				}
				else nil
		)

		local folder_box = folder.Box
		folder.Instance.BackgroundColor3 = Utils.ModalTabsBackColor
		folder.Instance.LayoutOrder = table.find(order, name) or 10

		local id = `memorymatch_bl_{name}`
		local saved = Config.Values[id]

		for _, pool in data.Pool do
			local item_name = pool.Name
			local item_id = `memorymatch_bl_{name}_{item_name}`
			local enabled = type(saved) == "table" and saved[item_name] == true

			local switch = CreateSwitch(folder_box, item_name, item_id, enabled, function(_id, value)
				local config = Config.Values[id]
				assert(type(config) == "table")

				local updated = table.clone(config)
				updated[item_name] = if value then true else nil
				Config.Set(id, updated)
			end)

			local cat = pool.Prize.Category
			local sticker_type = if cat == "Sticker" then StickerTypes[pool.Prize.Type] else nil
			local egg_decal = if cat == "Eggs" then EggTypes:FindFirstChild(pool.Prize.Type .. "Icon") else nil

			local image = if sticker_type
				then sticker_type.Image
				elseif egg_decal and egg_decal:IsA("Decal") then egg_decal.Texture
				else nil

			if image then
				local icon = Instance.new("ImageLabel")
				icon.BackgroundTransparency = 1
				icon.Image = image
				icon.Position = UDim2.fromOffset(25, 0)
				icon.Size = UDim2.fromOffset(20, 20)
				icon.Parent = switch

				local label = switch.TextButton.TextLabel
				label.Position = UDim2.fromOffset(50, 0)
			end

			switches[switch] = string.lower(pool.Prize.Type) .. string.lower(name)
			updates[item_name] = Config.GetUpdateEvent(item_id)
		end

		local unsubscribe = Config.Subscribe(id, function(value)
			if type(value) == "table" then
				for item_name, update in updates do
					update(value[item_name] == true)
				end
			end
		end)

		table.insert(unsubscribes, unsubscribe)
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		local text = string.lower(search.Text)

		for switch, name in switches do
			ShowIf.SetVisible(switch, string.find(name, text, 1, true) ~= nil, false)
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
		for _, unsubscribe in unsubscribes do
			unsubscribe()
		end
	end)
end
end

__ATLAS_MODS["@s/ui_modals/mutations"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateSwitch = __ATLAS_REQUIRE("@s/library/elements/switch")
local CreateSlider = __ATLAS_REQUIRE("@s/library/elements/slider")
local HiveSchema = __ATLAS_REQUIRE("@s/ui_modals/schema/hive")

local MUTATION_LABELS = {
	ConvRateMul = "Convert Amount (%)",
	ConvRateAdd = "Convert Amount (+)",
	AttackMul = "Attack (%)",
	AttackAdd = "Attack (+)",
	GatherMul = "Gather Amount (%)",
	GatherAdd = "Gather Amount (+)",
	Energy = "Energy (%)",
	InstantConversion = "Instant Conversion (%)",
	AbilityRate = "Bee Ability Rate (%)",
}

local modal_instance

return function(library)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local modal = CreateModal(library.Screen, library.Main, "Configure Bee Mutations")
	modal_instance = modal.Instance

	local box = modal.Box
	local search = box.TextBox
	local switches = {}
	local updates = {}

	local cur_min = Config.Values["hive_mutations_min_val"]
	CreateSlider(box, "Minimum Mutation Value", "hive_mutations_min_val", 0, 100, if type(cur_min) == "number" then cur_min else 10, function(id, val)
		Config.Set(id, val)
	end)

	local saved = Config.Values["hive_mutations_types"]
	local folder = HiveSchema.Children[1]
	local dd = if folder and folder.Children then folder.Children[3] else nil
	local muts = if dd and dd.Kind == "dropdown" and dd.Values then dd.Values else {}

	for _, mkey in muts do
		local label = MUTATION_LABELS[mkey] or mkey
		local sw_id = `hive_mut_{mkey}`
		local enabled = type(saved) == "table" and saved[mkey] == true
		local sw = CreateSwitch(box, label, sw_id, enabled, function(_id, value)
			local cur = Config.Values["hive_mutations_types"]
			local updated = if type(cur) == "table" then table.clone(cur) else {}
			updated[mkey] = if value then true else nil
			Config.Set("hive_mutations_types", updated)
		end)
		updates[mkey] = Config.GetUpdateEvent(sw_id)
		switches[sw] = string.lower(label .. " " .. mkey)
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		for sw, label in switches do
			sw.Visible = string.find(label, q, 1, true) ~= nil
		end
	end)

	local unsub = Config.Subscribe("hive_mutations_types", function(value)
		if type(value) == "table" then
			for mkey, update in updates do
				update(value[mkey] == true)
			end
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
		unsub()
	end)
end
end

__ATLAS_MODS["@s/ui_modals/planters_rewards"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateSwitch = __ATLAS_REQUIRE("@s/library/elements/switch")
local RewardsSchema = __ATLAS_REQUIRE("@s/ui_modals/schema/planters_rewards")

local modal_instance

return function(library)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local modal = CreateModal(library.Screen, library.Main, "Planter Monthly Wax Rewards")
	modal_instance = modal.Instance

	local box = modal.Box
	local search = box.TextBox
	local switches = {}
	local updates = {}

	local saved = Config.Values["planters_rewards_targets"]
	local folder = RewardsSchema.Children[1]
	local dropdown = if folder and folder.Children then folder.Children[1] else nil
	local values = if dropdown and dropdown.Kind == "dropdown" and dropdown.Values then dropdown.Values else {}

	for _, name in values do
		local item_id = `planters_rewards_target_{name}`
		local enabled = type(saved) == "table" and saved[name] == true

		local sw = CreateSwitch(box, name, item_id, enabled, function(_id, value)
			local cur = Config.Values["planters_rewards_targets"]
			local updated = if type(cur) == "table" then table.clone(cur) else {}
			updated[name] = if value then true else nil
			Config.Set("planters_rewards_targets", updated)
		end)

		updates[name] = Config.GetUpdateEvent(item_id)
		switches[sw] = string.lower(name)
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		for sw, label in switches do
			sw.Visible = string.find(label, q, 1, true) ~= nil
		end
	end)

	local unsubscribe = Config.Subscribe("planters_rewards_targets", function(value)
		if type(value) == "table" then
			for name, update in updates do
				update(value[name] == true)
			end
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
		unsubscribe()
	end)
end
end

__ATLAS_MODS["@s/ui_modals/priority_tokens"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateFolder = __ATLAS_REQUIRE("@s/library/elements/folder")
local CreateSwitch = __ATLAS_REQUIRE("@s/library/elements/switch")
local PriorityTokens = __ATLAS_REQUIRE("@s/utils/constants/priority_tokens")

local modal_instance

return function(library)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local modal = CreateModal(library.Screen, library.Main, "Priority Tokens")
	modal_instance = modal.Instance

	local box = modal.Box
	local search = box.TextBox

	local switches = {}
	local unsubscribes = {}

	local sections = {
		{ Title = "AutoFarm Priority", Key = "priority_autofarm_tokens", Enabled = true },
		{ Title = "Loot Priority", Key = "priority_loot_tokens", Enabled = false },
	}

	for idx, sec in sections do
		local folder = CreateFolder(nil, sec.Title, box, nil, if sec.Enabled then { Enabled = true } else nil)
		folder.Instance.BackgroundColor3 = Utils.ModalTabsBackColor
		folder.Instance.LayoutOrder = idx

		local saved = Config.Values[sec.Key]
		local updates = {}

		for _, entry in PriorityTokens do
			local name = entry.Name
			local item_id = `{sec.Key}_{name}`
			local enabled = type(saved) == "table" and saved[name] == true

			local sw = CreateSwitch(folder.Box, name, item_id, enabled, function(_id, value)
				local cur = Config.Values[sec.Key]
				local updated = if type(cur) == "table" then table.clone(cur) else {}
				updated[name] = if value then true else nil
				Config.Set(sec.Key, updated)
			end)

			updates[name] = Config.GetUpdateEvent(item_id)
			switches[sw] = string.lower(name) .. " " .. string.lower(sec.Title)
		end

		table.insert(
			unsubscribes,
			Config.Subscribe(sec.Key, function(value)
				if type(value) == "table" then
					for name, update in updates do
						update(value[name] == true)
					end
				end
			end)
		)
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		local query = string.lower(search.Text)
		for sw, label in switches do
			ShowIf.SetVisible(sw, string.find(label, query, 1, true) ~= nil, false)
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
		for _, unsub in unsubscribes do
			unsub()
		end
	end)
end
end

__ATLAS_MODS["@s/ui_modals/rbc"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateSwitch = __ATLAS_REQUIRE("@s/library/elements/switch")
local RbcSchema = __ATLAS_REQUIRE("@s/ui_modals/schema/rbc")

local MODE_META = {
	bees = { Title = "RBC Bee Priority", Key = "rbc_bee_priority", Index = 1 },
	upgrades = { Title = "RBC Custom Upgrades", Key = "rbc_custom_upgrades", Index = 2 },
	materials = { Title = "RBC Materials", Key = "rbc_materials_list", Index = 3 },
}

local modal_instance

return function(library, mode)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local meta = MODE_META[mode] or MODE_META.bees
	local modal = CreateModal(library.Screen, library.Main, meta.Title)
	modal_instance = modal.Instance

	local box = modal.Box
	local search = box.TextBox
	local switches = {}
	local updates = {}

	local folder = RbcSchema.Children[1]
	local dd = if folder and folder.Children then folder.Children[meta.Index] else nil
	local values = if dd and dd.Kind == "dropdown" and dd.Values then dd.Values else {}
	local saved = Config.Values[meta.Key]

	for _, name in values do
		local sw_id = `{meta.Key}_{name}`
		local enabled = type(saved) == "table" and saved[name] == true
		local sw = CreateSwitch(box, name, sw_id, enabled, function(_id, value)
			local cur = Config.Values[meta.Key]
			local updated = if type(cur) == "table" then table.clone(cur) else {}
			updated[name] = if value then true else nil
			Config.Set(meta.Key, updated)
		end)
		updates[name] = Config.GetUpdateEvent(sw_id)
		switches[sw] = string.lower(name)
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		for sw, label in switches do
			sw.Visible = string.find(label, q, 1, true) ~= nil
		end
	end)

	local unsub = Config.Subscribe(meta.Key, function(value)
		if type(value) == "table" then
			for name, update in updates do
				update(value[name] == true)
			end
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
		unsub()
	end)
end
end

__ATLAS_MODS["@s/ui_modals/schema/amulet"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")

local STAT_CHOICES = {
	"Pollen",
	"Blue Pollen",
	"Red Pollen",
	"White Pollen",
	"Pollen From Bees",
	"Critical Chance",
	"Critical Power",
	"Instant Conversion",
	"Convert Rate",
	"Bee Ability Rate",
	"Bee Attack",
	"Bamboo Field Pollen",
	"Blue Flower Field Pollen",
	"Cactus Field Pollen",
	"Clover Field Pollen",
	"Coconut Field Pollen",
	"Dandelion Field Pollen",
	"Mountain Top Field Pollen",
	"Mushroom Field Pollen",
	"Pepper Patch Pollen",
	"Pine Tree Forest Pollen",
	"Pineapple Patch Pollen",
	"Pumpkin Patch Pollen",
	"Rose Field Pollen",
	"Spider Field Pollen",
	"Strawberry Field Pollen",
	"Stump Field Pollen",
	"Sunflower Field Pollen",
	"Goo",
	"Goo Conversion",
	"Movement Collection",
}

local STAR_PASSIVES = {
	"Pop Star",
	"Scorching Star",
	"Gummy Star",
	"Guiding Star",
	"Star Saw",
	"Star Shower",
}

local KINDS = {
	{ Key = "kb", Title = "King Beetle Amulet" },
	{ Key = "snail", Title = "Shell Amulet" },
	{ Key = "ant", Title = "Ant Amulet" },
	{ Key = "star", Title = "Star Amulet" },
	{ Key = "cog", Title = "Cog Amulet" },
}

local folders = {}
for _, k in KINDS do
	local children = {
		UI.Slider("Minimum Matched Stats", `amulet_cfg_{k.Key}_min_stats`, 0, 5, 2),
		UI.Dropdown("Wanted Stats", `amulet_cfg_{k.Key}_stats`, STAT_CHOICES, {}, { Multiple = true }),
	}
	if k.Key == "star" then
		table.insert(
			children,
			UI.Dropdown("Wanted Passives", `amulet_cfg_{k.Key}_passives`, STAR_PASSIVES, {}, { Multiple = true })
		)
	end
	table.insert(folders, UI.Folder(k.Title, children))
end

return UI.Tab("Amulet Filters", "", folders)
end

__ATLAS_MODS["@s/ui_modals/schema/bear_priority"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")

local BEARS = {
	{ Name = "Bee Bear", Key = "beebear" },
	{ Name = "Spirit Bear", Key = "spiritbear" },
	{ Name = "Gummy Bear", Key = "gummybear" },
	{ Name = "Onett", Key = "onett" },
	{ Name = "Dapper Bear", Key = "dapperbear" },
	{ Name = "Science Bear", Key = "sciencebear" },
	{ Name = "Black Bear", Key = "blackbear" },
	{ Name = "Mother Bear", Key = "motherbear" },
	{ Name = "Panda Bear", Key = "pandabear" },
	{ Name = "Brown Bear", Key = "brownbear" },
	{ Name = "Polar Bear", Key = "polarbear" },
	{ Name = "Bucko Bee", Key = "buckobee" },
	{ Name = "Riley Bee", Key = "rileybee" },
	{ Name = "Honey Bee", Key = "honeybee" },
}

local items = {}
for idx, bear in BEARS do
	table.insert(items, UI.Slider(bear.Name, `quest_bear_prio_{bear.Key}`, 1, #BEARS, idx))
end

return UI.Tab("Bear Priority", "", {
	UI.Folder("Bear Priority (1 = Highest)", items),
})
end

__ATLAS_MODS["@s/ui_modals/schema/beequips"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")

local BEEQUIP_NAMES = {
	"Autumn Sunhat",
	"Bandage",
	"Bead Lizard",
	"Beekeeper's Medal",
	"Beret",
	"Bottle Cap",
	"Camphor Lip Balm",
	"Candy Ring",
	"Charm Bracelet",
	"Charity Bracelet",
	"Demon Talisman",
	"Elf Cap",
	"Fidget Spinner",
	"Gummyball",
	"Heroic Helm",
	"Icicles",
	"Kazoo",
	"Lei",
	"Monster Finger Puppet",
	"Pan Lid",
	"Paper Angel",
	"Paperclip",
	"Pinecone",
	"Pink Eraser",
	"Pink Shades",
	"Poinsettia",
	"Rose Headband",
	"Safety Cone",
	"Shell Necklace",
	"Six-Point Shuriken",
	"Smiley Sticker",
	"Snow Tiara",
	"Snowglobe",
	"Sweatband",
	"Thimble",
	"Thumbtack",
	"Toy Drum",
	"Toy Horn",
	"Whistle",
}

return UI.Tab("Beequips", "", {
	UI.Folder("Beequips Config", {
		UI.Dropdown("Beequips To Buy", "beequips_to_buy", BEEQUIP_NAMES, {}, { Multiple = true }),
		UI.Dropdown("Beequips To Delete", "discard_beequips", BEEQUIP_NAMES, {}, { Multiple = true }),
		UI.Slider("Max Potential To Delete", "bq_del_max_pot", 1, 5, 3),
	}),
})
end

__ATLAS_MODS["@s/ui_modals/schema/changelogs"] = function()
return {
	{
		Version = "v1.14.1 (Atlas Clean — High-Throughput WalkSpeed Token Collection)",
		Changes = {
			"Fixed over-braking & slow token expiry from v1.14.0: WalkSpeed <= 65 runs at full 100% speed; above 65 WS only trims in the final 3..6 studs with a 58 studs/s floor (instead of crawling at 20 studs/s over 14 studs)",
			"Widened WalkSpeed pickup gate to 3.5 XZ / 4.6 3D (still strictly inside BSS <5.0 sphere), cut confirm hold from 0.25s to 0.08s, recenter only if drifted past 3.5 XZ, and removed post-token dead-stop Move(0,0,0) so momentum chains seamlessly between tokens",
			"Purged expired ghost tokens (TokensIdMap.End <= os.clock()) in FarmParticle and token scanners (24.tokenlink / 25.prioritytoken / 32.token) so the bot never wastes time walking to expired tokens",
			"Applied matching fast high-WS trim (3..6 studs, 58 studs/s floor) to falling/farm.luau and duped/{19,20,22} (3.0-stud arrival, 0.10s hold)",
		},
	},
	{
		Version = "v1.14.0 (Atlas Clean — Smooth Tween Turning & Accurate WalkSpeed Tokens)",
		Changes = {
			"Added exponential shortest-arc body yaw turning (WrapAngle / LookYaw / StepYaw, TURN_RATE=10 rad/s) & display-locked PreRender cadence in movement/tween.luau so gliding, long-range TweenTo (native quaternion slerp), and boss stepping turn smoothly instead of sliding sideways/backwards",
			"Added continuous heading/velocity blending across consecutive GlideTo token hops (STEER_RATE=14, tightening to 100% inside 6 studs so tokens never get orbited) and preserved HoldAt arrival yaw",
			"Added ShiftLock & BodyGyro arbitration (ShouldAutoRotate) so face_bubbles/face_blooms/face_fires and manual ShiftLock never fight auto-rotation",
			"Wired shared smooth yaw + WaitVisualStep into 18.combat.luau (King Beetle diamond & Tunnel Bear kite)",
			"Fixed missed tokens on high Custom WalkSpeed: proportional Humanoid:Move deceleration inside brake distance, tight 2.5 XZ / 4.2 3D arrival gate, 0.25s server-confirm hold with momentum recentering (never deletes bucket[id] prematurely or detours to 34.flower), live re-steered arrival on duped tokens (19/20/22), and uninflated catch radius + hold recentering in falling/farm.luau",
		},
	},
	{
		Version = "v1.13.9 (Atlas Clean — Fix Follow Player)",
		Changes = {
			"Fixed empty Follow Player dropdown in ui_schema/2.farming.luau: added live Values callback listing sorted server players (excluding LocalPlayer)",
			"Fixed dead follow task activation in 30.follow.luau, ui_config_actions/2.farming.luau, and tasks/tabs/2.farming.luau: Manager.EnabledTasks.follow was never set anywhere when selecting a player or loading a saved config",
			"Fixed player lookup & stale state in 30.follow.luau: resolves via Players:FindFirstChild / DisplayName (with workspace fallback), clears stale Field/Following when switching target or setting 'None' or when the target leaves, safely checks follow_fields_bl, and cancels setfield immediately on selection",
		},
	},
	{
		Version = "v1.13.8 (Atlas Clean — Reactive Tunnel Bear Kite & Safe-Speed King Beetle Dodge)",
		Changes = {
			"Fixed Tunnel Bear combat in 18.combat.luau: enters safely at west drop-in (284, 6, -46) instead of walking straight into Tunnel Bear at (507, 5, -45), probes east only until Tunnel Bear spawns, kites live on every frame at a 34-stud standoff (19 studs outside AttackRadius=15) for up to 145s, and performs a wall-hug + jump slip-past bypass when cornered near either end",
			"Upgraded King Beetle combat to frame-by-frame reactive avoidance: immediately detects King Beetle within 24 studs mid-leg and blends away-push (75%) + diamond tangent (25%) inside cave bounds (X=134..225, Z=162..227) instead of waiting for the next corner",
			"Capped combat boss tween speed to 36 studs/s (BOSS_MAX_TWEEN_SPEED) with upright velocity-zeroed stepping so bees keep attack lock and bosses can never lunge through high-speed straight-line tweens (CanCollide stays enabled in caves/tunnel to prevent wall clipping)",
		},
	},
	{
		Version = "v1.13.7 (Atlas Clean — Continuous Flat In-Field Glide)",
		Changes = {
			"Added GlideTo + ReleaseGlide in movement/tween.luau: replaces start-stop TweenService:Create + per-token noclip toggling with continuous Heartbeat CFrame gliding at constant speed, upright yaw lock, zero object churn, and cached noclip with 0.35s idle auto-restore (also released immediately on disable/RestoreVisuals)",
			"Locked in-field glide height flat to FieldPosition.Y + 3.0 across normal field tokens (ResolveTweenY & resolve_glide_y only dip if a token sits >3.5 studs below field plane) and removed vertical mid-hold dipping during token confirm dwell (0.18s max, instant exit on server Collect)",
			"Switched all in-field tween callers (FarmParticle with live dynamic_target tracking for clouds/fuzzbombs, falling/farm.luau, duped/{19,20,22}, 21.petals.luau, 25.toys.luau, 1.convert.luau) to GlideTo while keeping TweenTo for long-range travel",
		},
	},
	{
		Version = "v1.13.6 (Atlas Clean — Boss Loot Collection & King Beetle Diamond Pattern)",
		Changes = {
			"Added shared BossLoot.Sweep (features/boss_loot.luau): waits for BSS server loot waves (Condensed/Line/FieldScatter), matches 3D <5-stud pickup height, uses TweenTo+HoldAt or precise WalkTo+confirm dwell, skips unreachable tokens after 2 attempts so one stuck token never blocks the pile, and enforces cave bounds",
			"Wired BossLoot.Sweep across every boss & bug: King Beetle (cave-bounded X=124..235 Z=151..237 so Blue Flower/Clover tokens are never chased through walls), Tunnel Bear (85-stud Line sweep), Coconut Crab (65-stud FieldScatter), Mondo Chick (active sweep + returning 'farm' so SetField/Quests never drag player off Mountain Top), Vicious Bee, Windy Bee, Snowbear, Robo Party, and Bug Run",
			"Fixed King Beetle arena coordinates from wall-clipped (187, 4, 140) to verified cave center (180, 4, 194) from navmesh nodes 199..278 (X=121..238, Z=149..240, Y=2) and replaced random/wall-bouncing circle path with deterministic 4-vertex counter-clockwise diamond pattern (15-21 studs wall clearance, >=23.5 studs center clearance vs AttackRadius=17, momentum turning via next_target, boss-clearance reversal with 1s hysteresis)",
		},
	},
	{
		Version = "v1.13.5 (Atlas Clean — Accurate Petal & Bloom Collection)",
		Changes = {
			"Fixed critical Blooms schema bug in listeners/functions/blooms.luau: BSS PoppablePlant_Spawn sends `data.Pos` (not `data.Position`), plus hooked `PoppablePlant_InitPlants` and seeded existing `workspace.Happenings.PoppablePlants` models",
			"Fixed Blooms hook activation in ui_config_actions/{2.farming,9.settings}.luau: turning on Farm Blooms, Farm Near Blooms, Face Blooms, or Hide Blooms (and saved-config startup) now properly activates the PoppablePlant hooks",
			"Rebuilt falling Petal collection (listeners/functions/particles.luau + 21.petals.luau): tracks exact `{ Pos, Start, End, Duration, ID }`, listens to BSS `Events.PetalCollected` for instant collection confirmation, schedules by soonest catchable landing time instead of deleting petals 25 studs in the air, holds dead-center on `GoalPos` until caught/landed, and chains petal-to-petal cleanly",
			"Improved 27.blooms.luau: live `PoppablePlants` fallback, dead-model cleanup, tightened anchor range (`16` studs) and auto-approach when outside range so pollen collection reliably pops Blooms",
		},
	},
	{
		Version = "v1.13.4 (Atlas Clean — Accurate Tween Token Collection)",
		Changes = {
			"Fixed TweenTo (movement/tween.luau): tight in-field skip (0.75 vs 4 studs) & arrival (2.5 vs 12 studs) radii, upright yaw-preserving CFrame (no rotation snapping), Stepped noclip/zero-velocity enforcement against Humanoid collision reset, exact post-tween CFrame pin, early should_abort cancellation, and HoldAt dwell helper",
			"Fixed FarmParticle (movement/init.luau): matches BSS's exact 3D <5-stud server Collectible sphere (resolve_tween_y prevents floor clipping & hovering), confirms server CollectibleEvent('Collect'/'Destroy') via HoldAt (up to 0.28s, exits immediately on collect) instead of deleting tokens locally and bolting away, and returns false on tracked token pickup so run_fallback() chains token-to-token without detouring to random 34.flower spots",
			"Added CollectibleEvent 'Destroy' cleanup in listeners/functions/tokens.luau so expired tokens never linger as ghost tween targets",
			"Wired in-field tween_farm accuracy into falling showers/coconuts (falling/farm.luau), duped tokens/bear/smiley, toy loot sweeps (25.toys.luau), and Festive Gift pickup (1.convert.luau)",
		},
	},
	{
		Version = "v1.13.3 (Atlas Clean — Fix Quest / SetField Ping-Pong Scheduler Bug)",
		Changes = {
			"Fixed critical scheduler bug in tasks/init.luau: previously when 20.quests (or combat/planters/toys/badges/follow) returned 'farm', the main Queue loop continued straight into 39.setfield and overwrote State.FieldName back to the default field on every single tick, causing infinite ping-pong",
			"Added Context.FarmClaimed deferred farm-turn ownership in tasks/init.luau (rbc/puffshrooms/guiding break immediately; quests/combat/planters/toys/badges/follow claim the single farming turn while still letting discrete Planters/Toys/Hive/Progression maintenance run unstarved before farming the winning field)",
			"Fixed 25.toys.luau boost_field returning true on the second tick (which previously let 39.setfield kick the character out of a boosted/Winds field)",
		},
	},
	{
		Version = "v1.13.2 (Atlas Clean — Gummy Bear / Glue Dispenser Lair Entry Fix)",
		Changes = {
			"Fixed MoveToGlueDispenser in movement/init.luau: actively jumps and climbs onto the Gummy Bee statue part (up to 4 attempts) instead of jumping in place beneath it, waits out Gumdrops 2s cooldown before jumping, and adds a live PlayerGui.ScreenGui.Alerts fallback listener",
			"Fixed Gumdrops waste bug: enforces BSS's strict 2s GummyBeeTouchTime window (1.75s guard) and aborts without firing Gumdrops if 'The Gummy Bee wants Gumdrops' never triggered",
			"Extended Gummy Lair routing in Move() to cover Gummy Bear, Gummy Boots, and any destination at Y > 10000 (not only Glue Dispenser / Gummy Mask / Gummyballer), and widened alerts.luau ReceiveAlert match to substring 'The Gummy Bee wants'",
		},
	},
	{
		Version = "v1.13.1 (Atlas Clean — Auto Progression & Auto Quest Priority Fixes)",
		Changes = {
			"Fixed Auto Progression (features/progression.luau): wired real BSS ReplicatedStorage.ItemPackages (PlayerHas, GetCost, CanPurchase/CheckRequirements), array+dict ownership detection across Accessories/Backpacks/Collectors, real cache.UnlockedCells slot count, fixed AceShop -> BadgeBearersGuild & Coconut Canister RefreshingVial, exact itemToPack Purchase + Auto-Equip payload, and 60s failed-purchase backoff eliminating infinite shop loops",
			"Overhauled Auto Quest prioritization (features/quests.luau + 20.quests.luau): attached NPC & ProgressRatio to all task buckets, fixed substring bear rank matching for Beesmas bears ('Bee Bear 2025/2026'), sorted Priority queue by Xmas -> Bear Rank -> Progress, integrated Rage into farm field scoring so it is never overwritten, and added multi-quest field overlap, color-to-field synergy, completion-proximity, and sticky hysteresis scoring",
			"Added cache-busting (?t=os.time()) and local-override warning to dist/loader.luau so stale local or CDN copies never silently mask updates",
		},
	},
	{
		Version = "v1.13.0 (Atlas Clean — Navmesh Packing & Runtime Hot-Path Optimization)",
		Changes = {
			"Packed 3,459-node navmesh waypoints & 22,153 connection edges with lossless VLQ-64 delta + symmetric/directed split encoding (scripts/pack_navmesh.py --verify): 460 KB -> 42.7 KB (-90.7%), cutting dist/script.luau by ~390 KB (-30%) and navmesh cold load by ~12.8x",
			"Rebuilt KD-tree in movement/pathfinding/nearest.luau as a SoA leaf-bucket (LEAF_MAX=6) iterative tree with in-place 3-way nth_element and inline scalar math (~3x faster lookups, ~2x faster build) + scalarized find_nodes.luau fallback",
			"Eliminated per-frame Vector3/.Unit allocations and redundant math.sqrt/WalkSpeed recomputations across PreRender & Heartbeat loops in walk.luau, movement/init.luau, listeners/{hooks,tokens,particles,flowers}, 1.convert.luau, 25.toys.luau, flame/token/duped farm loops, and combat tasks",
			"Reduced background polling & GC churn across features/tasks: O(1) precomputed x/y keys in utils/hive_cells.luau (~4.8x faster hive scans), readiness-before-smoking reorder + 3s idle poll throttle in 22.planters.luau, shared lazy Cache() + idle claim/priority throttling in 20.quests.luau, and O(1) dispatch/early-exits across stickers, beequips, badges, hive, rbc, wind_shrine, materials, and webhook",
		},
	},
	{
		Version = "v1.12.1 (Atlas Clean — P0/P1 Performance & Movement Pack)",
		Changes = {
			"Replaced h=0 Dijkstra with admissible multi-cannon Bellman-Ford heuristic + inline scalar math in search.luau (6-10x faster routing, <1ms/route on 3,459-node map, exact optimality) + soft +4.0s penalty on infeasible mandatory jumps",
			"Added 1.5-stud position-delta hysteresis in mesh_cache.luau and static per-field grid reuse in mesh.luau, eliminating per-frame avoid-mesh rebuild thrashing around moving mobs",
			"Shared single lazy workspace.Decorations RaycastParams filter (los_filter.luau) across find_nodes.luau and pathfinding/init.luau",
			"Upgraded falling/farm.luau to progress-based WalkSpeed stuck detection + capture radius scaling, added dynamic early-arrival glide drop in cannon.luau & diamond.luau, and gated stray debug print in 9.combo.luau",
			"Collapsed Puffshroom scanning in 14.puffshrooms.luau to a single GetDescendants() pass with weak Model->TextLabel caching (1s TTL)",
		},
	},
	{
		Version = "v1.12.0 (Atlas Clean — WalkSpeed-Dependent A* Pathfinding)",
		Changes = {
			"Added pure kinematics module (movement/pathfinding/kinematics.luau) and shared cannon time table (paths/cannon_costs.luau) adapting A* to live Humanoid.WalkSpeed, JumpPower/JumpHeight, and Gravity",
			"Upgraded A* search (search.luau) to minimum-time routing (walk time vs real Red Cannon/Portal travel times) and ballistic JumpLinks feasibility gating so wide shortcuts are skipped when Haste drops",
			"Added collinear corridor smoothing (LOS-checked) and bounded mid-route local re-path recovery (up to 2 attempts) in pathfinding/init.luau + smooth Jump1 settle ramp replacing the hardcoded WalkSpeed > 55 cliff",
			"Upgraded walk.luau WalkTo & MoveTowardFor with WalkSpeed-scaled passthrough arrival radius, overshoot plane detection (eliminating U-turn jitter on straight corridors), dynamic edge timeouts, and speed-normalized stuck-hop recovery",
			"Scaled custom Jump/MultiJump timeouts, TunnelBearDrop, Night Memory Match moon-step hold duration, KingBeetle settle delay, and FarmParticle stuck detection to live WalkSpeed",
		},
	},
	{
		Version = "v1.11.0 (Atlas Clean — UX Polish, Probe #13 & Boot-Sim CI)",
		Changes = {
			"Wired options.Bee slot validation in library/elements/switch.luau (prevents enabling Hive automation without a valid 5x10 slot)",
			"Upgraded Planters Print Timers to show both active planters and Monthly Swirled/Caustic Wax readiness + added throttled Console reason logs when planters sit idle",
			"Tracked session Total Sprouts in 13.sprouts.luau and surfaced it in periodic Discord Webhook status embeds",
			"Added BSS Self-Test Probe #13 (Live Schema Contracts: ServerOfferReward, Supreme Star Amulet Generator, StickerStack, RBCUpgrades) and integrated full dist/script.luau live-boot simulation into tests/run_tests.py",
		},
	},
	{
		Version = "v1.10.0 (Atlas Clean — End-to-End Gameplay Depth)",
		Changes = {
			"Completed Quests priority dispatcher (20.quests.luau + features/quests.luau): executes Craft (idle Blender via BlenderCommand), Mob, Toy, Memory Match, Wind Shrine Donate, and Rage token quests + fixed quest_feed_bees gating",
			"Enforced Gather Interrupt Whitelist (toys_interrupt / toys_int_wl) in core/manager.luau and RBC-only Booster & Sticker Stacker suppression (rbc_booster_srbc / rbc_stacker_rbc) in 25.toys.luau",
			"Wired Star Saw combat usage (starsaw / starsaw_wl) in 18.combat.luau, raycast Festive Gift pickup during hive convert (1.convert.luau), and post-activation loot token sweep for drop toys",
			"Hardened Puffshrooms with boss-field safety (skips live Stump Snail / Coconut Crab / Mondo Chick) + PuffshroomSporeThrow landing tracking, and added Windy Bee hidden cloud wakeup",
		},
	},
	{
		Version = "v1.9.0 (Atlas Clean — Live-BSS Schema Overhaul)",
		Changes = {
			"Fixed Honeycomb cell schema (utils/hive_cells.luau): reads real BSS x{col}.y{row} keys, cell.Type, cell.Traits ('Gifted'/'Radioactive'), cell.Mutas, and exact BeeStats.LevelBondReqs (1..25) across Hive automation, 5x10 Slot Picker, Hive Honey calculator, and Quests",
			"Fixed Amulet parser (features/amulets.luau): parses real BSS StatModifier objects (PollenBonus Color/Zone/Tag, BaseProductionRate, BeeAbilityRate, CriticalChance, PollenConversion) and PlayerAbility passives + ModsDescription text fallback",
			"Fixed Supreme Star Amulet roller (tasks/main/24.star_amulet.luau): triggers workspace.Toys['Supreme Star Amulet Generator'] via ToyEvent and intercepts YesNoPromptPopUp for 500B Double Passive confirmation",
			"Fixed StickerFile bit-packed inventory (StickerStack.GetDonatableStickerFiles + StickerFile.FromData) and BeequipFile discard payload (T/Q/W/IDs, Storage+Inbox, Permanent protection, BeequipIDs)",
			"Fixed RBC live drafting (listeners/events/rbc.luau + features/rbc.luau + 12.rbc.luau): captures live RoboBear{Bee,Upgrade,Quest}Select events, resolves {col,row} bee coordinates, reads cache.Eggs.Cog, skips 'None' upgrade slots, scores real Tasks + Reward, and populated all 69 real BSS RBCUpgrades",
		},
	},
	{
		Version = "v1.8.1 (Atlas Clean — Live BSS Hotfix)",
		Changes = {
			"Fixed live Amulet listener in features/amulets.luau to hook BSS's actual Events.ServerOfferReward remote (array payload with Category=='Amulet') and auto-close RewardsPopUp after ClientAcceptAmulet / ClientRejectAmulet",
			"Verified full end-to-end production bundle boot simulation against all 205 real BSS ReplicatedStorage.Events remotes with 0 init warnings",
		},
	},
	{
		Version = "v1.8.0 (Atlas Clean — Milestone D: 100% Controls)",
		Changes = {
			"Reached 556/556 (100.0%) production controls wired across all 10 tabs (Home, Farming, Combat, Quests, Planters, Toys, RBC, Webhook, Settings, Config)",
			"RBC Tab 52/52 (100%): full Robo Bear Challenge engine (Blue/Red/White presets, Bee/Quest/Upgrade drafting & rerolls, Drive & Robo Pass auto-buy, round mask/tool/booster/stacker/materials/precision/gold-cog execution, quit/pause round thresholds, Cog Amulet evaluator + modals)",
			"Webhook Tab 22/22 (100%): added opt-in Dashboard telemetry sync (secret-redacted Bearer key in _secrets.json, 3-failure offline circuit breaker)",
			"Added BSS Self-Test Probe #12 verifying extended BSS modules (Badges, RewardsPopUp, WindShrine, NectarCondenser, HoneycombTools, CyclingShopTools, RoboBearGui, LocalPuffshrooms)",
		},
	},
	{
		Version = "v1.7.0 (Atlas Clean — Milestone C)",
		Changes = {
			"Toys Tab 99/99 (100%): wired Gather Interrupt whitelist, Field Dice/Glitter Boosters, Gummy Beacon, Wind Shrine donations + Winds farming, Sticker Stacker/Discard/Printer, Nectar Condenser (12h guard)",
			"Added Dapper Bear Shop auto-buy, Beequip auto-delete (Confirm-guarded + isolated in _secrets.json), Real Potential & Wax Predictor overlays, and Star Amulet auto-roller",
			"Added full Hive Automation (5x10 slot picker modal, Gifted Basic Bee, Auto Royal Jelly, Auto Mutations + modal, Auto Level Up Hive) with populated 46-bee catalogs & destructive Confirm guards",
			"Added Auto Progression route engine (default Blue route, JSON import/export/reset, live next-slot/next-item/requirements labels)",
		},
	},
	{
		Version = "v1.6.0 (Atlas Clean — Milestone B)",
		Changes = {
			"Combat 57/57 (100%): added unified Amulet Evaluator & Filter Modal (King Beetle, Shell, Ant — reusable for Star/Cog) calling ClientAcceptAmulet / ClientRejectAmulet",
			"Added Vicious Bee Hunter (daily/gifted/ignore-daily/level bounds + night spike scan), Windy Bee Hunter (level bounds/degrade cap/max daily kills + Cloud Vial Wind Shrine donor)",
			"Added Ant Challenge runner (auto Ant Pass buy, Ant Field kiting, Stingers/Star Saw whitelists), Wait/Farm Baby Love pre-boss helper, Mondo Chick loot sweep, Snowbear & Robo Party combat",
		},
	},
	{
		Version = "v1.5.0 (Atlas Clean — Milestone A)",
		Changes = {
			"Re-connected 5 tree-shaken BSS listener hooks (duped, marks, rbc_mobs, alerts, passives) — Settings 37/37 (100%): Hide Duped Tokens, Hide Marks, Hide Bees",
			"Farming 91/91 (100%): added Field Badges runner & Auto Claim Badges (BadgeEvent), Puffshrooms hunter (rarity/level/timer/priority/100x blessing maintain), Priority Tokens modal + routing, Precise Mark stand, Honey Wreath Honey Mask swap, and fixed duped_tokens_wl name lookup",
			"Planters 129/129 (100%): added Manual/Nectar Farm In Field, Field Degradation tracking, Blue/Red/White Nectar presets, Monthly Swirled/Caustic Wax Rewards scheduler + modal",
			"Quests 48/48 (100%): added Quest Bear Priority modal & sorting, Quest Allowed Planters bridge into Planters, and safe Feed/Level/Treat-Shop/RJ/Tool/Share priority execution",
		},
	},
	{
		Version = "v1.4.3 (Atlas Clean)",
		Changes = {
			"Added automatic ReplicatedStorage.HiveView anti-cheat detection (Remotes.IsHiveViewActive) with startup Console warning and toast if Tween/WalkSpeed is enabled on a HiveView BSS server",
			"Added Self-Test Probe #11 (HiveView Anti-Cheat) in Settings -> Run BSS Self-Test",
			"Added double-click Confirm guardrails (4s window) to Enable Tween Movement, Tween In-Field (Tokens), Tween To Selected Field, and Custom WalkSpeed (disabling remains 1-click)",
		},
	},
	{
		Version = "v1.4.2 (Atlas Clean)",
		Changes = {
			"Made all Movement controls always visible in Settings -> Movement (no hidden ShowIf sliders): Enable Tween Movement, Tween In-Field (Tokens), Tween Speed slider, 1-click Tween To Selected Field button, Custom WalkSpeed, and WalkSpeed slider",
			"Wired in-field token & flower tweening (tween_farm in FarmParticle with safe ground-Y preservation for flat flower targets) and fixed movetofield floor clearance (+3.5 studs Y when tweening)",
			"Added immediate notification feedback on Tween Movement toggle and 1-click Tween To Selected Field execution",
			"Included UI & config reliability fixes: secret redaction in Search, Search by section/ID, target-bound Confirm prompts, damaged _secrets.json preservation, widget cleanup, and empty dropdown warnings",
		},
	},
	{
		Version = "v1.4.1 (Atlas Clean)",
		Changes = {
			"Fixed Auto Night Memory Match bug: verifies nighttime via BSS workspace.Platforms.NightPlatforms (moon steps CanCollide) with Lighting.ClockTime fallback before attempting the moon obby",
			"Added Use Tween Movement + Tween Speed (20-150 studs/s) in Settings -> Movement (covers Move, movetofield, and sprouts via smooth linear CFrame tween with auto-noclip, velocity zeroing, and instant cancel/collision restore)",
			"Added Custom WalkSpeed + WalkSpeed slider (16-120) in Settings -> Movement (Heartbeat-enforced against BSS speed ticks, auto-restores original WalkSpeed on disable or UI close)",
		},
	},
	{
		Version = "v1.4.0 (Atlas Clean)",
		Changes = {
			"Added 1-click Run BSS Self-Test & Copy Diagnostics Report buttons in Settings (probes 10 live BSS subsystems read-only and logs PASS/WARN/FAIL to Console)",
			"Added per-task circuit breaker in tasks/init.luau: isolates and pauses any broken non-core task after 3 consecutive errors instead of stalling farming",
			"Implemented full Planters engine (Manual slots, Nectar auto-rotation, Cycles + live Planter 1-3 timers) using exact BSS PlanterTypes & PlanterModelCollect/PlayerActivesCommand bindings",
			"Implemented Quests execution & NPC auto-claim runner (reuses features/quests.luau, supports best blue/red/white fields, Gumdrops Goo, NPC claiming + Quest Done webhooks)",
			"Implemented Core Bug Run (Ladybug, Rhino Beetle, Spider, Mantis, Scorpion, Werewolf) & Boss combat runners (Tunnel Bear, King Beetle, Coconut Crab, Stump Snail, Mondo Chick + Stingers/Oil)",
			"Implemented Guiding Star task respecting guidingfieldsbl, fixed upstream convert_coconut_use bug (no longer wastes Coconuts when Use Coconuts is off), fixed sprouts_amount persistence, and completed Webhook tab 22/22 (Stickers, Beequips, Dapper Shop)",
		},
	},
	{
		Version = "v1.3.3 (Atlas Clean)",
		Changes = {
			"Bundler now performs AST-exact stripping of all Luau type annotations (type, read, index<>, typeof, ::) and lowers const -> local for universal Roblox executor compatibility",
			"Fixed Auto Toys activation: passes (Player, toyInstance) to Remotes.Button('Toys', ...), checks ButtonText color/disabled cooldown state, and fixes Sprout Summoner name",
			"Fixed upstream Convert bug: Cache().HiveBalloon instead of Cache('HiveBalloon')",
			"Fixed Discord Webhook Balloon Pollen (cache.HiveBalloon.Pollen), accurate Nectar remaining duration % via GetBuffTile, and filtered active planters",
			"Fixed Window Scale persistence across sessions (default '1') and clarified Wind Shrine server-side favor note",
			"Hardened boot path: executor_support probes APIs before loading remotes, secure_call supports getidentity/syn aliases, lazy BuffTile & guarded upvalue loaders, visible init error notifications, and boot-time BSS Compatibility Check in Console",
		},
	},
	{
		Version = "v1.3.2 (Atlas Clean)",
		Changes = {
			"Settings tab 100% wired (29/29): added Jump Shortcuts (66 A* jumplinks), Hide Flowers, Hide Textures, and Custom Window Background",
			"Implemented Auto Avoid Mobs (replaced empty --todo stub in tasks/farm/avoid/8.mobs.luau)",
			"Added live Boss Timers in Combat tab (Commando Chick, Coconut Crab, Tunnel Bear, King Beetle, Stump Snail) + instant combat toggles",
			"Implemented Auto Toys runner (Wealth Clock, Honeystorm, Sprout Summoner, Meteor Shower, 9 Dispensers, 3 Field Boosters, 7 Beesmas toys, 5 Memory Match boards) + Gingerbread/Wind Shrine/Star Amulet/Hive Honey helpers",
			"Enriched Discord Webhooks with Balloon Pollen, Nectars, Planters, Items, Digital Bee Drives, Recent Console logs, and Quest Done notifications",
			"Fixed Memory Match bugs (infinite hang when all tiles revealed/blacklisted, and face-down pair double-click bug)",
			"Fixed convert NaN bag percentage on zero capacity, non-blocking respawn waits, and removed 0-byte dead stubs & rbc_mobs.luau.luau typo",
		},
	},
	{
		Version = "v1.3.1 (Atlas Clean)",
		Changes = {
			"100% open-source auditable build — zero Luraph binary blobs",
			"Fixed secret leak: Webhook URLs, Dashboard API key, and discard lists excluded from Config.Export/Import and isolated in atlas/_secrets.json",
			"Hardened WebSocket relay: opt-in default, iterative backoff reconnect, strict Discord HTTPS webhook validation, PNG header + randomized GUID multipart boundary",
			"Wired Discord Webhook tab (periodic status embeds, test button, dashboard link copy) and disconnect alert + Auto Rejoin",
			"Wired UI QoL controls: Window Scale, Mobile Toggle + Start Minimized, Hide 3D Rendering, Hide BSS UI, Hide Other Players (all auto-restored on close)",
			"Fixed dead Copy Discord button, duplicate duped_tokens_open binding, sticky _G.loading guard, unsafe executor probe crashes, and death-wait hang",
		},
	},
	{
		Version = "v1.3.0 (Upstream Chris12089/atlasbss)",
		Changes = {
			"Initial open-source rewrite release under AGPL-3.0-only",
		},
	},
}
end

__ATLAS_MODS["@s/ui_modals/schema/duped_tokens"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local Tokens = __ATLAS_REQUIRE("@s/utils/constants/duped_tokens")

local names = {}
for _, token in Tokens do
	table.insert(names, token.Name)
end

return UI.Tab("Duped Tokens", "", {
	UI.Folder("Duped Tokens", {
		UI.Dropdown("Allowed Duped Tokens", "duped_tokens_wl", names, {
			Inspire = true,
			Scratch = true,
			["Festive Mark"] = true,
		}, {
			Multiple = true,
		}),
	}),
})
end

__ATLAS_MODS["@s/ui_modals/schema/hive"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")

-- Verified against ReplicatedStorage/BeeStats/BeeMutations/init.luau
local MUTATION_TYPES = {
	"ConvRateMul",
	"ConvRateAdd",
	"AttackMul",
	"AttackAdd",
	"GatherMul",
	"GatherAdd",
	"Energy",
	"InstantConversion",
	"AbilityRate",
}

return UI.Tab("Hive Config", "", {
	UI.Folder("Hive Slot & Mutations", {
		UI.Slider("Selected Hive Column", "hive_slot_col", 1, 5, 1),
		UI.Slider("Selected Hive Row", "hive_slot_row", 1, 10, 1),
		UI.Dropdown("Wanted Mutation Types", "hive_mutations_types", MUTATION_TYPES, {
			AbilityRate = true,
			AttackMul = true,
			ConvRateMul = true,
			GatherMul = true,
		}, { Multiple = true }),
		UI.Slider("Minimum Mutation Value", "hive_mutations_min_val", 0, 100, 10),
	}),
})
end

__ATLAS_MODS["@s/ui_modals/schema/materials"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local Materials = __ATLAS_REQUIRE("@s/features/materials")

local passives = {
	{ Suffix = "pop", Name = "Pop Star" },
	{ Suffix = "scorch", Name = "Scorching Star" },
	{ Suffix = "gummy", Name = "Gummy Star" },
}

local folders = {}

for _, material in Materials.List do
	local name = material.Name
	local prefix = Materials.ConfigPrefix(name)
	local unit = if material.Seconds then "secs" else "mins"

	local controls = {
		UI.Switch(name, prefix, false),
		UI.Slider(`Interval ({unit})`, prefix .. "_interval", material.Seconds or 1, 60, material.DefaultInterval, {
			Scale = true,
		}),
		UI.Switch("Use After Interval", prefix .. "_after_interval", false),
	}

	if name == "Stinger" then
		-- stylua: ignore
		table.insert(controls, UI.Switch("Auto Star Saw", prefix .. "_star_saw", false, {
			Tooltip = "Uses stingers when you have Star Saw and another SSA passive active.",
		}))
	else
		for _, passive in passives do
			table.insert(controls, UI.Switch("Use When " .. passive.Name, `{prefix}_{passive.Suffix}`, false))
		end
	end

	table.insert(folders, UI.Folder(name, controls))
end

return UI.Tab("Materials", "", folders)
end

__ATLAS_MODS["@s/ui_modals/schema/memory_match"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local GameTypes = __ATLAS_REQUIRE("@s/remotes").MemoryMatchGameTypes

local folders = {}

for name, data in GameTypes do
	local folder = UI.Folder(name, {
		UI.Dropdown("Blacklisted Items", `memorymatch_bl_{name}`, {}, nil, {
			Multiple = true,
			Width = 250,
		}),
	})

	table.insert(folders, folder)
end

return UI.Tab("Memory Match Items Blacklist", "", folders)
end

__ATLAS_MODS["@s/ui_modals/schema/planters_rewards"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")

local REWARD_OPTIONS = {
	"Swirled Wax (Red Clay - Rose)",
	"Swirled Wax (Blue Clay - Pine Tree)",
	"Swirled Wax (Candy - Strawberry)",
	"Swirled Wax (Pesticide - Spider)",
	"Swirled Wax (Tacky - Sunflower)",
	"Swirled Wax (Petal - Pumpkin)",
	"Swirled Wax (Heat-Treated - Pepper)",
	"Swirled Wax (Hydroponic - Pine Tree)",
	"Swirled Wax (Plastic - Mountain Top)",
	"Caustic Wax (Red Clay - Pepper)",
	"Caustic Wax (Blue Clay - Blue Flower)",
	"Caustic Wax (Candy - Coconut)",
	"Caustic Wax (Pesticide - Bamboo)",
	"Caustic Wax (Tacky - Dandelion)",
	"Caustic Wax (Petal - Pineapple)",
	"Caustic Wax (Heat-Treated - Rose)",
	"Caustic Wax (Hydroponic - Stump)",
	"Caustic Wax (Plastic - Clover)",
}

local defaults = {}
for _, name in REWARD_OPTIONS do
	defaults[name] = true
end

return UI.Tab("Planter Monthly Rewards", "", {
	UI.Folder("Monthly Wax Targets", {
		UI.Dropdown("Enabled Monthly Rewards", "planters_rewards_targets", REWARD_OPTIONS, defaults, {
			Multiple = true,
		}),
	}),
})
end

__ATLAS_MODS["@s/ui_modals/schema/priority_tokens"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local PriorityTokens = __ATLAS_REQUIRE("@s/utils/constants/priority_tokens")

local names = {}
local default_autofarm = {}
local default_loot = {}

for _, entry in PriorityTokens do
	table.insert(names, entry.Name)
	if entry.DefaultAutoFarm then
		default_autofarm[entry.Name] = true
	end
	if entry.DefaultLoot then
		default_loot[entry.Name] = true
	end
end

return UI.Tab("Priority Tokens", "", {
	UI.Folder("Priority Tokens", {
		UI.Dropdown("AutoFarm Priority Tokens", "priority_autofarm_tokens", names, default_autofarm, {
			Multiple = true,
		}),
		UI.Dropdown("Loot Priority Tokens", "priority_loot_tokens", names, default_loot, {
			Multiple = true,
		}),
	}),
})
end

__ATLAS_MODS["@s/ui_modals/schema/rbc"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local Bees = __ATLAS_REQUIRE("@s/utils/constants/bees")

-- All 69 real BSS Robo Bear Challenge upgrades verified against ReplicatedStorage/RBCUpgrades.luau
local RBC_UPGRADE_CATALOG = {
	"APM",
	"Bandwidth",
	"Base-15",
	"Blue Screen",
	"Bluetooth",
	"Botnet",
	"Bruteforce",
	"Client-Side",
	"Codec",
	"Commit",
	"Corrupt",
	"Credit",
	"Crypto",
	"Defragment",
	"Demarcate",
	"Dynamo",
	"Equalize",
	"Expansion",
	"F5",
	"FOV",
	"Fission",
	"Fluid Simulation",
	"Furnace",
	"GPU",
	"HDD",
	"Homepage",
	"Inject",
	"Invert",
	"Iterate",
	"Malware",
	"Multithread",
	"NFT",
	"Network",
	"Normalize",
	"Nullify",
	"Optimize",
	"Outsource",
	"Overclock",
	"Overfit: Blue",
	"Overfit: Red",
	"Overfit: White",
	"Pop-Up",
	"Proxy",
	"Pseudo-RNG",
	"RAM",
	"RGB",
	"Reboot",
	"Refactor",
	"Respec: Blue",
	"Respec: Red",
	"Respec: White",
	"Router",
	"SSD: Blue",
	"SSD: Red",
	"SSD: White",
	"Saturate",
	"Sharpen",
	"Stack Overflow",
	"Subscribe",
	"Synchronize",
	"The Cloud",
	"Torrent",
	"Trojan",
	"VPN",
	"Virtual Pet",
	"Virus",
	"White Noise",
	"Wifi",
	"beeBay",
}

local RBC_MATERIALS = {
	"Blue Extract",
	"Red Extract",
	"Enzymes",
	"Oil",
	"Glue",
	"Tropical Drink",
	"Purple Potion",
	"Super Smoothie",
	"Stinger",
	"Cloud Vial",
	"Gumdrops",
	"Jelly Beans",
}

return UI.Tab("RBC Config", "", {
	UI.Folder("RBC Modals", {
		UI.Dropdown("RBC Priority Bees", "rbc_bee_priority", Bees.AllNames, {
			Digital = true,
			Precise = true,
			Spicy = true,
			Buoyant = true,
			Tadpole = true,
			Vector = true,
			Fuzzy = true,
			Music = true,
			Baby = true,
		}, { Multiple = true }),
		UI.Dropdown("RBC Custom Upgrades", "rbc_custom_upgrades", RBC_UPGRADE_CATALOG, {
			Botnet = true,
			Credit = true,
			Crypto = true,
			Overclock = true,
			Iterate = true,
		}, { Multiple = true }),
		UI.Dropdown("RBC Materials", "rbc_materials_list", RBC_MATERIALS, {}, { Multiple = true }),
	}),
})
end

__ATLAS_MODS["@s/ui_modals/schema/smiley"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local Smiley = __ATLAS_REQUIRE("@s/utils/constants/smiley")

local folders = {}
local prefix = "smiley_"

for _, condition in Smiley do
	local title = condition.title
	local value = condition.value

	local controls = {
		UI.Switch(title, prefix .. value, false),
	}

	if value ~= "love" and value ~= "morph" then
		local min = if value == "scorching" then 1 else 0
		local max = if value == "scorching" then 250 else 10
		local default = if value == "scorching" then 100 else 2

		-- stylua: ignore
		table.insert(controls, UI.Slider("Minimum", prefix .. value .. "_min", min, max, default, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = prefix .. value }
		}))
	end

	table.insert(folders, UI.Folder(title, controls))
end

return UI.Tab("Smiley Conditions", "", folders)
end

__ATLAS_MODS["@s/ui_modals/schema/stickers"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")

return UI.Tab("Stickers", "", {
	UI.Folder("Stickers", {
		UI.Dropdown("Stacker Stickers", "stacker_stickers", {}, nil, { Multiple = true }),
		UI.Dropdown("Discard Stickers", "discard_stickers", {}, nil, { Multiple = true }),
	}),
})
end

__ATLAS_MODS["@s/ui_modals/smiley"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local Folders = __ATLAS_REQUIRE("@s/ui_modals/schema/smiley").Children

local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateSlider = __ATLAS_REQUIRE("@s/library/elements/slider")
local CreateSwitch = __ATLAS_REQUIRE("@s/library/elements/switch")
local CreateLabel = __ATLAS_REQUIRE("@s/library/elements/label")

local ShowIf = __ATLAS_REQUIRE("@s/library/show_if")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local AddListLayout = Utils.AddListLayout

local GAP = 4
local modal_instance

local function set_value(id, value, silent)
	Config.Set(id, value, silent)
end

return function(library)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	local modal = CreateModal(library.Screen, library.Main, "Smiley Conditions")
	modal_instance = modal.Instance

	local box = modal.Box
	box.TextBox:Destroy()

	for i, folder in Folders do
		local children = folder.Children

		if not children or #children == 0 then
			continue
		end

		local group = Instance.new("Frame")
		group.AutomaticSize = Enum.AutomaticSize.Y
		group.BackgroundTransparency = 1
		group.Size = UDim2.new(1, -20, 0, 0)
		AddListLayout(group, GAP)
		group.Parent = box

		if i == 1 then
			local label = CreateLabel(group, "Will always collect if smiley expires in less than 6 seconds")
			label.AutomaticSize = Enum.AutomaticSize.Y
			label.TextWrapped = true
		end

		for _, item in children do
			local kind = item.Kind

			if kind == "switch" or kind == "slider" then
				local id = item.ID
				local saved = Config.Values[id]
				local instance

				if kind == "switch" then
					instance = CreateSwitch(group, item.Title, id, saved == true, set_value, item.Options)
					--todo add icons
				elseif kind == "slider" then
					-- stylua: ignore start
					local initial = if type(saved) == "number" then saved else item.Default or item.Min
					instance = CreateSlider(group, item.Title, id, item.Min, item.Max, initial, set_value, item.Options)
				end

				instance.Size = UDim2.new(1, 0, 0, 20)
			end
		end

		local apply_pending
		local refresh_pending = false

		local function refresh_group()
			if refresh_pending then
				return
			end

			refresh_pending = true
			task.defer(function()
				refresh_pending = false

				if group.Parent then
					apply_pending(true)
				end
			end)
		end

		apply_pending = ShowIf.Track(group, refresh_group).ApplyPending
	end

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
	end)
end
end

__ATLAS_MODS["@s/ui_modals/stickers"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local Config = __ATLAS_REQUIRE("@s/core/config")
local StickerTypes = __ATLAS_REQUIRE("@s/remotes").StickerTypes

local Utils = __ATLAS_REQUIRE("@s/library/utils")
local CreateModal = __ATLAS_REQUIRE("@s/library/elements/modal")
local CreateDropdown = __ATLAS_REQUIRE("@s/library/elements/dropdown")

local Services = __ATLAS_REQUIRE("@s/services")
local TextService = Services.TextService
local TweenService = Services.TweenService
local GuiService = Services.GuiService

local CELL_GAP = 4
local ICON_SIZE = UDim2.fromScale(1, 1)
local HOVER_SIZE = UDim2.fromScale(1.3, 1.3)
local next_filter_id = 0











return function(library, mode)
	local stacker = mode == "stacker"
	local id = if stacker then "stacker_stickers" else "discard_stickers"

	local screen = library.Screen
	local modal = CreateModal(screen, library.Main, if stacker then "Stacker Stickers" else "Discard Stickers")

	local box = modal.Box
	local search = box.TextBox

	local names = {}
	for name, def in StickerTypes do
		if
			def.CosmeticType == "Sticker"
			and not (def.Test or def.System or def.HiddenFromIndex)
			and not string.find(name, "Star Sign", 1, true)
			and (not stacker or def.StackBuffDesc)
		then
			table.insert(names, name)
		end
	end

	table.sort(names, function(a, b)
		local first = StickerTypes[a].SortID or math.huge
		local second = StickerTypes[b].SortID or math.huge
		return if first == second then a < b else first < second
	end)

	local grid = Instance.new("Frame")
	grid.AutomaticSize = Enum.AutomaticSize.XY
	grid.BackgroundTransparency = 1
	grid.LayoutOrder = 2
	grid.Parent = box

	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(52, 52)
	layout.CellPadding = UDim2.fromOffset(4, 4)
	layout.FillDirectionMaxCells = 20
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	local tooltip = Instance.new("TextLabel")
	tooltip.BackgroundColor3 = Color3.fromRGB(1, 1, 1)
	tooltip.BackgroundTransparency = 0.3
	tooltip.BorderSizePixel = 0
	tooltip.Font = Enum.Font.Highway
	tooltip.TextColor3 = Color3.new(1, 1, 1)
	tooltip.TextSize = 20
	tooltip.TextWrapped = true
	tooltip.Visible = false
	tooltip.ZIndex = 10
	Utils.AddCorner(tooltip, 4)
	Utils.AddPadding(tooltip, { Left = 5, Right = 5, Top = 3, Bottom = 3 })
	tooltip.Parent = screen

	local function hide_tooltip(tile)
		TweenService:Create(tile.Icon, Utils.Tween10, { Size = ICON_SIZE }):Play()
		tooltip.Visible = false
	end

	local function show_tooltip(tile)
		TweenService:Create(tile.Icon, Utils.Tween16, {
			Size = HOVER_SIZE,
		}):Play()

		local text = if tile.Buff then `{tile.Name}\n{tile.Buff}` else tile.Name
		local size = TextService:GetTextSize(text, tooltip.TextSize, tooltip.Font, Vector2.new(500, 200))
		tooltip.Size = UDim2.fromOffset(size.X + 10, size.Y + 6)

		local button = tile.Button
		local inset = GuiService:GetGuiInset()
		local position = button.AbsolutePosition + inset

		tooltip.Position = UDim2.fromOffset(
			position.X + button.AbsoluteSize.X / 2 - tooltip.Size.X.Offset / 2,
			position.Y - tooltip.Size.Y.Offset - CELL_GAP
		)

		tooltip.Text = text
		tooltip.Visible = true
	end

	local tiles = {}
	local filter = "All"

	local function update()
		local enabled = Config.Values[id]
		assert(type(enabled) == "table")

		local query = string.lower(search.Text)

		for _, tile in tiles do
			local checked = enabled[tile.Name] == true
			local matches = string.find(tile.SearchName, query, 1, true) ~= nil

			local visible = matches
				and (filter == "All" or filter == "Enabled" and checked or filter == "Disabled" and not checked)

			tile.Check.Visible = checked
			tile.Button.Visible = visible
		end
	end

	next_filter_id += 1
	local filter_id = `sticker_modal_filter_{next_filter_id}`

	CreateDropdown(box, "Filter", filter_id, { "All", "Enabled", "Disabled" }, filter, function(_, value)
		if type(value) == "string" then
			filter = value
			box.CanvasPosition = Vector2.zero
			update()
		end
	end, { Width = 150 })

	for name, data in StickerTypes do
		if
			data.CosmeticType ~= "Sticker"
			or data.Test
			or data.System
			or data.HiddenFromIndex
			or string.find(name, "Star Sign", 1, true)
		then
			continue
		end

		local button = Instance.new("ImageButton")
		button.BackgroundTransparency = 1
		button.LayoutOrder = data.SortID

		local icon = Instance.new("ImageLabel")
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.BackgroundTransparency = 1
		icon.Image = data.Image
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = ICON_SIZE
		icon.Parent = button

		local check = Instance.new("TextLabel")
		check.AnchorPoint = Vector2.new(1, 1)
		check.BackgroundTransparency = 1
		check.TextScaled = true
		check.Text = "✅"
		check.Position = UDim2.fromScale(1, 1)
		check.Size = UDim2.fromScale(0.3, 0.3)
		check.Parent = button
		check.ZIndex = 2

		local tile = {
			Button = button,
			Icon = icon,
			Check = check,

			Name = name,
			SearchName = string.lower(name),
			Buff = data.StackBuffDesc,
		}

		tiles[name] = tile
		button.Parent = grid

		button.MouseEnter:Connect(function()
			show_tooltip(tile)
		end)

		button.MouseLeave:Connect(function()
			hide_tooltip(tile)
		end)

		button.Activated:Connect(function()
			local enabled = Config.Values[id]
			assert(type(enabled) == "table")

			local value = table.clone(enabled)
			value[name] = not value[name] or nil
			Config.Set(id, value)
		end)
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		box.CanvasPosition = Vector2.zero
		update()
	end)

	local unsubscribe = Config.Subscribe(id, update)
	update()

	modal.Instance.Destroying:Once(function()
		unsubscribe()
		tooltip:Destroy()
	end)

	return modal.Instance
end
end

__ATLAS_MODS["@s/ui_schema"] = function()
return {
	__ATLAS_REQUIRE("@s/ui_schema/1.home"),
	__ATLAS_REQUIRE("@s/ui_schema/2.farming"),
	__ATLAS_REQUIRE("@s/ui_schema/3.combat"),
	__ATLAS_REQUIRE("@s/ui_schema/4.quests"),
	__ATLAS_REQUIRE("@s/ui_schema/5.planters"),
	__ATLAS_REQUIRE("@s/ui_schema/6.toys"),
	__ATLAS_REQUIRE("@s/ui_schema/7.rbc"),
	__ATLAS_REQUIRE("@s/ui_schema/8.webhook"),
	__ATLAS_REQUIRE("@s/ui_schema/9.settings"),
	__ATLAS_REQUIRE("@s/ui_schema/10.config"),
	_G.dev and __ATLAS_REQUIRE("@s/ui_schema/11.dev") or nil,
}
end

__ATLAS_MODS["@s/ui_schema/1.home"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")

return UI.Tab("Home", "rbxassetid://10723415903", {
	UI.Folder("Home", {
		UI.Label("Uptime: 00:00:00", "uptime"),
		UI.Label("Server Uptime: 00:00:00", "server_uptime"),
		UI.Label("Session Honey: 0?", "session_honey"),
		UI.Label("Honey Per Hour: 0?", "honey_per_hour"),
		UI.Button("Reset stats", "reset_stats"),
	}, { Enabled = true }),

	UI.Folder("Credits", {
		UI.Label("Upstream Atlas BSS by chris12089"),
		UI.Label("Dashboard by rosegoldisntgay"),
		UI.Label("Clean fork: github.com/Realwaan/atlasbss-clean"),
		UI.Button("Copy Discord", "discord_copy"),
	}, { Right = true, Enabled_D = true }),
})
end

__ATLAS_MODS["@s/ui_schema/10.config"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local State = __ATLAS_REQUIRE("@s/state")

local Autoload = __ATLAS_REQUIRE("@s/utils/autoload")
local Utils = __ATLAS_REQUIRE("@s/utils/config")

return UI.Tab("Config", "rbxassetid://10747372167", {
	UI.Folder("Config", {
		UI.Label("Loaded config: ?", "config_loaded"),
		UI.Dropdown("Select config", "config_select", nil, nil, { Values = Utils.ListConfigs }),
		UI.Button("Load config", "config_load"),
		UI.Button("Duplicate config", "config_duplicate"),
		UI.Button("Save to config", "config_save", {
			Confirm = function()
				return `Press again to save to {State.SelectedConfig}`
			end,
		}),
		UI.Button("Delete config", "config_delete", {
			Confirm = function()
				return `Press again to delete {State.SelectedConfig}`
			end,
		}),
	}, { Enabled = true }),

	UI.Folder("Create & Rename", {
		UI.TextBox("Create new config", "config_create", nil, { Clear = true }),
		UI.TextBox("Rename selected config", "config_rename", nil, { Clear = true }),
	}, { Enabled = true }),

	UI.Folder("Autoload", {
		UI.Label("Autoload profile: ?", "profile_current"),
		UI.Dropdown("Select profile", "profile_select", nil, nil, { Values = Autoload.GetMap }),
		UI.TextBox("Add profile", "profile_add", nil, { Clear = true }),
		UI.Button("Set config for profile", "profile_set"),
		UI.Button("Delete profile", "profile_delete", {
			Confirm = function()
				return `Press again to delete {State.SelectedProfile.Username}`
			end,
		}),
	}, { Right = true, Enabled_D = true }),

	UI.Folder("Import & Export", {
		UI.Label("Not saved/imported:"),
		UI.Label("- Webhook URL, Dashboard API key"),
		UI.Label("- Sticker discard and bq discard"),
		UI.Button("Export config to clipboard", "config_export"),
		UI.Label("This will replace your loaded config"),
		UI.TextBox("Import config", "config_import", nil, { Clear = true }),
	}, { Right = true, Enabled_D = true }),
})
end

__ATLAS_MODS["@s/ui_schema/11.dev"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")

local function waypoint_options(folder_name)
	local names = {}
	local folder = workspace:FindFirstChild(folder_name)

	if folder then
		for _, child in folder:GetChildren() do
			table.insert(names, child.Name)
		end
	end

	table.sort(names)
	return names
end

return UI.Tab("Dev", "rbxassetid://10709807111", {
	UI.Folder("Development", {
		UI.Switch("Draw Pathfinding Routes", "dev_draw_paths", false),
		UI.Button("Open Roblox Console", "dev_open_console"),
		UI.Button("Rejoin Server", "dev_rejoin"),
		UI.Button("Copy Pos", "dev_copy_pos"),

		UI.Space(),
		UI.Label("External Tools:"),
		UI.Button("Open Mesh Editor", "dev_open_mesh_editor"),
		UI.Button("Open Remote Spy", "dev_open_remote_spy"),
		UI.Button("Open Dex", "dev_open_dex"),
	}, { Enabled = true }),
	UI.Folder("Waypoints", {
		UI.Dropdown("Fields", "waypoint_fields", waypoint_options("FlowerZones"), nil, { Clear = true }),
		UI.Dropdown("NPCs", "waypoint_npcs", waypoint_options("NPCs"), nil, { Clear = true }),
		UI.Dropdown("Shops", "waypoint_shops", waypoint_options("Shops"), nil, { Clear = true }),
		UI.Dropdown("Toys", "waypoint_toys", waypoint_options("Toys"), nil, { Clear = true }),
	}, { Right = true, Enabled_D = true }),
})
end

__ATLAS_MODS["@s/ui_schema/2.farming"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local Field = __ATLAS_REQUIRE("@s/movement/field")
local IsBeesmas = __ATLAS_REQUIRE("@s/remotes").IsBeesmas
local Services = __ATLAS_REQUIRE("@s/services")

local function get_follow_players()
	local list = {}
	local players = Services.Players
	local me = Services.LocalPlayer
	if players and type(players.GetPlayers) == "function" then
		for _, p in players:GetPlayers() do
			if p ~= me and type(p.Name) == "string" and p.Name ~= "" then
				table.insert(list, p.Name)
			end
		end
		table.sort(list)
	end
	return list
end

return UI.Tab("Farming", "rbxassetid://10723407389", {
	UI.NavBar("Features", {
		UI.Folder("Farming", {
			UI.Dropdown("Field", "field", nil, "Dandelion Field", {
				Field = true,
				Values = Field.List,
			}),
			UI.Switch("Autofarm", "autofarm", false),
		}, { Enabled = true }),

		UI.Folder("Face Settings", {
			UI.Switch("Face Balloons During Tidal Surge", "face_balloons", false),
			UI.Switch("Face Golden Balloons During Tidal Surge", "face_gballoons", false),
			UI.Switch("Face Bubbles", "face_bubbles", false),
			UI.Switch("Face Golden Bubbles", "face_gbubbles", false),
			UI.Switch("Face Blooms", "face_blooms", false),
			UI.Switch("Face Center", "face_center", false),
			UI.Switch("Face Fires", "face_fires", false),
			UI.Switch("Refresh Flames", "face_refresh", false, { Indent = true }),
			UI.Dropdown("Face Method", "face_method", { "Shift Lock", "BodyGyro" }, "Shift Lock"),
		}, { Right = true, Enabled_D = true }),

		UI.Folder("Guiding Star Settings", {
			UI.Switch("Farm Guiding Star", "guiding", false),
			UI.Dropdown(
				"Allowed Fields",
				"guidingfieldsbl",
				Field.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true, Width = 250 }
			),
		}, { Enabled_D = true }),

		UI.Folder("Follow Player", {
			UI.Label("This will not work if both are true:"), --todo remove label and use notification when enabling
			UI.Label("- Hide other players is enabled"),
			UI.Label("- Websocket is disabled"),

			UI.Dropdown("Follow Player", "follow", nil, "None", { Start = "None", Values = get_follow_players }),
			UI.Dropdown(
				"Allowed Fields",
				"follow_fields_bl",
				Field.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			UI.Switch("Place Sprinkler Only", "follow_sprinkler_only", false),
		}),

		UI.Folder("Badges", {
			UI.Switch("Farm Badges", "badges", false),
			UI.Dropdown(
				"Allowed Badges",
				"badges_bl",
				Field.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			UI.Dropdown("Priority", "badges_prio", {
				"Highest Level",
				"Lowest Level",
				"Lowest Pollen Needed",
			}, "Lowest Pollen Needed"),
			UI.Switch("Auto Claim Badges", "badges_claim", false),
		}),
	}),
	UI.NavBar("Tokens", {
		UI.Folder("Tokens", {
			UI.Switch("Farm Digital Smiley", "smiley", true, { Settings = "smiley_open" }),
			UI.Switch("Farm Digital Duped Tokens", "duped_tokens", false, { Settings = "duped_tokens_open" }),

			UI.Switch("Farm Honey Tokens", "honey_tokens", false),
			UI.Button("Configure Token Priority", "priority_tokens_open"),
		}, { Enabled = true }),

		UI.Folder("Farm Settings", {
			UI.Switch("Auto Gummy Star", "gummy_star", true),

			UI.Switch("Farm Blooms", "blooms", false),
			UI.Switch("Farm Petals", "petals", true),

			UI.Switch("Farm Fuzz Bombs", "fuzzbombs", false),
			UI.Switch("Farm Leaves", "leaves", false),
			UI.Switch("Farm Marks", "marks", false),

			UI.Switch("Farm Under Clouds", "clouds", true),
			UI.Switch("Farm Under Balloons", "balloons", false),
		}, { Right = true, Enabled_D = true }),

		UI.Folder("Red", {
			UI.Switch("Auto Scorching Star (0 = no limit)", "scorching", true),
			UI.Slider("Maximum Scorching Score", "scorching_score", 0, 250, 250, {
				Indent = true,
				ShowIf = { Id = "scorching" },
			}),

			UI.Switch("Auto Line Up X-Flame (When >= 18)", "xflame", false),
			UI.Slider("Minimum Scorching Tokens To Line Up", "xflame_tokens", 0, 29, 25, {
				Indent = true,
				ShowIf = { Id = "xflame" },
			}),

			UI.Switch("Farm Fires", "flames", false),
			UI.Switch("Farm Precise", "precise", true),

			UI.Switch("Farm Precise Mark", "precise_mark", true, {
				Indent = true,
				ShowIf = { Id = "precise" },
			}),
			UI.Switch("Stand In Mark To Build Scorching Boost Tokens", "precise_mark_stand", false, {
				Indent = true,
				ShowIf = { Id = "precise" },
			}),
		}, { Enabled_D = true }),

		UI.Folder("Blue", {
			UI.Switch("Auto Pop Star", "pop_star", true),
			UI.Switch("Farm Bubbles", "bubbles", false),
		}, { Enabled_D = true }),

		UI.Folder("Coconuts & Showers", {
			UI.Switch("Farm Combo Coconuts", "combo", true),
			UI.Switch("Change Field (Alt)", "combo_field", false, { Indent = true }),
			UI.Slider("Maximum Combo Amount", "combo_amount", 1, 100, 100),
			UI.Label("Set this to 100 to always farm"),

			UI.Switch("Farm Coconuts", "coconuts", true),
			UI.Switch("Farm Showers", "showers", true),
		}, { Right = true, Enabled_D = true }),
	}),

	UI.NavBar("Convert", {
		UI.Folder("Convert Settings", {
			UI.Switch("Convert Honey", "convert_honey", true),
			UI.Slider("Convert Honey At", "convert_honey_at", 1, 100, 100, {
				Indent = true,
				ShowIf = { Id = "convert_honey" },
			}),

			UI.Switch("Wait Before Converting", "convert_wait", false),
			UI.Slider("Time To Wait (seconds)", "convert_wait_time", 1, 60, 15, {
				Indent = true,
				ShowIf = { Id = "convert_wait" },
			}),

			UI.Switch("Stand In Precise Crosshair", "convert_precise_stand", true),
			UI.Slider("Stand In Precise Crosshair At", "convert_precise_stand_at", 1, 100, 75, {
				Indent = true,
				ShowIf = { Id = "convert_precise_stand" },
			}),

			UI.Switch("Stand In Coconut To Convert", "convert_coconut_stand", false),
			UI.Slider("Stand In Coconut At", "convert_coconut_stand_at", 1, 100, 85, {
				Indent = true,
				ShowIf = { Id = "convert_coconut_stand" },
			}),
			UI.Switch("Use Coconuts", "convert_coconut_use", false, {
				Indent = true,
				ShowIf = { Id = "convert_coconut_stand" },
			}),
			UI.Slider("Use Coconut At", "convert_coconut_use_at", 1, 100, 85, {
				Indent = true,
				ShowIf = { Id = "convert_coconut_stand" },
			}),

			UI.Switch("Instant Convert", "convert_instant", false),
			UI.Dropdown("Instant Convert Type", "convert_allowed_instants", {
				"Honey Wreath",
				"Micro Converter",
				"Ticket Converters",
				"Whirligig",
			}, nil, { Multiple = true, Width = 250, ShowIf = { Id = "convert_instant" } }),

			UI.Switch("Collect Festive Blessing", "convert_festive_gift", false),
			UI.Switch("Convert Only When In Field", "convert_field", false),
			UI.Switch("Reset When Converting", "convert_reset", false),
		}, { Enabled = true }),

		UI.Folder("Balloon Settings", {
			UI.Switch("Convert Hive Balloon", "convert_balloon", false),
			UI.Slider("Convert Balloon At (blessing minutes)", "convert_balloon_at", 5, 55, 30),
			UI.Switch("Use Enzymes For Converting Balloon", "convert_enzymes", false),

			UI.Switch("Convert Balloon When Bag Full", "convert_balloon_bag", false),
			UI.Switch("Require Max Bubble Bloat", "convert_balloon_bloat", false, {
				Indent = true,
				ShowIf = { Id = "convert_balloon_bag" },
			}),

			UI.Switch("Auto Honey Mask For Balloon", "convert_honey_mask", false),
			UI.Switch("Auto Honey Mask For Honey Wreath", "convert_honey_mask_wreath", false, {
				ShowIf = { Id = IsBeesmas },
			}),

			--todo move this to settings after adding back demon mask, and add default as none with warning when enabling any auto mask
			--also move honey wreath mask to beesmas settings
			UI.Dropdown("Default Mask", "convert_default_mask", {
				"Demon Mask",
				"Diamond Mask",
				"Gummy Mask",
				"Bubble Mask",
				"Fire Mask",
			}, "Diamond Mask", { Width = 250 }),
		}, { Right = true, Enabled_D = true }),

		UI.Folder("Beesmas Settings", {
			UI.Switch("Maintain Cool Breeze When Converting", "convert_cool_breeze", false),
			UI.Switch("Use Snowflake To Convert", "convert_snowflake", false),
			UI.Slider("Use Snowflake At", "convert_snowflake_at", 1, 100, 95, {
				Indent = true,
				ShowIf = { Id = "convert_snowflake" },
			}),
		}, { Right = true, Enabled_D = true, ShowIf = { Id = IsBeesmas } }),
	}),

	UI.NavBar("Sprouts & Puffs", {
		UI.Folder("Sprout Settings", {
			UI.Switch("Farm Sprouts", "sprouts_enabled", false),
			UI.Dropdown(
				"Allowed Fields",
				"sprouts_fields_bl",
				Field.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			UI.Dropdown("Sprout Rarity", "sprouts_rarity_bl", {
				"Basic",
				"Rare",
				"Moon",
				"Gummy",
				"Epic+",
			}, nil, { Multiple = true, Blacklist = true }),

			UI.Switch("Auto Plant Sprouts", "sprouts_plant", false),
			UI.Switch("Day Only", "sprouts_plant_day", false, { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
			UI.Switch("Night Only", "sprouts_plant_night", false, { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
			UI.Switch("Collect Tokens", "sprouts_collect", true, { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
			UI.TextBox("Amount To Plant", "sprouts_amount", 1, {
				Number = true,
				Width = 178,
				Indent = true,
				ShowIf = { Id = "sprouts_plant" },
			}),
			UI.Label("Amount Left: 0?", "sprouts_left", { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
		}, { Enabled = true }),

		UI.Folder("Puffshrooms", {
			UI.Switch("Farm Puffshrooms", "puffs_enabled", false),
			UI.Switch("High Level Priority", "puffs_high_lvl_priority", false),
			UI.Switch("Maintain 100x Blessing", "puffs_maintain", false),
			UI.Slider("Minimum Level", "puffs_min_lvl", 1, 30, 1),
			UI.Slider("Maximum Level", "puffs_max_lvl", 1, 30, 15),
			UI.Slider("Minimum Time (seconds)", "puffs_min_time", 1, 60, 30),

			UI.Dropdown("Minimum Rarity", "puffs_min_rarity", {
				"Common",
				"Rare",
				"Epic",
			}, "Common"),

			UI.Dropdown(
				"Allowed Fields",
				"puffs_fields_bl",
				Field.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			UI.Dropdown(
				"Priority Fields",
				"puffs_priority_fields",
				Field.AllFields,
				nil,
				{ Field = true, Multiple = true }
			),
		}, { Right = true, Enabled_D = true }),
	}),
})
end

__ATLAS_MODS["@s/ui_schema/3.combat"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local IsBeesmas = __ATLAS_REQUIRE("@s/remotes").IsBeesmas

return UI.Tab("Combat", "rbxassetid://10734975692", {
	UI.Folder("Combat", {
		--todo demon mask pathfinding
		--[[ UI.Switch("Auto Demon Mask", "demon_mask", false, { Tooltip = "Default mask is located in convert settings" }),
		UI.Dropdown("Demon Mask Whitelist", "demon_mask_wl", {
			"Ant Challenge",
			"Coconut Crab",
			"Commando Chick",
			"King Beetle",
			"Mondo Chick",
			"Robo Party",
			"Snowbear",
			"Stick Bug",
			"Stump Snail",
			"Tunnel Bear",
		}, nil, { Multiple = true, Indent = true, ShowIf = { Id = "demon_mask" } }), ]]

		UI.Switch("Auto Stingers", "stingers", false),
		UI.Dropdown("Stingers Whitelist", "stingers_wl", {
			"Ant Challenge",
			"Coconut Crab",
			"Commando Chick",
			"King Beetle",
			"Mondo Chick",
			"Robo Party",
			"Snowbear",
			"Stick Bug",
			"Stump Snail",
			"Tunnel Bear",
		}, nil, { Multiple = true, Indent = true, ShowIf = { Id = "stingers" } }),

		UI.Switch("Auto Star Saw", "starsaw", false),
		UI.Dropdown("Star Saw Whitelist", "starsaw_wl", {
			"Ant Challenge",
			"Commando Chick",
			"Mondo Chick",
			"Robo Party",
			"Snowbear",
			"Stick Bug",
			"Stump Snail",
		}, nil, { Multiple = true, Indent = true, ShowIf = { Id = "starsaw" } }),
	}, { Enabled = true }),

	UI.Folder("Boss Timers", {
		UI.Label("Commando Chick: ?", "boss_commando"),
		UI.Label("Coconut Crab: ?", "boss_crab"),
		UI.Label("Tunnel Bear: ?", "boss_tunnel"),
		UI.Label("King Beetle: ?", "boss_kingbeetle"),
		UI.Label("Stump Snail: ?", "boss_snail"),
	}, { Right = true, Enabled_D = true }),

	UI.Folder("Bosses", {
		UI.Switch("Wait For Baby Love", "baby_love", false),
		UI.Switch("Farm Baby Love", "baby_love_farm", false, { Indent = true }),
		UI.Switch("Auto Kill Tunnel Bear", "tunnel_bear", false),
		UI.Switch("Auto Kill King Beetle", "king_beetle", false),
		UI.Switch("Auto King Beetle Amulet", "amulet_kb", false),
		UI.Switch("Auto Keep Old", "amulet_kb_old", false),
		UI.Button("Configure Amulet", "amulet_kb_open"),
	}),

	UI.Folder("Monsters", {
		UI.Switch("Auto Avoid Mobs", "avoid_mobs", true),
		UI.Switch("Auto Kill Aphid", "aphid", true),
		UI.Switch("Auto Kill Ladybug", "ladybug", false),
		UI.Switch("Auto Kill Rhino Beetle", "beetle", false),
		UI.Switch("Auto Kill Spider", "spider", false),
		UI.Switch("Auto Kill Mantis", "mantis", false),
		UI.Switch("Auto Kill Scorpion", "scorpion", false),
		UI.Switch("Auto Kill Werewolf", "werewolf", false),
	}),

	UI.Folder("Vicious Bee", {
		UI.Switch("Auto Kill Vicious Bee", "vicious", false),
		UI.Switch("Daily Reward Only", "vicious_daily", false, { Indent = true }),
		UI.Switch("Gifted Vicious Only", "vicious_gifted", false, { Indent = true }),
		UI.Switch("Ignore Daily If Gifted", "vicious_ignore", false, { Indent = true }),
		UI.Slider("Min Level", "vicious_min", 1, 12, 1),
		UI.Slider("Max Level", "vicious_max", 1, 12, 12),
	}),

	UI.Folder("Windy Bee", {
		UI.Switch("Auto Kill Windy Bee", "windy", false),
		UI.Slider("Min Level", "windy_min", 1, 25, 1),
		UI.Slider("Max Level", "windy_max", 1, 25, 25),
		UI.Switch("Stop Farming Degraded Loot", "windy_degrade", false),
		UI.Slider("Max Daily Kills", "windy_max_kills", 1, 20, 5),
		UI.Switch("Auto Donate Cloud Vials", "vials_donate", false, { Tooltip = "Auto toys also needs to be enabled" }),
		UI.Slider("Min Amount To Donate", "vials_min", 1, 10, 5),
	}, { Right = true }),

	UI.Folder("Coconut Crab", {
		UI.Switch("Auto Kill Coconut Crab", "crab", false),
		UI.Switch("Auto Oil", "crab_oil", false),
	}),

	--todo pathfinding commando chick
	--[[ UI.Folder("Commando Chick", {
		UI.Switch("Auto Kill Commando Chick", "commando", false),
		UI.Switch("Respawn When Shell", "commando_shell", true),
		UI.Switch("Help Alt", "commando_help", false),
		--todo alt whitelist
	}), ]]

	UI.Folder("Mondo Chick", {
		UI.Switch("Auto Kill Mondo Chick", "mondo", false),
		UI.Switch("Collect Mondo Chick Loot", "mondo_loot", false),
		UI.Slider("Time To Kill Mondo Chick At (minutes)", "mondo_time", 1, 15, 15),
		UI.Switch("Prepare To Kill Mondo Chick", "mondo_prep", false),
		UI.Slider("Time Before Spawning (seconds)", "mondo_prep_time", 1, 60, 20),
	}),

	UI.Folder("Stump Snail", {
		UI.Switch("Train Stump Snail", "snail", false),
		UI.Switch("Auto Shell Amulet", "amulet_snail", false),
		UI.Switch("Auto Keep Old", "amulet_snail_old", false),
		UI.Button("Configure Amulet", "amulet_snail_open"),
	}, { Right = true }),

	UI.Folder("Ant Challenge", {
		UI.Switch("Auto Ant Challenge", "ant", false),
		UI.Switch("Auto Buy Ant Pass", "ant_buy_pass", false),
		UI.Switch("Auto Ant Amulet", "amulet_ant", false),
		UI.Switch("Auto Keep Old", "amulet_ant_old", false),
		UI.Button("Configure Amulet", "amulet_ant_open"),
	}, { Right = true }),

	UI.Folder("Beesmas", {
		UI.Switch("Auto Snowbear", "snowbear", false),
		UI.Switch("Auto Robo Party", "roboparty", false),
		UI.Switch("Auto Spawn Robo Party", "roboparty_spawn", false),
		UI.Dropdown("Mobs To Kill", "roboparty_mobs_bl", {
			"Party Cogmower",
			"Party Cogturret",
			"Party Mechsquito",
			"Party Mega Mechsquito",
		}, nil, { Multiple = true, Blacklist = true }),
	}, { Right = true, ShowIf = { Id = IsBeesmas } }),
})
end

__ATLAS_MODS["@s/ui_schema/4.quests"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local Field = __ATLAS_REQUIRE("@s/movement/field")
local IsBeesmas = __ATLAS_REQUIRE("@s/remotes").IsBeesmas

return UI.Tab("Quests", "rbxassetid://10709781824", {
	UI.Folder("Quests", {
		UI.Switch("Auto Complete Quests", "quest_enabled", false),
		UI.Dropdown("Auto Claim Quests", "quest_claim", {
			"Bee Bear",
			"Black Bear",
			"Brown Bear",
			"Bucko Bee",
			"Dapper Bear",
			"Honey Bee",
			"Mother Bear",
			"Onett",
			"Panda Bear",
			"Polar Bear",
			"Riley Bee",
			"Science Bear",
			"Spirit Bear",
		}, nil, { Multiple = true }),
	}, { Enabled = true }),

	UI.Folder("Quest Settings", {
		UI.Dropdown(
			"Best Blue Field",
			"quest_best_blue_field",
			nil,
			"Auto",
			{ Field = true, Start = "Auto", Width = 250, Values = Field.ListBlue }
		),
		UI.Dropdown(
			"Best Red Field",
			"quest_best_red_field",
			nil,
			"Auto",
			{ Field = true, Start = "Auto", Width = 250, Values = Field.ListRed }
		),
		UI.Dropdown(
			"Best White Field",
			"quest_best_white_field",
			nil,
			"Auto",
			{ Field = true, Start = "Auto", Width = 250, Values = Field.ListWhite }
		),

		UI.Dropdown("Goo Method", "quest_goo_method", {
			"Passive",
			"Gumdrops",
		}, "Gumdrops"),

		UI.Switch("Do Xmas Quests", "quest_xmas", false, { ShowIf = { Id = IsBeesmas } }),
		UI.Switch("Prioritise Xmas Quests", "quest_xmas_prio", false, { ShowIf = { Id = IsBeesmas } }),
		UI.Switch("Farm Pollen", "quest_pollen", true),
		UI.Switch("Farm Goo", "quest_goo", true),
		UI.Switch("Farm Mobs", "quest_mobs", true),
		UI.Switch("Farm Ants", "quest_ants", false, { Tooltip = "This uses the settings in Combat > Ant Challenge" }),
		UI.Switch("Farm Rage Tokens", "quest_rage_tokens", true),
		UI.Switch("Farm Puffshrooms", "quest_puffs", true),
		UI.Switch("Farm Petals", "quest_petals", false),
		UI.Switch("Farm Near Blooms", "quest_near_blooms", false, { Indent = true }),
		UI.Switch("Do Duped Tokens", "quest_duped_tokens", false),
		UI.Switch("Do Wind Shrine", "quest_windshrine", false),
		UI.Switch("Do Memory Match", "quest_memory_match", true),
		UI.Switch("Share Jelly Beans", "quest_share_beans", false),
		UI.Switch("Craft Items", "quest_craft", false),
		UI.Switch("Use Items", "quest_items", false),
		UI.Switch("Use Toys", "quest_toys", false),
		UI.Switch("Use Tools", "quest_tools", false),

		UI.Switch("Plant Planters", "quest_planters", false),
		UI.Dropdown("Allowed Planters", "quest_allowed_planters", {
			"Paper Planter",
			"Plastic Planter",
			"Candy Planter",
			"Red Clay Planter",
			"Blue Clay Planter",
			"Tacky Planter",
			"Pesticide Planter",
			"Petal Planter",
			"Heat-Treated Planter",
			"Hydroponic Planter",
			"The Planter Of Plenty",
		}, nil, { Planter = true, Multiple = true, Width = 250 }),

		UI.Switch("Prioritise Bears", "quest_bear_priority", false),
		UI.Button("Configure Bear Priority", "quest_bear_priority_open"),
	}, { Right = true, Enabled_D = true }),

	UI.Folder("Main Quest Toggles", {
		UI.Switch("Auto Bee Bear", "quest_beebear", false, { ShowIf = { Id = IsBeesmas } }),
		UI.Switch("Auto Gummy Bear", "quest_gummybear", false),
		--todo pathfinding stick bug
		--UI.Switch("Auto Stick Bug", "quest_stickbug", false),
		UI.Switch("Auto Black Bear", "quest_blackbear", false),
		UI.Switch("Auto Mother Bear", "quest_motherbear", false),
		UI.Switch("Auto Panda Bear", "quest_pandabear", false),
		UI.Switch("Auto Science Bear", "quest_sciencebear", false),
		UI.Switch("Auto Dapper Bear", "quest_dapperbear", false),
		UI.Switch("Auto Onett", "quest_onett", false),
		UI.Switch("Auto Spirit Bear", "quest_spiritbear", false),
	}),

	UI.Folder("Repeatable Quest Toggles", {
		UI.Switch("Auto Black Bear", "quest_blackbear2", false),
		UI.Switch("Auto Brown Bear", "quest_brownbear", false),
		UI.Switch("Auto Bucko Bee", "quest_buckobee", false),
		UI.Switch("Auto Riley Bee", "quest_rileybee", false),
		UI.Switch("Auto Honey Bee", "quest_honeybee", false),
		UI.Switch("Auto Polar Bear", "quest_polarbear", false),
	}),

	UI.Folder("Feed Settings", {
		UI.Switch("Feed Bees", "quest_feed_bees", false),
		UI.Switch("Level Up Bees", "quest_level_bees", false),
		UI.Switch("Purchase Treats To Level Up", "quest_treats", false),
		UI.Switch("Use Royal Jelly", "quest_rj", false),

		UI.Dropdown("Allowed Bees To RJ", "quest_rj_bee_bl", {
			"BasicBee",
			"BomberBee",
			"BraveBee",
			"BumbleBee",
			"CoolBee",
			"HastyBee",
			"LookerBee",
			"RadBee",
			"RascalBee",
			"StubbornBee",
		}, nil, { Multiple = true, Blacklist = true }),
	}, { Right = true }),
})
end

__ATLAS_MODS["@s/ui_schema/5.planters"] = function()
local Types = __ATLAS_REQUIRE("@s/types")
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local Field = __ATLAS_REQUIRE("@s/movement/field")

local PLANTER_NAMES = {
	"Paper Planter",
	"Ticket Planter",
	"Sticker Planter",
	"Festive Planter",
	"Plastic Planter",
	"Candy Planter",
	"Red Clay Planter",
	"Blue Clay Planter",
	"Tacky Planter",
	"Pesticide Planter",
	"Petal Planter",
	"Heat-Treated Planter",
	"Hydroponic Planter",
	"The Planter Of Plenty",
}

local PLANTERS_WAX = {
	"Plastic Planter",
	"Candy Planter",
	"Red Clay Planter",
	"Blue Clay Planter",
	"Tacky Planter",
	"Pesticide Planter",
	"Heat-Treated Planter",
	"Hydroponic Planter",
	"Petal Planter",
}

--todo if no planters planted with more available show why it doesnt plant, like all motivating fields disabled
local PLANTERS_WITH_NONE = { "None" }
for _, name in PLANTER_NAMES do
	table.insert(PLANTERS_WITH_NONE, name)
end

local function field_dropdown(title, id, first)
	if first then
		return UI.Dropdown(title, id, nil, "Dandelion Field", { Field = true, Width = 250, Values = Field.List })
	end

	return UI.Dropdown(title, id, nil, "None", { Field = true, Start = "None", Width = 250, Values = Field.List })
end

local function manual_planter(index)
	local prefix = `planters_manual_planter{index}_`
	local children = {
		UI.Switch("Auto Harvest", prefix .. "harvest", false),
		UI.Switch("Auto Plant", prefix .. "plant", false),
	}

	if index == 1 then
		table.insert(children, UI.Switch("Farm In Field", "planters_manual_farm_field", false))
	end

	table.insert(children, UI.Switch("Don't Harvest Smoking", prefix .. "ignore_smoking", false))
	table.insert(
		children,
		UI.Dropdown("Planter", prefix .. "planter", PLANTER_NAMES, "Plastic Planter", { Planter = true, Width = 250 })
	)

	for field_index = 1, 4 do
		table.insert(
			children,
			field_dropdown(`Field {field_index}`, prefix .. "field" .. field_index, field_index == 1)
		)
	end

	table.insert(children, UI.Switch("Harvest At Percentage", prefix .. "harvest_at_percentage", true))
	table.insert(children, UI.Slider("Harvest At", prefix .. "harvest_at", 1, 100, 100))
	table.insert(children, UI.Switch("Harvest After Time", prefix .. "harvest_after_time", false))
	table.insert(children, UI.Slider("Time To Harvest (hours)", prefix .. "time_to_harvest", 1, 16, 4))

	return UI.Folder(`Planter {index}`, children, {
		ShowIf = { Id = "planters_method", Value = "Manual" },
	})
end

local function cycle(index)
	local prefix = `planters_cycles_cycle{index}_`
	local children = {
		UI.Switch("Harvest At Percentage", prefix .. "harvest_at_percentage", true),
		UI.Slider("Harvest At", prefix .. "harvest_at", 1, 100, 100),
		UI.Switch("Harvest After Time", prefix .. "harvest_after_time", false),
		UI.Slider("Time To Harvest (hours)", prefix .. "time_to_harvest", 1, 6, 2),
		UI.Switch("Don't Harvest Smoking", prefix .. "ignore_smoking", false),
	}

	for planter_index = 1, 3 do
		table.insert(children, UI.Space(5))
		table.insert(children, UI.Label(`Planter {planter_index}`))
		table.insert(
			children,
			UI.Dropdown("Planter", prefix .. "planter" .. planter_index, PLANTERS_WITH_NONE, "None", {
				Planter = true,
				Width = 250,
			})
		)
		table.insert(children, field_dropdown("Field", prefix .. "field" .. planter_index, true))
	end

	return UI.Folder(`Cycle {index}`, children, {
		ShowIf = { Id = "planters_method", Value = "Cycles" },
	})
end

local NECTARS = {
	"Comforting",
	"Motivating",
	"Satisfying",
	"Refreshing",
	"Invigorating",
}

return UI.Tab("Planters", "rbxassetid://10747362748", {
	UI.Folder("Planters", {
		UI.Switch("Auto Planters", "planters_enabled", false),
		UI.Dropdown("Method", "planters_method", { "Manual", "Nectar", "Cycles" }, "Manual", { Width = 250 }),
	}, { Enabled = true }),

	UI.Folder("Planter Timers", {
		UI.Label("Planter 1: Empty", "planter_timer_1"),
		UI.Label("Planter 2: Empty", "planter_timer_2"),
		UI.Label("Planter 3: Empty", "planter_timer_3"),
	}, { Right = true, Enabled_D = true }),

	UI.Folder(
		"Nectar",
		(function()
			local children = {
				UI.Switch("Farm In Field", "planters_nectar_farm_field", false),
				UI.Switch("Don't Harvest Smoking", "planters_nectar_ignore_smoking", false),
				UI.Switch("Ignore Field Degradation", "planters_nectar_ignore_field_degradation", true),
				UI.Dropdown("Preset", "planters_nectar_preset", { "Blue", "Red", "White", "Custom" }, "Red", {
					Width = 250,
				}),
				UI.Dropdown("Allowed Planters", "planters_nectar_allowed_planters", PLANTER_NAMES, nil, {
					Multiple = true,
					Width = 250,
				}),
				UI.Dropdown("Allowed Fields", "planters_nectar_fields_bl", Field.AllFields, nil, {
					Field = true,
					Multiple = true,
					Blacklist = true,
					Width = 250,
				}),
				UI.Switch("Harvest At Percentage", "planters_nectar_harvest_atpercentage", false),
				UI.Slider("Harvest At", "planters_nectar_harvest_at", 1, 100, 100),
				UI.Switch("Harvest After Time", "planters_nectar_harvest_after_time", true),
				UI.Slider("Time To Harvest (hours)", "planters_nectar_time_to_harvest", 1, 6, 2),
			}

			for index, name in NECTARS do
				local key = string.lower(name)
				table.insert(children, UI.Switch(`Farm {name} Nectar`, `planters_nectar_{key}`, false))
				table.insert(children, UI.Slider("Priority", `planters_nectar_{key}_p`, 1, 5, index))
				table.insert(children, UI.Slider("Minimum (hours)", `planters_nectar_{key}_min`, 1, 24, 16))
			end

			table.insert(children, UI.Label("Priority 1 is more important"))
			return children
		end)(),
		{
			ShowIf = { Id = "planters_method", Value = "Nectar" },
			Enabled_D = true,
		}
	),

	UI.Folder("Monthly Rewards", {
		UI.Switch("Auto Monthly Rewards", "planters_rewards_enabled", false),
		UI.Switch("Farm Swirled Wax", "planters_rewards_swirled", false),
		UI.Dropdown("Swirled Wax Planters", "planters_rewards_swirled_p", PLANTERS_WAX, nil, {
			Planter = true,
			Multiple = true,
		}),
		UI.Switch("Farm Caustic Wax", "planters_rewards_caustic", false),
		UI.Dropdown("Caustic Wax Planters", "planters_rewards_caustic_p", PLANTERS_WAX, nil, {
			Planter = true,
			Multiple = true,
		}),
		UI.Button("Configure Rewards", "planters_rewards_open"),
		UI.Button("Print Timers", "planters_rewards_print_timers"),
	}, { Right = true, Enabled_D = true }),

	manual_planter(1),
	manual_planter(2),
	manual_planter(3),
	cycle(1),
	cycle(2),
	cycle(3),
	cycle(4),
	cycle(5),
})
end

__ATLAS_MODS["@s/ui_schema/6.toys"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local Field = __ATLAS_REQUIRE("@s/movement/field")
local IsBeesmas = __ATLAS_REQUIRE("@s/remotes").IsBeesmas
local Bees = __ATLAS_REQUIRE("@s/utils/constants/bees")

return UI.Tab("Toys", "rbxassetid://10747361919", {
	UI.Folder("Toys", {
		UI.Switch("Auto Toys", "toys_enabled", false),
		UI.Switch(
			"Allow Gather Interrupt",
			"toys_interrupt",
			true,
			{ Tooltip = "If to stop farming when planters or other things are ready" }
		),
		UI.Dropdown("Gather Interrupt Whitelist", "toys_int_wl", {
			"Combat",
			"Planters",
			"Quests",
			"Toys",
		}, nil, { Multiple = true, Width = 250 }),
	}, { Enabled = true }),

	UI.Folder("Miscellaneous", {
		UI.Switch("Auto Honeystorm", "honeystorm", false),
		UI.Switch("Auto Wealth Clock", "wealth_clock", false),
		UI.Switch("Auto Sprout Summoner", "sprout_summoner", false),
		UI.Switch("Auto Meteor Shower", "meteor", false, { Cannon = true }),
	}, { Right = true, Enabled_D = true }),

	UI.Folder("Boosters", {
		UI.Switch("Auto Boosters", "boosters_enabled", false),
		UI.Switch(
			"Require Field Booster",
			"boosters_required",
			false,
			{ Tooltip = "Requires a field booster before using any other boosters" }
		),
		UI.Dropdown(
			"Allowed Fields",
			"boosters_fields_bl",
			nil,
			{},
			{ Field = true, Multiple = true, Blacklist = true, Values = Field.List }
		),
		UI.Dropdown("Allowed Boosters", "boosters_allowed", {
			"Field Booster",
			"Blue Field Booster",
			"Red Field Booster",
			"Loaded Dice",
			"Smooth Dice",
			"Field Dice",
			"Glitter",
		}, nil, { Multiple = true }),

		UI.Slider("Minimum Field Boost To Farm", "boosters_min", 1, 4, 1),
		UI.Slider("Wanted Field Boost", "boosters_wanted", 1, 4, 1),
		UI.Slider("Min Time Left To Roll Dice", "boosters_dice_time", 0, 120, 90),
	}),

	UI.Folder("Beesmas", {
		UI.Switch("Auto Beesmas Feast", "beesmas_feast", false, { ShowIf = { Id = IsBeesmas } }),
		UI.Switch("Auto Candles", "candles", false),
		UI.Switch("Auto Gingerbread House", "gingerbread_house", false),
		UI.Switch("Auto Onett's Lid Art", "onett_lid_art", false),
		UI.Switch("Auto Samovar", "samovar", false),
		UI.Switch("Auto Stockings", "stockings", false),
		UI.Switch("Auto Snow Machine", "snow_machine", false),
		UI.Button("Check Gingerbread House", "check_gingerbread_house"),
	}, { Right = true }),

	UI.Folder("Gummy Beacon", {
		UI.Switch("Auto Gummy Beacon", "gummy_beacon", false),
		UI.Switch("Auto Activate", "gummy_beacon_activate", false),
		UI.Dropdown(
			"Allowed Fields",
			"gummy_beacon_fields_bl",
			nil,
			{},
			{ Field = true, Multiple = true, Blacklist = true, Values = Field.List }
		),
	}, { Right = true }),

	UI.Folder("Dispensers", {
		UI.Switch("Auto Blueberry Dispenser", "dispenser_blueberry", false, { Group = true }),
		UI.Switch("Auto Honey Dispenser", "dispenser_honey", false, { Group = true }),
		UI.Switch("Auto Strawberry Dispenser", "dispenser_strawberry", false, { Group = true }),
		UI.Switch("Auto Treat Dispenser", "dispenser_treat", false, { Group = true }),
		UI.Switch("Auto Coconut Dispenser", "dispenser_coconut", false),
		UI.Switch("Auto Ant Pass Dispenser", "dispenser_antpass", false),
		UI.Switch("Auto Robo Pass Dispenser", "dispenser_robopass", false),
		UI.Switch("Auto Royal Jelly Dispenser", "dispenser_royaljelly", false, { Cannon = true }),
		UI.Switch("Auto Glue Dispenser", "dispenser_glue", false),
	}),

	UI.Folder("Memory Match", {
		UI.Switch("Auto Memory Match", "memorymatch_basic", false),
		UI.Switch("Auto Mega Memory Match", "memorymatch_mega", false),
		UI.Switch("Auto Night Memory Match", "memorymatch_night", false),
		UI.Switch("Auto Extreme Memory Match", "memorymatch_extreme", false),
		UI.Switch("Auto Winter Memory Match", "memorymatch_winter", false, { ShowIf = { Id = IsBeesmas } }),
		UI.Button("Configure Item Blacklist", "memorymatch_bl_open"),
	}),

	UI.Folder("Wind Shrine", {
		UI.Switch("Auto Wind Shrine", "windshrine", false),
		UI.Switch("Farm Winds", "winds_farm", false),
		UI.Dropdown(
			"Allowed Fields",
			"winds_fields_bl",
			nil,
			{},
			{ Field = true, Multiple = true, Blacklist = true, Values = Field.List }
		),
		UI.TextBox("Item Name", "windshrine_item", "Gumdrops", { Width = 200 }),
		UI.TextBox("Amount", "windshrine_amount", 1, { Width = 200, Number = true }),
		UI.Button("Check Favour", "windshrine_check_favour"),
	}),

	UI.Folder("Materials", {
		UI.Switch("Auto Materials", "materials", false),
		UI.Button("Configure Materials", "materials_open"),
	}),

	UI.Folder("Stickers", {
		UI.Switch("Auto Sticker Stacker", "stacker", false),
		UI.Switch("Use Tickets If No Sticker", "stacker_tickets", true),
		UI.Button("Configure Stickers", "sticker_stacker_open"),

		UI.Switch("Auto Discard Stickers", "stacker_discard", false, {
			Confirm = "Permanently discard unplaced stickers selected in Configure Stickers (Discard)?",
		}),
		UI.Button("Configure Stickers", "sticker_discard_open"),

		UI.Switch("Auto Sticker Printer", "printer", false, {
			Confirm = "Spend selected Eggs in the Sticker Printer?",
		}),
		UI.Dropdown("Egg Types", "printer_eggs", {
			"Basic Egg",
			"Silver Egg",
			"Gold Egg",
			"Diamond Egg",
			"Mythic Egg",
			"Star Egg",
			"Gifted Silver Egg",
			"Gifted Gold Egg",
			"Gifted Diamond Egg",
			"Gifted Mythic Egg",
		}, nil, { Multiple = true }),
	}),

	UI.Folder("Progression", {
		UI.Label("Default route is blue."),

		UI.Switch("Auto Progression", "prog", false),
		UI.TextBox("Import Route", "prog_import", nil, { Clear = true, Width = 200 }),
		UI.Button("Export Route", "prog_export"),
		UI.Button("Reset Route", "prog_reset"),
		UI.Space(10),

		UI.Label("Next hive slot: 0?", "prog_next_slot"),
		UI.Label("Next item: ?", "prog_next_item"),
		UI.Label("Requirements: ?", "prog_reqs"),
	}),

	UI.Folder("Dapper Bear Shop", {
		UI.Switch("Auto Buy Beequips", "dapper", false),
		UI.Slider("Allowed Slots", "dapper_slots", 1, 5, 5),
		UI.Button("Beequips To Buy", "bqs_buy_open"),

		UI.Switch("Auto Delete Beequips", "bq_del", false, {
			Confirm = "Permanently delete unequipped beequips matching Configure Delete?",
		}),
		UI.Button("Configure Delete", "bqs_del_open"),

		UI.Switch("Show Real Potential", "bq_real_pot", false),
		UI.Switch("Show Wax Predictor", "bq_wax_predictor", false),
	}, { Right = true }),

	UI.Folder("Nectar Condenser", {
		UI.Switch("Auto Nectar Condenser", "condenser", false),
		UI.Dropdown("Nectars", "condenser_nectars", {
			"Comforting",
			"Motivating",
			"Satisfying",
			"Refreshing",
			"Invigorating",
		}, nil, { Multiple = true }),
	}, { Right = true }),

	--todo pathfinding moon amulet
	--[[ UI.Folder("Auto Moon Amulet", {
		UI.Switch("Auto Moon Amulet", "moon_amulet", false, {
			Tooltip = "This will stop after finding an amulet to replace",
		}),
		UI.Button("Configure Amulet (Moon)", "moon_amulet_open"),
	}, { Right = true }), ]]

	UI.Folder("Auto Star Amulet", {
		UI.Switch(
			"Auto Star Amulet",
			"star_amulet",
			false,
			{
				Cannon = true,
				Tooltip = "This will stop after finding an amulet to replace",
				Confirm = "Spend 10B (or 500B Double Passive) Honey rolling Star Amulets?",
			}
		),
		UI.Switch("Roll Double Passive", "star_amulet_double", false),
		UI.Button("Configure Amulet (Star)", "star_amulet_open"),
		UI.Space(5),

		UI.Label("Available Rolls: 0?", "star_amulet_rolls"),
		UI.Button("Refresh Available Rolls", "star_amulet_refresh"),
	}, { Right = true }),

	UI.Folder("Hive", {
		UI.Button("Select Position (Bee)", "hive_bee_open"),
		UI.Switch("Auto Gifted Basic Bee", "hive_gifted_basic", false, {
			Bee = true,
			Confirm = "Spend Basic Eggs & Royal Jelly transforming the selected hive slot?",
		}),
		UI.Switch("Purchase Basic Eggs", "hive_buy_eggs", true),
		UI.Slider("Amount To Purchase (Eggs)", "hive_eggs_amount", 5, 100, 10, { Step = 5 }),
		UI.Switch("Purchase Royal Jelly", "hive_buy_rj", true),
		UI.Slider("Amount To Purchase (RJ)", "hive_rj_amount", 10, 100, 100, { Step = 10 }),
		UI.Switch("Buy All At Once", "hive_buy_all", false, {
			Confirm = "Custom bulk purchase amounts (>1 Basic Egg) carry detection risk. Continue?",
		}),

		-- stylua: ignore
		UI.Label("Warning: Buying all at once using custom amounts that are not possible in the game (basic eggs >1) could be detected, use at your own risk"),
		UI.Space(10),

		UI.Switch("Auto Royal Jelly", "hive_rj", false, {
			Bee = true,
			Confirm = "Spend Royal Jelly transforming the selected hive slot?",
		}),
		UI.Switch("Stop On Any Gifted", "hive_rj_stop_gifted", false),
		UI.Dropdown("Bee Types (RJ)", "hive_rj_bee_types", Bees.RJNames, nil, { Multiple = true }),
		UI.Dropdown("Stop On Bee Rarity", "hive_rj_rarity", {
			"Any Common",
			"Any Rare",
			"Any Epic",
			"Any Legendary",
			"Any Mythic",
		}, nil, { Multiple = true }),
		UI.Space(10),

		UI.Switch("Auto Mutations", "hive_mutations", false, {
			Bee = true,
			Confirm = "Spend Neonberries / Bitterberries / Royal Jelly rolling bee mutations?",
		}),
		UI.Switch("Use Neonberry", "hive_neonberry", true),
		UI.Dropdown("Feed Type", "hive_feed_type", { "Bitterberry", "Royal Jelly" }, "Bitterberry"),
		UI.Slider("Feed Amount", "hive_feed_amount", 1, 200, 50),
		UI.Dropdown("Bee Types", "hive_mutations_bee_types", Bees.AllNames, nil, { Multiple = true }),
		UI.Button("Configure Mutations", "hive_mutations_open"),
		UI.Space(10),

		UI.Switch("Auto Level Up Hive", "hive_lvl_up", false),
		UI.Switch("Auto Buy Treats", "hive_buy_treats", false),
		UI.Switch("Buy All At Once (Level)", "hive_lvl_up_buy_all", false, {
			Confirm = "Buy all Treats needed at once in a single bulk purchase?",
		}),
		UI.Slider("Target Level", "hive_target_lvl", 2, 25, 10),

		UI.Label("Honey Needed: 0?", "hive_honey_needed"),
		UI.Button("Refresh Honey", "hive_refresh_honey"),
	}, { Right = true }),
})
end

__ATLAS_MODS["@s/ui_schema/7.rbc"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local Field = __ATLAS_REQUIRE("@s/movement/field")

return UI.Tab("RBC", "rbxassetid://113324128574355", {
	UI.Folder("Robo Bear Challenge", {
		UI.Switch("Auto RBC", "rbc_enabled", false),
		UI.Dropdown("Preset", "rbc_preset", {
			"Blue",
			"Red",
			"White",
		}, "Red"),
		UI.Dropdown("Drives To Buy", "rbc_buy_drives", {
			"Blue",
			"Red",
			"White",
			"Glitched",
		}, nil, { Drives = true, Multiple = true }),
		UI.Switch("Quit When Reached Round", "rbc_quit_at_round", false),
		UI.Switch(
			"Disable RBC When Reached Round",
			"rbc_disable_at_round",
			false,
			{ Tooltip = "This is useful for when you want to do the next round manually" }
		),
		UI.Slider("Minimum Round", "rbc_disable_at_round_min", 4, 25, 15),
		UI.Switch("Auto Buy Robo Pass", "rbc_buy_pass", false),
		UI.Slider("Purchase Cooldown (mins)", "rbc_pass_cooldown", 0, 120, 0),
		UI.Switch("Maintain 10x Precision", "rbc_precise", false, { Remote = true }),
		UI.Slider("Minimum Round (Precision)", "rbc_precise_min", 1, 15, 5),
		UI.Switch("Reroll Bees For Digital", "rbc_reroll_bees", false),
		UI.Slider("Maximum Rerolls (Bees)", "rbc_reroll_bees_max", 0, 5, 2),
		UI.Switch("Kill Gold Cogmowers", "rbc_gold_cog", true),
		UI.Slider("Maximum Round (Gold Cog)", "rbc_gold_cog_max", 1, 22, 6),
		UI.Switch("Auto Use Materials", "rbc_materials", false),
		UI.Button("Configure Materials (RBC)", "rbc_materials_open"),
		UI.Button("Configure Bee Priority", "rbc_beepriority_open"),
	}, { Enabled = true }),

	UI.Folder("Toys", {
		UI.Switch("Auto Boosters", "rbc_boosters", false),
		UI.Switch("Only Use Boosters During RBC", "rbc_booster_srbc", false, { Indent = true }), --todo check what this was
		UI.Slider("Minimum Round (Boosters)", "rbc_boosters_round", 1, 25, 20),
		UI.Switch("Auto Sticker Stacker", "rbc_stacker", false),
		UI.Switch("Only Use Stacker During RBC", "rbc_stacker_rbc", false, { Indent = true }), --todo check what this was
		UI.Slider("Minimum Round (Stacker)", "rbc_stacker_round", 1, 25, 20),
	}, { Enabled_D = true }),

	UI.Folder("Quest Settings", {
		UI.Dropdown(
			"Best Blue Field",
			"rbc_best_blue_field",
			nil,
			"None",
			{ Field = true, Start = "None", Width = 250, Values = Field.ListBlue }
		),
		UI.Dropdown(
			"Best Red Field",
			"rbc_best_red_field",
			nil,
			"None",
			{ Field = true, Start = "None", Width = 250, Values = Field.ListRed }
		),
		UI.Dropdown(
			"Best White Field",
			"rbc_best_white_field",
			nil,
			"None",
			{ Field = true, Start = "None", Width = 250, Values = Field.ListWhite }
		),
		UI.Dropdown("Goo Method", "rbc_goo_method", { "Passive", "Gumdrops" }, "Gumdrops"),
		UI.Switch("Auto Homepage", "rbc_homepage", false),
		UI.Slider("Minimum Level (Homepage)", "rbc_homepage_min", 1, 10, 1),
		UI.Switch("Choose Highest Cog Quest", "rbc_highest_cog", false),
		UI.Switch("Allow Convert Quests", "rbc_cog_convert", false, { Indent = true }),
		UI.Slider("Maximum Round For Cog Quest", "rbc_cog_max_round", 1, 15, 9),

		UI.Switch("Reroll If Hive Color Not Met", "rbc_reroll_quests", false),
		UI.Slider("Minimum Round For Reroll", "rbc_reroll_quests_min", 4, 25, 10),
	}, { Right = true, Enabled_D = true }),

	UI.Folder("Upgrade Settings", {
		UI.Switch("Buy Cog Upgrades", "rbc_cog_upgrades", true),
		UI.Switch("Reroll After Buying", "rbc_reroll_upgrades", false),
		UI.Slider("Maximum Rerolls (Upgrades)", "rbc_reroll_upgrades_max", 0, 5, 2),
		UI.Switch("Buy Custom Upgrades", "rbc_upgrades", false),
		UI.Button("Configure Upgrades", "rbc_upgrades_open"),
	}, { Right = true }),

	UI.Folder("Equipment Settings", {
		UI.Switch("Auto Equip Mask", "rbc_mask", false),
		UI.Slider("Minimum Round (Mask)", "rbc_mask_min_round", 4, 25, 5),
		UI.Dropdown(
			"Best Blue Mask",
			"rbc_blue_mask",
			{ "Diamond Mask", "Bubble Mask", "Demon Mask", "Fire Mask", "Gummy Mask", "Honey Mask" },
			"Diamond Mask",
			{ Width = 250 }
		),
		UI.Dropdown(
			"Best Red Mask",
			"rbc_red_mask",
			{ "Diamond Mask", "Bubble Mask", "Demon Mask", "Fire Mask", "Gummy Mask", "Honey Mask" },
			"Demon Mask",
			{ Width = 250 }
		),
		UI.Dropdown(
			"Best White Mask",
			"rbc_white_mask",
			{ "Diamond Mask", "Bubble Mask", "Demon Mask", "Fire Mask", "Gummy Mask", "Honey Mask" },
			"Gummy Mask",
			{ Width = 250 }
		),
		UI.Switch("Auto Equip Tool", "rbc_tool", false),
		UI.Slider("Minimum Round (Tool)", "rbc_tool_min_round", 4, 25, 4),
		UI.Dropdown(
			"Best Blue Tool",
			"rbc_blue_tool",
			{ "Dark Scythe", "Gummyballer", "Tide Popper", "Petal Wand" },
			"Tide Popper",
			{ Width = 250 }
		),
		UI.Dropdown(
			"Best Red Tool",
			"rbc_red_tool",
			{ "Dark Scythe", "Gummyballer", "Tide Popper", "Petal Wand" },
			"Dark Scythe",
			{ Width = 250 }
		),
		UI.Dropdown(
			"Best White Tool",
			"rbc_white_tool",
			{ "Dark Scythe", "Gummyballer", "Tide Popper", "Petal Wand" },
			"Gummyballer",
			{ Width = 250 }
		),
	}, { Right = true }),

	UI.Folder("Amulet Settings", {
		UI.Switch("Auto Cog Amulet", "amulet_cog", false),
		UI.Switch("Auto Keep Old", "amulet_cog_old", false),
		UI.Button("Configure Amulet (Cog)", "amulet_cog_open"),
	}, { Right = true }),
})
end

__ATLAS_MODS["@s/ui_schema/8.webhook"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")

return UI.Tab("Webhook", "rbxassetid://10723426722", {
	UI.Folder("Webhook", {
		UI.Switch("Enable Webhook", "webhook", false),
		UI.TextBox("Webhook URL", "webhook_url", ""), --todo add guide with images on how to get webhook url
		UI.Slider("Webhook Interval (minutes)", "webhook_interval", 1, 60, 5),
		UI.Button("Send Test", "webhook_test"),
	}, { Enabled = true }),

	UI.Folder("Webhook Settings", {
		UI.Switch("Send Balloon Pollen", "webhook_balloon", true),
		UI.Switch("Send Nectars", "webhook_nectars", true),
		UI.Switch("Send Planters", "webhook_planters", true),
		UI.Switch("Send Items", "webhook_items", true),
		UI.Switch("Send Console", "webhook_console", false),
		UI.Switch("Send Quest Done", "webhook_quest_done", false),
		UI.Switch("Send Stickers", "webhook_stickers", false),
		UI.Switch("Send Beequips", "webhook_beequips", false),
		UI.Switch("Send Digital Bee Drives", "webhook_drives", true),
		UI.Switch("Send Samovar Time", "webhook_dappershop", true, {
			Tooltip = "Only Samovar usage is available. Dapper Bear Shop data is unavailable.",
		}),
		UI.Switch("Send Disconnect", "webhook_disconnect", false),
		UI.TextBox("Disconnect Ping ID", "webhook_disconnect_id", ""),
	}, { Right = true, Enabled_D = true }),

	UI.Folder("Graph Settings", {
		UI.Switch("Enabled", "webhook_graph", false),
		UI.TextBox("Webhook URL", "webhook_graph_url", ""),
		UI.Button("Send Test to Graph URL", "webhook_graph_test"),
	}),

	UI.Folder("Dashboard", {
		UI.Label("Opt-in telemetry sync (pauses after 3 failed posts)"),
		UI.Switch("Enable Dashboard", "dashboard", false, { Tooltip = "Syncs telemetry to api.gumtune.net using your API Key" }),
		UI.TextBox("API Key", "dashboard_key", ""),
		UI.Button("Copy Link", "dashboard_copy"),
	}),
})
end

__ATLAS_MODS["@s/ui_schema/9.settings"] = function()
local UI = __ATLAS_REQUIRE("@s/ui_schema/builder")
local Utils = __ATLAS_REQUIRE("@s/library/utils")
local Services = __ATLAS_REQUIRE("@s/services")

local function movement_risk_confirm()
	local rs = Services.ReplicatedStorage
	local hive_view = false
	if rs and type(rs.FindFirstChild) == "function" then
		local ok, found = pcall(rs.FindFirstChild, rs, "HiveView")
		hive_view = ok and found ~= nil
	end
	if hive_view then
		return "WARNING: ReplicatedStorage.HiveView detected! Tween & WalkSpeed are reportedly detected on this BSS version. Click again within 4s to enable anyway."
	end
	return "Tween & Custom WalkSpeed may be detected after BSS updates (HiveView). Click again within 4s to enable."
end

return UI.Tab("Settings", Utils.SettingsIcon, {
	UI.Folder("Movement", {
		UI.Switch("Use Red Cannon", "cannon", false),
		UI.Switch("Use Jump Shortcuts", "jump_shortcuts", false),
		UI.Switch("Enable Tween Movement", "tween_enabled", false, {
			Tooltip = "Tweens directly to fields, hive, toys, and NPCs instead of A* walking (avoid when HiveView is active)",
			Confirm = movement_risk_confirm,
			ConfirmOn = "Enable",
		}),
		UI.Switch("Tween In-Field (Tokens)", "tween_farm", false, {
			Indent = true,
			Tooltip = "Also tweens to tokens and flowers while farming inside a field (avoid when HiveView is active)",
			Confirm = movement_risk_confirm,
			ConfirmOn = "Enable",
		}),
		UI.Slider("Tween Speed (studs/s)", "tween_speed", 20, 150, 65, {
			Indent = true,
		}),
		UI.Button("Tween To Selected Field", "tween_to_field", {
			Confirm = movement_risk_confirm,
		}),
		UI.Switch("Custom WalkSpeed", "walkspeed_enabled", false, {
			Tooltip = "Enforces custom Humanoid.WalkSpeed on Heartbeat (avoid when HiveView is active)",
			Confirm = movement_risk_confirm,
			ConfirmOn = "Enable",
		}),
		UI.Slider("WalkSpeed", "walkspeed_value", 16, 120, 60, {
			Indent = true,
		}),
	}, { Enabled = true }),

	UI.Folder("Settings", {
		UI.Switch("Anonymous Mode", "anonymous", false, {
			Tooltip = "This hides names at hives and alerts (client side)",
		}),
		UI.Switch("Auto Rejoin", "auto_rejoin", false),
		UI.Switch("Enable Websocket", "enable_websocket", false, {
			Tooltip = "Opt-in: enables live graph relay and follow sync over external WebSocket.",
			Confirm = "This connects to an external WebSocket server (ws://88.99.190.15:8080) for graphs and follow sync.",
			ConfirmOn = "Enable",
		}),
		UI.Button("Run BSS Self-Test", "run_self_test"),
		UI.Button("Copy Diagnostics Report", "copy_diagnostics"),
		UI.Button("Open Changelogs", "changelogs_open"),
	}, { Enabled_D = true }),

	UI.Folder("User Interface", {
		UI.Switch("Slider Text Boxes", "slider_text_boxes", false),
		UI.Switch("Mobile Toggle Button", "mobile_toggle", false),
		UI.Switch("Start Minimized", "start_minimized", false, { Indent = true, ShowIf = { Id = "mobile_toggle" } }),

		UI.TextBox("Window Title", "window_title", ""),
		UI.TextBox("Window Background", "window_background", ""),
		UI.TextBox("Window Scale", "window_scale", 1, { Number = true }),
		UI.ColorPicker("Configure Color", "color", `#{Utils.OriginalColor:ToHex()}`),
	}, { Enabled_D = true }),

	UI.Folder("Anti Lag", {
		UI.Switch("Hide Tokens", "hide_tokens", false),
		UI.Switch("Only Hide Honey Tokens", "hide_honey_tokens", false, { Indent = true }),

		UI.Switch("Hide Particles", "hide_particles", false),
		UI.Dropdown("Hidden Particles", "hide_particles_bl", {
			"Precise Targets",
			"Combo Coconuts",
			"Coconuts",
			"Bubbles",
			"Showers",
			"Star Saw",
		}, nil, { Multiple = true, Blacklist = true, Width = 250 }),

		UI.Switch("Hide Duped Tokens", "hide_duped_tokens", false),
		UI.Switch("Hide Blooms", "hide_blooms", false),
		UI.Switch("Hide Marks", "hide_marks", false),
		UI.Switch("Hide Bees", "hide_bees", false),
		UI.Switch("Hide Flowers", "hide_flowers", false),
		UI.Switch("Destroy Balloons", "hide_balloons", false),
		UI.Switch("Hide Textures", "hide_textures", false),
		UI.Switch("Destroy Decorations", "hide_decorations", false),
		UI.Switch("Disable 3D Rendering", "hide_3d_rendering", false),
		UI.Switch("Hide Other Players", "hide_other_players", false),
		UI.Switch("Hide BSS UI", "hide_bssui", false),
		UI.Switch("Anti Lag", "hide_main", false),
	}, { Right = true, Enabled_D = true }),
})
end

__ATLAS_MODS["@s/ui_schema/builder"] = function()
local Types = __ATLAS_REQUIRE("@s/types")

local function tab(
	title,
	icon,
	children
)
	return {
		Kind = "tab",
		Title = title,
		Icon = icon,
		Children = children,
	}
end

local function nav_bar(title, children)
	return {
		Kind = "navbar",
		Title = title,
		Children = children,
	}
end

--- `options`: `Right` (right column when available), `Enabled` (start open),
--- `Enabled_D` (start open on desktop only), `ShowIf` (when to show).
local function folder(
	title,
	children,
	options
)
	return {
		Kind = "folder",
		Title = title,
		Children = children,
		Options = options,
	}
end

local function space(height)
	return {
		Kind = "space",
		Height = height,
	}
end

--- `options`: `Indent`, `ShowIf` (when to show).
local function label(text, id, options)
	return {
		Kind = "label",
		Text = text,
		ID = id,
		Options = options,
	}
end

--- `options`: `Confirm` (`string | (() -> string)`, requires a second click within 4 seconds),
--- `ShowIf` (when to show).
local function button(title, id, options)
	return {
		Kind = "button",
		Title = title,
		ID = id,
		Options = options,
	}
end

--- `options`: `Confirm` (`string | (() -> string)`), `ConfirmOn` (`"Enable"`, `"Disable"` or `"Both"` - default),
--- `Tooltip` (`string`), `Indent` (`boolean`), `Settings` (action ID for the right-side gear),
--- `Cannon`, `Bee`, and `Group` (checks when enabling), `ShowIf` (when to show).
local function switch(title, id, default, options)
	return {
		Kind = "switch",
		Title = title,
		ID = id,
		Default = default,
		Options = options,
	}
end

--- `options`: `Clear`, `Multiple`, `Blacklist` (store disabled as true),
--- `Start` (add a choice at the front), `Width` (pixels), `Full` (full folder width),
--- `Field`, `Planter`, `Drives` (show icons), `ShowIf`, `Values` (refresh choices on open).
local function dropdown(
	title,
	id,
	values,
	default,
	options
)
	return {
		Kind = "dropdown",
		Title = title,
		ID = id,
		Values = values,
		Default = default,
		Options = options,
	}
end

--- `options`: `Scale` (full folder width),
--- `NoTextBox`, `Step`, `ShowIf`, `Indent`.
local function slider(
	title,
	id,
	min,
	max,
	default,
	options
)
	return {
		Kind = "slider",
		Title = title,
		ID = id,
		Min = min,
		Max = max,
		Default = default,
		Options = options,
	}
end

--- `options`: `Number`, `Clear`, `Indent`, `Width` (pixels), `ShowIf` (when to show).
local function textbox(
	title,
	id,
	default,
	options
)
	return {
		Kind = "textbox",
		Title = title,
		ID = id,
		Default = default,
		Options = options,
	}
end

--- `default`: Hex color string. `options`: `ShowIf` (when to show).
local function colorpicker(
	title,
	id,
	default,
	options
)
	return {
		Kind = "colorpicker",
		Title = title,
		ID = id,
		Default = default,
		Options = options,
	}
end

return {
	Tab = tab,
	NavBar = nav_bar,
	Folder = folder,
	Space = space,
	Label = label,
	Button = button,
	Switch = switch,
	Dropdown = dropdown,
	Slider = slider,
	TextBox = textbox,
	ColorPicker = colorpicker,
}
end

__ATLAS_MODS["@s/utils/autoload"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Config = __ATLAS_REQUIRE("@s/core/config")

local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer
local HttpService = Services.HttpService

local DEFAULT = "default"
local AUTOLOAD_PATH = "atlas/_autoload.json"
local OWN_ID = tostring(Player.UserId)

if isfolder and makefolder then
	local ok_dir, has_dir = pcall(isfolder, "atlas")
	if ok_dir and not has_dir then
		pcall(makefolder, "atlas")
	end
end

-- stylua: ignore
local has_default_ok, has_default = pcall(isfile, `atlas/{DEFAULT}.json`)
if has_default_ok and not has_default then
	local ok, err = Config.WriteConfig(DEFAULT, "{}")
	if not ok then warn(`Failed to create default config: {err}`) end
end


local autoload_map = {}

if isfile(AUTOLOAD_PATH) then
	local ok, raw = pcall(readfile, AUTOLOAD_PATH)

	if ok then
		local ok2, map = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok2 and type(map) == "table" then
			for key, entry in map do
				if type(key) == "string" and key ~= "" and type(entry) == "table" then
					local config, username = entry[1], entry[2]
					if type(config) == "string" and Config.ValidateName(config) and type(username) == "string" and username ~= "" then
						autoload_map[key] = { config, username }
					end
				end
			end
		end
	end
end

local own_entry = autoload_map[OWN_ID]
local alias = autoload_map[Player.Name]

local function save_autoload_file(map)
	local ok, err = pcall(function()
		writefile(AUTOLOAD_PATH, HttpService:JSONEncode(map))
	end)

	return ok, if ok then nil else tostring(err)
end

if not own_entry or own_entry[2] ~= Player.Name or alias then
	local old = own_entry or alias

	autoload_map[OWN_ID] = {
		if old then old[1] else DEFAULT,
		Player.Name,
	}

	if alias then
		autoload_map[Player.Name] = nil
	end

	-- stylua: ignore start
	local ok, err = save_autoload_file(autoload_map)
	if not ok then warn(`Failed to save autoload map: {err}`) end
end

local function GetMap()
	local t = {}
	for _, data in autoload_map do
		table.insert(t, data[2])
	end
	return t
end

local function save_autoload(map)
	local ok, err = save_autoload_file(map)
	if ok then
		autoload_map = map
	end
	return ok, err
end

local function set_autoload_entry(index, entry)
	local map = table.clone(autoload_map)
	map[index] = entry
	return save_autoload(map)
end

local function Add(username)
	if username == "" then
		return false, "Username cannot be empty"
	elseif username == Player.Name then
		return false, "Cannot add your own username"
	elseif autoload_map[username] then
		return false, "Username already added"
	else
		for _, data in autoload_map do
			if data[2] == username then
				return false, "Username already added"
			end
		end
	end

	-- stylua: ignore start
	local config = State.SelectedConfig
	local ok, err = set_autoload_entry(username, { config, username })
	if not ok then return false, err end
	-- stylua: ignore end

	State.SelectedProfile = {
		UserId = nil,
		Username = username,
		Autoload = config,
	}

	return true, nil
end

local function Delete()
	local selected_profile = State.SelectedProfile
	local index = selected_profile.UserId or selected_profile.Username

	if index == OWN_ID then
		return false, "Cannot delete your own autoload profile"
	end

	-- stylua: ignore start
	local ok, err = set_autoload_entry(index, nil)
	if not ok then return false, err end
	-- stylua: ignore end

	local own_entry = autoload_map[OWN_ID]
	State.SelectedProfile = {
		UserId = OWN_ID,
		Username = Player.Name,
		Autoload = if own_entry then own_entry[1] else State.ActiveConfig,
	}

	return true, nil
end

local function Select(username)
	for user_id, data in autoload_map do
		if data[2] == username then
			State.SelectedProfile = {
				UserId = user_id,
				Username = username,
				Autoload = data[1],
			}
			return true, nil
		end
	end

	return false, `Autoload not found for {username}`
end

local function Set()
	local config = State.SelectedConfig
	local selected_profile = State.SelectedProfile
	local index = selected_profile.UserId or selected_profile.Username

	-- stylua: ignore start
	local ok, err = set_autoload_entry(index, { config, selected_profile.Username })
	if not ok then return false, err end
	-- stylua: ignore end

	selected_profile.Autoload = config
	return true, nil
end

local function LoadPlayerConfig(load_config)
	-- stylua: ignore start
	local autoload = autoload_map[OWN_ID]
	if not autoload then return end
	-- stylua: ignore end

	local config = autoload[1]
	local ok, err = load_config(config)
	if ok then
		State.SelectedProfile.Autoload = config
		State.SelectedConfig = config
		return
	else
		warn(`Failed to load autoload config: {err}`)
	end

	-- stylua: ignore start
	local ok2, err2 = load_config(DEFAULT)
	if ok2 then
		State.SelectedConfig = DEFAULT
	else
		warn(`Failed to load default config: {err2}`)
	end
end

local function Redirect(name, replacement)
	if not Config.ValidateName(name) or not Config.ValidateName(replacement) or name:lower() == replacement:lower() then
		return false, "Invalid config redirect"
	end
	local old_map = autoload_map
	local updated

	for index, entry in old_map do
		if entry and entry[1] == name then
			local map = updated or table.clone(old_map)
			map[index] = { replacement, entry[2] }
			updated = map
		end
	end

	if updated then
		if not isfile(`atlas/{replacement}.json`) then
			return false, "Cannot redirect to a missing config"
		end

		-- stylua: ignore start
		local ok, err = save_autoload(updated)
		if not ok then return false, err end
	end

	local selected = State.SelectedProfile
	local ok, err = pcall(delfile, `atlas/{name}.json`)

	if not ok and updated then
		local ok2, err2 = save_autoload(old_map)
		if not ok2 then
			if selected.Autoload == name then
				selected.Autoload = replacement
			end

			return false, `{err}\n{err2}`
		end
	elseif ok and updated and selected.Autoload == name then
		selected.Autoload = replacement
	end

	return ok, if ok then nil else `Failed to delete config file: {err}`
end

return {
	GetMap = GetMap,
	Add = Add,
	Delete = Delete,

	Select = Select,
	Set = Set,

	LoadPlayerConfig = LoadPlayerConfig,
	Redirect = Redirect,
}
end

__ATLAS_MODS["@s/utils/config"] = function()
local State = __ATLAS_REQUIRE("@s/state")
local Config = __ATLAS_REQUIRE("@s/core/config")

local Autoload = __ATLAS_REQUIRE("@s/utils/autoload")
local FieldNames = __ATLAS_REQUIRE("@s/movement/field").FieldNames
local HttpService = __ATLAS_REQUIRE("@s/services").HttpService

local StateConfig = Config.Values
local Defaults = Config.Defaults
local Sliders = Config.Sliders

local WriteConfig = Config.WriteConfig
local validate_name = Config.ValidateName
local DEFAULT = "default"

local function ListConfigs()
	if not isfolder("atlas") then
		return { DEFAULT }
	end

	-- stylua: ignore start
	local ok, files = pcall(listfiles, "atlas")
	if not ok or type(files) ~= "table" then return { DEFAULT } end
	-- stylua: ignore end

	local names = {}
	for _, path in files do
		local name = path:match("([^/\\]+)%.json$")
		if name and validate_name(name) then
			table.insert(names, name)
		end
	end

	if #names == 0 then
		table.insert(names, DEFAULT)
	end

	return names
end

local function CreateConfig(name)
	-- stylua: ignore start
	local ok, err = validate_name(name)
	if not ok then return false, err end

	if isfile(`atlas/{name}.json`) then
		return false, "Config already exists"
	end

	local ok2, err2 = WriteConfig(name, "{}")
	if not ok2 then return false, err2 end

	State.SelectedConfig = name
	return true, nil
end

local function DeleteConfig(name)
	local valid, reason = validate_name(name)
	if not valid then return false, reason end

	if name:lower() == State.ActiveConfig:lower() then
		return false, "Cannot delete the active config"
	end

	-- stylua: ignore start
	local path = `atlas/{name}.json`
	if not isfile(path) then return false, "Config file not found" end

	local ok, err = Autoload.Redirect(name, State.ActiveConfig)
	if not ok then return false, err end

	State.SelectedConfig = State.ActiveConfig
	return true, nil
end

local function read_config(name, save)
	local valid, reason = validate_name(name)
	if not valid then return nil, reason end

	-- stylua: ignore start
	local path = `atlas/{name}.json`
	if not isfile(path) then return nil, "Config file not found" end
	-- stylua: ignore end

	if save then
		-- stylua: ignore start
		local saved, err = Config.SaveConfig(true)
		if not saved then return nil, err end
	end

	-- stylua: ignore start
	local ok, raw = pcall(readfile, path)
	if not ok then return nil, `Failed to read config file: {raw}` end
	-- stylua: ignore end

	return raw, nil
end

local function copy_config(name, new_name)
	local raw, err = read_config(name, name == State.ActiveConfig)

	if raw == nil then
		return false, err
	end

	return WriteConfig(new_name, raw)
end

local function DuplicateConfig(name)
	local valid, reason = validate_name(name)
	if not valid then return false, reason end

	local new_name = `{name}_copy`
	local index = 1
	while true do
		local allowed, err = validate_name(new_name)
		if not allowed then return false, err end
		if not isfile(`atlas/{new_name}.json`) then break end
		index += 1
		new_name = `{name}_copy{index}`
	end

	-- stylua: ignore start
	local ok, err = copy_config(name, new_name)
	if not ok then return false, err end

	State.SelectedConfig = new_name
	return true, nil
end

local function RenameConfig(old_name, new_name)
	local valid, reason = validate_name(old_name)
	if not valid then return false, reason end

	-- stylua: ignore start
	local ok, err = validate_name(new_name)
	if not ok then return false, err end

	if isfile(`atlas/{new_name}.json`) then
		return false, "Config already exists"
	end

	local ok2, err2 = copy_config(old_name, new_name)
	if not ok2 then return false, err2 end

	local ok3, err3 = Autoload.Redirect(old_name, new_name)
	if not ok3 then return false, err3 end

	if State.ActiveConfig == old_name then
		State.ActiveConfig = new_name
	end

	State.SelectedConfig = new_name
	return true, nil
end

local function SaveToConfig(name)
	local valid, reason = validate_name(name)
	if not valid then return false, reason end

	if not isfile(`atlas/{name}.json`) then
		return false, "Config file not found"
	end

	return WriteConfig(name)
end

--- Replaces loaded config when pasting json into textbox.
--- If called from LoadConfig then old config is already saved.
local function ImportJSON(json_string, loaded_name)
	-- stylua: ignore start
	-- Older local profiles may contain [] when all settings were at defaults.
	local legacy_empty = loaded_name ~= nil and json_string:match("^%s*%[%s*%]%s*$") ~= nil
	if not legacy_empty and not json_string:match("^%s*{") then
		return false, "Expected a JSON object containing settings"
	end
	local ok, content = pcall(HttpService.JSONDecode, HttpService, json_string)
	if not ok or type(content) ~= "table" then return false, "Invalid config JSON" end
	-- stylua: ignore end

	if not next(content) and not legacy_empty and not json_string:match("^%s*{%s*}%s*$") then
		return false, "No settings in config"
	end
	if next(content) then
		local recognized = false
		for id, value in content do
			local default = Defaults[id]
			if default ~= nil and not Config.ExcludedFromExport[id] then
				recognized = true
				if type(default) == "number" then
					-- Older numeric text boxes saved strings.
					local numeric = if type(value) == "string" and not Sliders[id] then tonumber(value) else value
					if type(numeric) ~= "number" or not (math.abs(numeric) < math.huge) then
						return false, `Invalid number for {id}`
					end
					content[id] = numeric
				elseif type(value) ~= type(default) then
					return false, `Invalid value for {id}`
				end
			end
		end
		if not recognized then return false, "No recognized settings in config" end
	end

	if loaded_name then
		local valid, reason = validate_name(loaded_name)
		if not valid then return false, reason end
		State.ActiveConfig = loaded_name
	end

	local changed





 = {}

	for id, default in Defaults do
		if Config.ExcludedFromExport[id] then
			continue
		end

		local old = StateConfig[id]
		local import = content[id]
		local new = default

		if type(import) == "table" and type(default) == "table" then
			local selected = {}

			for key, value in import do
				if type(key) == "string" and value == true then
					selected[key] = true
				end
			end

			new = selected
		elseif type(import) == "number" and type(default) == "number" and math.abs(import) < math.huge then
			local slider = Sliders[id]
			if slider then
				local step = if slider.Options then slider.Options.Step else nil
				new = Config.GetSliderValue(import, slider.Min, slider.Max, step)
			else
				new = import
			end
		elseif type(import) == "string" and type(default) == "string" then
			if id == "field" then
				if FieldNames[import] then
					new = import
				end
			elseif id ~= "color" or pcall(Color3.fromHex, import) then
				new = import
			end
		elseif type(import) == "boolean" and type(default) == "boolean" then
			new = import
		end

		if Config.Set(id, new, true) then
			table.insert(changed, {
				Id = id,
				Value = new,
				Old = old,
			})
		end
	end

	for _, change in changed do
		task.spawn(Config.RunAction, change.Id, change.Value, change.Old)
	end

	if not loaded_name then
		return Config.SaveConfig(true, true)
	end

	return true, nil
end

local function LoadConfig(name)
	local raw, err = read_config(name, true)

	if raw == nil then
		return false, err
	end

	local ok, err2 = ImportJSON(raw, name)
	if ok then
		local ok_s, err_s = Config.LoadSecrets()
		if not ok_s and err_s then
			warn(err_s)
		end
	end
	return ok, err2
end

return {
	ListConfigs = ListConfigs,
	CreateConfig = CreateConfig,
	DeleteConfig = DeleteConfig,

	DuplicateConfig = DuplicateConfig,
	RenameConfig = RenameConfig,

	SaveToConfig = SaveToConfig,
	ImportJSON = ImportJSON,
	LoadConfig = LoadConfig,
}
end

__ATLAS_MODS["@s/utils/constants/bear_morph"] = function()
local icons = {
	["Brown Bear Morph"] = "rbxassetid://1472425802",
	["Panda Bear Morph"] = "rbxassetid://1472580249",
	["Polar Bear Morph"] = "rbxassetid://1472532912",
	["Mother Bear Morph"] = "rbxassetid://2032949183",
	["Black Bear Morph"] = "rbxassetid://1472491940",
	["Science Bear Morph"] = "rbxassetid://1489734171",
	["Gummy Bear Morph"] = "rbxassetid://1837410537",
}

return icons
end

__ATLAS_MODS["@s/utils/constants/bees"] = function()
-- Canonical Bee Swarm Simulator bee catalog (name + rarity)





local BEES = {
	-- Common
	{ Name = "Basic", Rarity = "Common" },
	-- Rare
	{ Name = "Bomber", Rarity = "Rare" },
	{ Name = "Brave", Rarity = "Rare" },
	{ Name = "Bumble", Rarity = "Rare" },
	{ Name = "Cool", Rarity = "Rare" },
	{ Name = "Hasty", Rarity = "Rare" },
	{ Name = "Looker", Rarity = "Rare" },
	{ Name = "Rad", Rarity = "Rare" },
	{ Name = "Rascal", Rarity = "Rare" },
	{ Name = "Stubborn", Rarity = "Rare" },
	-- Epic
	{ Name = "Bubble", Rarity = "Epic" },
	{ Name = "Bucko", Rarity = "Epic" },
	{ Name = "Commander", Rarity = "Epic" },
	{ Name = "Demo", Rarity = "Epic" },
	{ Name = "Exhausted", Rarity = "Epic" },
	{ Name = "Fire", Rarity = "Epic" },
	{ Name = "Frosty", Rarity = "Epic" },
	{ Name = "Honey", Rarity = "Epic" },
	{ Name = "Rage", Rarity = "Epic" },
	{ Name = "Riley", Rarity = "Epic" },
	{ Name = "Shocked", Rarity = "Epic" },
	-- Legendary
	{ Name = "Baby", Rarity = "Legendary" },
	{ Name = "Carpenter", Rarity = "Legendary" },
	{ Name = "Demon", Rarity = "Legendary" },
	{ Name = "Diamond", Rarity = "Legendary" },
	{ Name = "Lion", Rarity = "Legendary" },
	{ Name = "Music", Rarity = "Legendary" },
	{ Name = "Ninja", Rarity = "Legendary" },
	{ Name = "Shy", Rarity = "Legendary" },
	-- Mythic
	{ Name = "Buoyant", Rarity = "Mythic" },
	{ Name = "Fuzzy", Rarity = "Mythic" },
	{ Name = "Precise", Rarity = "Mythic" },
	{ Name = "Spicy", Rarity = "Mythic" },
	{ Name = "Tadpole", Rarity = "Mythic" },
	{ Name = "Vector", Rarity = "Mythic" },
	-- Event
	{ Name = "Bear", Rarity = "Event" },
	{ Name = "Cobalt", Rarity = "Event" },
	{ Name = "Crimson", Rarity = "Event" },
	{ Name = "Digital", Rarity = "Event" },
	{ Name = "Festive", Rarity = "Event" },
	{ Name = "Gummy", Rarity = "Event" },
	{ Name = "Photon", Rarity = "Event" },
	{ Name = "Puppy", Rarity = "Event" },
	{ Name = "Tabby", Rarity = "Event" },
	{ Name = "Vicious", Rarity = "Event" },
	{ Name = "Windy", Rarity = "Event" },
}

local ALL_NAMES = {}
local RJ_NAMES = {}
local RARITY_BY_NAME = {}

for _, b in BEES do
	table.insert(ALL_NAMES, b.Name)
	RARITY_BY_NAME[b.Name] = b.Rarity
	if b.Rarity ~= "Event" then
		table.insert(RJ_NAMES, b.Name)
	end
end

return {
	List = BEES,
	AllNames = ALL_NAMES,
	RJNames = RJ_NAMES,
	RarityByName = RARITY_BY_NAME,
}
end

__ATLAS_MODS["@s/utils/constants/duped_tokens"] = function()
local icons = {
	--default
	{ Name = "Inspire", Icon = "2000457501" },
	{ Name = "Scratch", Icon = "1104415222" },
	{ Name = "Festive Mark", Icon = "6077288982" },

	--choices
	{ Name = "Blue Boost", Icon = "1442863423" },
	{ Name = "Red Boost", Icon = "1442859163" },
	{ Name = "Haste", Icon = "65867881" },
	{ Name = "Focus", Icon = "1629649299" },
	{ Name = "Melody", Icon = "253828517" },
	{ Name = "Baby Love", Icon = "1472256444" },
	{ Name = "Inflate Balloon", Icon = "8083436978" },
	{ Name = "Surprise Party", Icon = "8083943936" },
	{ Name = "Fuzz Bombs", Icon = "4889322534" },
	{ Name = "Pollen Haze", Icon = "4889470194" },
	{ Name = "Target Practice", Icon = "8173559749" },
	{ Name = "Flame Fuel", Icon = "4528208186" },
	{ Name = "Summon Frog", Icon = "4528414666" },
	{ Name = "Pollen Mark", Icon = "2499540966" },
	{ Name = "Honey Mark", Icon = "2499514197" },
	{ Name = "Mark Surge", Icon = "4528379338" },
	{ Name = "Festive Gift", Icon = "1874564120" },
	{ Name = "Inferno", Icon = "4519549299" },
	{ Name = "Triangulate", Icon = "4519523935" },
	{ Name = "Tornado", Icon = "3582519526" },
}

return icons
end

__ATLAS_MODS["@s/utils/constants/priority_tokens"] = function()
-- Canonical BSS collectible token icons for AutoFarm & Loot priority routing







local tokens = {
	-- High-value loot & currency tokens
	{ Name = "Ticket", Icon = "1674871631", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Royal Jelly", Icon = "1471882621", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Star Jelly", Icon = "2319943273", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Star Treat", Icon = "2028603146", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Atomic Treat", Icon = "4520736128", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Mythic Egg", Icon = "4520739302", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Diamond Egg", Icon = "1471850677", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Gold Egg", Icon = "1471849394", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Silver Egg", Icon = "1471848094", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Micro-Converter", Icon = "2863122826", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Magic Bean", Icon = "2529092020", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Glitter", Icon = "2542899798", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Glue", Icon = "2504978518", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Oil", Icon = "2545746569", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Enzymes", Icon = "2584584968", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Tropical Drink", Icon = "3835877932", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Stinger", Icon = "2314214749", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Cloud Vial", Icon = "3030569073", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Field Dice", Icon = "2863468407", DefaultAutoFarm = false, DefaultLoot = true },
	{ Name = "Smooth Dice", Icon = "8054996680", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Loaded Dice", Icon = "8055428094", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Super Smoothie", Icon = "5144657109", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Turpentine", Icon = "8277901755", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Swirled Wax", Icon = "8277781688", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Caustic Wax", Icon = "8277780065", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Hard Wax", Icon = "8277778300", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Soft Wax", Icon = "8277783113", DefaultAutoFarm = false, DefaultLoot = true },
	{ Name = "Neonberry", Icon = "4483236276", DefaultAutoFarm = false, DefaultLoot = true },
	{ Name = "Bitterberry", Icon = "4483267595", DefaultAutoFarm = false, DefaultLoot = true },
	{ Name = "Moon Charm", Icon = "2306224708", DefaultAutoFarm = false, DefaultLoot = true },
	{ Name = "Gingerbread Bear", Icon = "6087969886", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Snowflake", Icon = "6087969886", DefaultAutoFarm = false, DefaultLoot = true },
	{ Name = "Gumdrops", Icon = "1838129169", DefaultAutoFarm = false, DefaultLoot = true },
	{ Name = "Blue Extract", Icon = "2495936060", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Red Extract", Icon = "2495935291", DefaultAutoFarm = true, DefaultLoot = true },

	-- High-priority ability tokens
	{ Name = "Inspire", Icon = "2000457501", DefaultAutoFarm = true, DefaultLoot = false },
	{ Name = "Baby Love", Icon = "1472256444", DefaultAutoFarm = true, DefaultLoot = false },
	{ Name = "Melody", Icon = "253828517", DefaultAutoFarm = true, DefaultLoot = false },
	{ Name = "Focus", Icon = "1629649299", DefaultAutoFarm = false, DefaultLoot = false },
	{ Name = "Festive Gift", Icon = "1874564120", DefaultAutoFarm = true, DefaultLoot = true },
	{ Name = "Haste", Icon = "65867881", DefaultAutoFarm = false, DefaultLoot = false },
	{ Name = "Rage", Icon = "1442725244", DefaultAutoFarm = false, DefaultLoot = false },
	{ Name = "Target Practice", Icon = "8173559749", DefaultAutoFarm = true, DefaultLoot = false },
	{ Name = "Fuzz Bombs", Icon = "4889322534", DefaultAutoFarm = false, DefaultLoot = false },
	{ Name = "Inflate Balloon", Icon = "8083436978", DefaultAutoFarm = false, DefaultLoot = false },
	{ Name = "Surprise Party", Icon = "8083943936", DefaultAutoFarm = true, DefaultLoot = false },
	{ Name = "Tornado", Icon = "3582519526", DefaultAutoFarm = false, DefaultLoot = false },
}

return tokens
end

__ATLAS_MODS["@s/utils/constants/smiley"] = function()





local Conditions = {
	{ title = "Bear morph", value = "morph" },
	{ title = "Baby love", value = "love" },
	{ title = "Scorching star aura", value = "scorching" },
	{ title = "Inspire", value = "inspire" },
	{ title = "Focus", value = "focus" },
	{ title = "Red boost", value = "red" },
	{ title = "Blue boost", value = "blue" },
	{ title = "Duped tokens in field", value = "duped" },
	{ title = "Marks in field", value = "marks" },
}

return Conditions
end

__ATLAS_MODS["@s/utils/format"] = function()
local suffixes = { "k", "M", "B", "T", "Qd", "Qn", "Sx", "Sp", "O", "N" }

local function FormatNum(num)
	num = math.round(num)

	if num == 0 then
		return "0"
	end

	local magnitude = math.abs(num)
	if magnitude < 1000 then
		return tostring(num)
	end

	local i = 0
	while magnitude >= 1000 do
		i += 1
		magnitude /= 1000
	end

	local sign = if num < 0 then "-" else ""
	local truncated = math.floor(magnitude * 100) / 100
	return `{sign}{truncated}{suffixes[i] or "?"}`
end

local function FormatTime(seconds)
	return string.format(
		"%02i:%02i:%02i",
		math.floor(seconds / 3600),
		math.floor(seconds / 60) % 60,
		math.floor(seconds) % 60
	)
end

return {
	FormatNum = FormatNum,
	FormatTime = FormatTime,
}
end

__ATLAS_MODS["@s/utils/hit"] = function()
local Types = __ATLAS_REQUIRE("@s/types")

return function(items, start_position, end_position)
	local start_x, start_y, start_z = start_position.X, start_position.Y, start_position.Z
	local dx = end_position.X - start_x
	local dy = end_position.Y - start_y
	local dz = end_position.Z - start_z

	local path_dist_sq = dx * dx + dy * dy + dz * dz
	-- stylua: ignore

	for avoid, radius in items do
		local center = if typeof(avoid) == "Vector3" then avoid else avoid.Position
		local radius_sq = radius * radius

		-- Diff between start and avoid center
		local dx_avoid, dy_avoid, dz_avoid = center.X - start_x, center.Y - start_y, center.Z - start_z

		-- If endpos is inside avoidpos range
		local dx_end, dy_end, dz_end = dx_avoid - dx, dy_avoid - dy, dz_avoid - dz
		if dx_end * dx_end + dy_end * dy_end + dz_end * dz_end < radius_sq then return true end

		-- If startpos is inside avoidpos range allow it so player can escape
		local start_dist_sq = dx_avoid * dx_avoid + dy_avoid * dy_avoid + dz_avoid * dz_avoid
		if start_dist_sq <= radius_sq then continue end

		-- If closest point of path is inside range (dont check ends again)
		local dot_product = dx_avoid * dx + dy_avoid * dy + dz_avoid * dz

		if dot_product > 0 and dot_product < path_dist_sq then
			local path_scale = dot_product / path_dist_sq

			local dx_path = dx_avoid - dx * path_scale
			local dy_path = dy_avoid - dy * path_scale
			local dz_path = dz_avoid - dz * path_scale

			if dx_path * dx_path + dy_path * dy_path + dz_path * dz_path < radius_sq then
				return true
			end
		end
	end

	return false
end
end

__ATLAS_MODS["@s/utils/hive_cells"] = function()
-- Shared accessor for Bee Swarm Simulator cache.Honeycomb cells.
-- Verified against ReplicatedStorage/HoneycombFileTools.luau & BeeStats/init.luau:
--   Columns/rows: cache.Honeycomb["x" .. col]["y" .. row]
--   Fields: Type (bee name), Lvl (number), Bond (number), Traits ({ "Gifted", "Radioactive", ... }), Mutas ({ [mutName] = val })

-- Exact cumulative total bond required per level (1..25) from BSS BeeStats/init.luau:5
local LEVEL_BOND_REQS = {
	0,
	10,
	50,
	250,
	1000,
	5000,
	20000,
	80000,
	350000,
	800000,
	2000000,
	4000000,
	8000000,
	15000000,
	30000000,
	150000000,
	600000000,
	2500000000,
	10000000000,
	25000000000,
	500000000000,
	5000000000000,
	100000000000000,
	1000000000000000,
	1e16,
}

local COL_X_KEYS = {}
local COL_STR_KEYS = {}
local X_KEY_TO_NUM = {}
for i = 1, 10 do
	local s = tostring(i)
	local xk = "x" .. s
	COL_X_KEYS[i] = xk
	COL_STR_KEYS[i] = s
	X_KEY_TO_NUM[xk] = i
	X_KEY_TO_NUM[s] = i
end

local ROW_Y_KEYS = {}
local ROW_STR_KEYS = {}
local Y_KEY_TO_NUM = {}
for i = 1, 25 do
	local s = tostring(i)
	local yk = "y" .. s
	ROW_Y_KEYS[i] = yk
	ROW_STR_KEYS[i] = s
	Y_KEY_TO_NUM[yk] = i
	Y_KEY_TO_NUM[s] = i
end

local X_PATTERN = "^x(%d+)$"
local Y_PATTERN = "^y(%d+)$"

local function parse_coord_key(raw, prefix)
	if type(raw) == "number" then
		return raw
	end
	if type(raw) == "string" then
		local fast = if prefix == "x" then X_KEY_TO_NUM[raw] elseif prefix == "y" then Y_KEY_TO_NUM[raw] else nil
		if fast then
			return fast
		end
		local direct = tonumber(raw)
		if direct then
			return direct
		end
		local pattern = if prefix == "x" then X_PATTERN elseif prefix == "y" then Y_PATTERN else `^{prefix}(%d+)$`
		local stripped = raw:match(pattern)
		if stripped then
			return tonumber(stripped)
		end
	end
	return nil
end

local function GetCell(cache, col, row)
	if type(cache) ~= "table" or type(cache.Honeycomb) ~= "table" then
		return nil
	end
	local hc = cache.Honeycomb
	local col_tbl = hc[COL_X_KEYS[col] or `x{col}`] or hc[col] or hc[COL_STR_KEYS[col] or tostring(col)]
	if type(col_tbl) ~= "table" then
		return nil
	end
	return col_tbl[ROW_Y_KEYS[row] or `y{row}`] or col_tbl[row] or col_tbl[ROW_STR_KEYS[row] or tostring(row)]
end

local function ForEachCell(cache, fn)
	if type(cache) ~= "table" or type(cache.Honeycomb) ~= "table" then
		return false
	end
	for col_key, col_tbl in cache.Honeycomb do
		local col = parse_coord_key(col_key, "x")
		if not col or type(col_tbl) ~= "table" then
			continue
		end
		for row_key, cell in col_tbl do
			local row = parse_coord_key(row_key, "y")
			if row and type(cell) == "table" then
				if fn(col, row, cell) == true then
					return true
				end
			end
		end
	end
	return false
end

local function GetBeeType(cell)
	if type(cell) ~= "table" then
		return nil
	end
	if type(cell.Type) == "string" and cell.Type ~= "" then
		return cell.Type
	end
	if type(cell.EL) == "string" and cell.EL ~= "" then
		return cell.EL
	end
	return nil
end

local function HasTrait(cell, trait)
	if type(cell) ~= "table" then
		return false
	end
	if type(cell.Traits) == "table" and table.find(cell.Traits, trait) ~= nil then
		return true
	end
	if trait == "Gifted" then
		return cell.G == true or cell.Gifted == true
	elseif trait == "Radioactive" then
		return cell.Rad == true or cell.Radioactive == true
	end
	return false
end

local function GetMutations(cell)
	if type(cell) ~= "table" then
		return nil
	end
	if type(cell.Mutas) == "table" and next(cell.Mutas) ~= nil then
		return cell.Mutas
	end
	if type(cell.Mut) == "table" and type(cell.Mut[1]) == "string" and type(cell.Mut[2]) == "number" then
		return { [cell.Mut[1]] = cell.Mut[2] }
	end
	return nil
end

local function BondNeededForLevel(cell, target_lvl)
	if type(cell) ~= "table" then
		return 0
	end
	local cur_lvl = if type(cell.Lvl) == "number" then math.clamp(math.floor(cell.Lvl), 1, #LEVEL_BOND_REQS) else 1
	local goal_lvl = math.clamp(math.floor(target_lvl), 1, #LEVEL_BOND_REQS)
	if cur_lvl >= goal_lvl then
		return 0
	end
	local cur_bond = if type(cell.Bond) == "number" then cell.Bond else (LEVEL_BOND_REQS[cur_lvl] or 0)
	local goal_bond = LEVEL_BOND_REQS[goal_lvl] or 0
	return math.max(0, goal_bond - cur_bond)
end

return {
	LevelBondReqs = LEVEL_BOND_REQS,
	GetCell = GetCell,
	ForEachCell = ForEachCell,
	GetBeeType = GetBeeType,
	HasTrait = HasTrait,
	GetMutations = GetMutations,
	BondNeededForLevel = BondNeededForLevel,
}
end

__ATLAS_MODS["@s/utils/leopard-syn"] = function()
--!nocheck
-- https://raw.githubusercontent.com/NotDSF/leopard/main/rbx/leopard-syn.lua
-- I only replaced the \27[ with <font>

local config = { spaces = 4, highlighting = true }
local clonef = clonefunction
local str = string
local gme = game
local sub = clonef(str.sub)
local format = clonef(str.format)
local rep = clonef(str.rep)
local byte = clonef(str.byte)
local match = clonef(str.match)
local getfn = clonef(gme.GetFullName)
local info = clonef(debug.getinfo)
local huge = math.huge -- just like your mother
local Type = clonef(typeof)
local Pairs = clonef(pairs)
local Assert = clonef(assert)
local tostring = clonef(tostring)
local concat = clonef(table.concat)
local getmet = clonef(getmetatable)
local rawget = clonef(rawget)
local rawset = clonef(rawset)
local Tab = rep(" ", config.spaces or 4)
local Serialize

-- Kill me
local DataTypes = {
	Axes = true,
	BrickColor = true,
	CatalogSearchParams = true,
	CFrame = true,
	Color3 = true,
	ColorSequence = true,
	ColorSequenceKeypoint = true,
	DateTime = true,
	DockWidgetPluginGuiInfo = true,
	Enum = true,
	Faces = true,
	Instance = true,
	NumberRange = true,
	NumberSequence = true,
	NumberSequenceKeypoint = true,
	OverlapParams = true,
	PathWaypoint = true,
	PhysicalProperties = true,
	Random = true,
	Ray = true,
	RaycastParams = true,
	RaycastResult = true,
	Rect = true,
	Region3 = true,
	Region3int16 = true,
	TweenInfo = true,
	UDim = true,
	UDim2 = true,
	Vector2 = true,
	Vector2int16 = true,
	Vector3 = true,
	Vector3int16 = true,
}

local function Tostring(obj)
	local mt, r, b = getmet(obj)
	if not mt or Type(mt) ~= "table" then
		return tostring(obj)
	end

	b = rawget(mt, "__tostring")
	rawset(mt, "__tostring", nil)
	r = tostring(obj)
	rawset(mt, "__tostring", b)
	return r
end

local function serializeArgs(...)
	local Serialized = {} -- For performance reasons

	for i, v in Pairs({ ... }) do
		local valueType = Type(v)
		local SerializeIndex = #Serialized + 1
		if valueType == "string" then
			Serialized[SerializeIndex] = format('<font color="#00ff00">"%s"</font>', v)
		elseif valueType == "table" then
			Serialized[SerializeIndex] = Serialize(v, 0)
		else
			Serialized[SerializeIndex] = Tostring(v)
		end
	end

	return concat(Serialized, ", ")
end

local function formatFunction(func)
	if info then -- Creates function prototypes
		local proto = info(func)
		local params = {}

		if proto.nparams then
			for i = 1, proto.nparams do
				params[i] = format("p%d", i)
			end
			if proto.isvararg then
				params[#params + 1] = "..."
			end
		end

		return format(
			'function (%s) --[[ Function Name: "%s" ]] end',
			concat(params, ", "),
			proto.namewhat or proto.name or ""
		)
	end
	return "function () end" -- we cannot create a prototype
end

local function formatString(str)
	local Pos = 1
	local String = {}
	while Pos <= #str do
		local Key = sub(str, Pos, Pos)
		if Key == "\n" then
			String[Pos] = "\\n"
		elseif Key == "\t" then
			String[Pos] = "\\t"
		elseif Key == '"' then
			String[Pos] = '\\"'
		else
			local Code = byte(Key)
			if Code < 32 or Code > 126 then
				String[Pos] = format("\\%d", Code)
			else
				String[Pos] = Key
			end
		end
		Pos = Pos + 1
	end
	return concat(String)
end

-- We can do a little trolling and use this for booleans too
local function formatNumber(numb)
	if numb == huge then
		return "math.huge"
	elseif numb == -huge then
		return "-math.huge"
	end
	return Tostring(numb)
end

local function formatIndex(idx, scope)
	local indexType = Type(idx)
	local finishedFormat = idx

	if indexType == "string" then
		if match(idx, "[^_%a%d]+") then
			finishedFormat =
				format(config.highlighting and '<font color="#00ff00">"%s"</font>' or '"%s"', formatString(idx))
		else
			return idx
		end
	elseif indexType == "table" then
		scope = scope + 1
		finishedFormat = Serialize(idx, scope)
	elseif indexType == "number" or indexType == "boolean" then
		if config.highlighting then
			finishedFormat = format('<font color="#ffff00">%s</font>', formatNumber(idx))
		else
			finishedFormat = formatNumber(idx)
		end
	elseif indexType == "function" then
		finishedFormat = formatFunction(idx)
	elseif indexType == "Instance" then
		finishedFormat = getfn(idx)
	else
		finishedFormat = Tostring(idx)
	end

	return format("[%s]", finishedFormat)
end

Serialize = function(tbl, scope, checked)
	checked = checked or {}

	if checked[tbl] then
		return format('"%s -- recursive table"', Tostring(tbl))
	end

	checked[tbl] = true
	scope = scope or 0

	local Serialized = {} -- For performance reasons
	local scopeTab = rep(Tab, scope)
	local scopeTab2 = rep(Tab, scope + 1)

	local tblLen = 0
	for i, v in Pairs(tbl) do
		local IndexNeeded = tblLen + 1 ~= i
		local formattedIndex = format(IndexNeeded and "%s = " or "", formatIndex(i, scope))
		local valueType = Type(v)
		local SerializeIndex = #Serialized + 1

		if valueType == "string" then -- Could of made it inline but its better to manage types this way.
			Serialized[SerializeIndex] = format(
				config.highlighting and '%s%s<font color="#00ff00">"%s"</font>,\n' or '%s%s"%s",\n',
				scopeTab2,
				formattedIndex,
				formatString(v)
			)
		elseif valueType == "number" or valueType == "boolean" then
			Serialized[SerializeIndex] = format(
				config.highlighting and '%s%s<font color="#ffff00">%s</font>,\n' or "%s%s%s,\n",
				scopeTab2,
				formattedIndex,
				formatNumber(v)
			)
		elseif valueType == "table" then
			Serialized[SerializeIndex] =
				format("%s%s%s,\n", scopeTab2, formattedIndex, Serialize(v, scope + 1, checked))
		elseif valueType == "userdata" then
			Serialized[SerializeIndex] = format("%s%s newproxy(),\n", scopeTab2, formattedIndex)
		elseif valueType == "function" then
			Serialized[SerializeIndex] = format("%s%s%s,\n", scopeTab2, formattedIndex, formatFunction(v))
		elseif valueType == "Instance" then
			Serialized[SerializeIndex] = format("%s%s%s,\n", scopeTab2, formattedIndex, getfn(v))
		elseif DataTypes[valueType] then
			Serialized[SerializeIndex] = format("%s%s%s.new(%s),\n", scopeTab2, formattedIndex, valueType, Tostring(v))
		else
			Serialized[SerializeIndex] = format('%s%s"%s",\n', scopeTab2, formattedIndex, Tostring(v)) -- Unsupported types.
		end

		tblLen = tblLen + 1 -- # messes up with nil values
	end

	-- Remove last comma
	local lastValue = Serialized[#Serialized]
	if lastValue then
		Serialized[#Serialized] = `{sub(lastValue, 0, -3)}\n`
	end

	if tblLen > 0 then
		if scope < 1 then
			return format("{\n%s}", concat(Serialized))
		else
			return format("{\n%s%s}", concat(Serialized), scopeTab)
		end
	else
		return "{}"
	end
end

local Serializer = {}

function Serializer.Serialize(tbl)
	if Type(tbl) ~= "table" then
		error("invalid argument #1 to 'Serialize' (table expected)")
	end
	Assert(Type(tbl) == "table", "")
	return Serialize(tbl)
end

function Serializer.FormatArguments(...)
	return serializeArgs(...)
end

function Serializer.FormatString(str)
	if Type(str) ~= "string" then
		error("invalid argument #1 to 'FormatString' (string expected)")
	end
	return formatString(str)
end

function Serializer.UpdateConfig(options)
	Assert(Type(options) == "table", "invalid argument #1 to 'UpdateConfig' (table expected)")
	config.spaces = options.spaces or 4
	config.highlighting = options.highlighting
	Tab = rep(" ", config.spaces or 4)
end

return Serializer
end

-- Entrypoint: src/main.luau

-- Copyright (C) 2026 Chris12089
-- SPDX-License-Identifier: AGPL-3.0-only

while not game:IsLoaded() do
	task.wait()
end

local Services = __ATLAS_REQUIRE("@s/services")
local Player = Services.LocalPlayer

Services.WaitWhile(function()
	local gui = Player.PlayerGui:FindFirstChild("LoadingScreenGui")
	local message = if gui then gui:FindFirstChild("LoadingMessage") else nil
	return not message or message:IsA("GuiObject") and message.Visible
end, 10)

-- stylua: ignore
if _G.loading then return end
_G.loading = true

local init_ok, init_err = pcall(function()
	if not __ATLAS_REQUIRE("@s/checks/executor_support")() then
		return
	end

	--this also loads other config actions
	local LibraryConfigActions = __ATLAS_REQUIRE("@s/ui_config_actions")
	__ATLAS_REQUIRE("@s/movement/field").Load()

	local ConfigSchema = __ATLAS_REQUIRE("@s/ui_schema")
	local Config = __ATLAS_REQUIRE("@s/core/config")
	Config.GenerateDefaults(ConfigSchema)
	Config.GenerateDefaults(__ATLAS_REQUIRE("@s/ui_modals").Schemas)
	__ATLAS_REQUIRE("@s/utils/autoload").LoadPlayerConfig(__ATLAS_REQUIRE("@s/utils/config").LoadConfig)

	local Title = __ATLAS_REQUIRE("@s/build_title")
	local Library = __ATLAS_REQUIRE("@s/library")(Title)
	Library:Load(ConfigSchema)
	LibraryConfigActions(Library)

	-- Report any BSS schema / upvalue drift directly to Atlas Console
	local Remotes = __ATLAS_REQUIRE("@s/remotes")
	local State = __ATLAS_REQUIRE("@s/state")
	if type(Remotes.CheckCompatibility) == "function" then
		local issues = Remotes.CheckCompatibility()
		if #issues > 0 then
			for _, issue in issues do
				warn(`[Atlas Clean] Compatibility warning: {issue}`)
				if State.Console then
					State.Console.Warn(`Compat: {issue}`)
				end
			end
			if State.Notify then
				State.Notify(
					"BSS Compatibility Check",
					`{#issues} warning(s) logged in Console (possible game update)`,
					{ Type = "warning" }
				)
			end
		end
	end

	-- Warn immediately if BSS HiveView anti-cheat update is live
	if type(Remotes.IsHiveViewActive) == "function" and Remotes.IsHiveViewActive() then
		local hv_msg = "ReplicatedStorage.HiveView detected — Tween & WalkSpeed are reportedly detected; prefer walk-only A*"
		warn(`[Atlas Clean] {hv_msg}`)
		if State.Console then
			State.Console.Warn(`Anti-Cheat: {hv_msg}`)
		end
		local vals = Config.Values
		if State.Notify and (vals["tween_enabled"] == true or vals["tween_farm"] == true or vals["walkspeed_enabled"] == true) then
			State.Notify(
				"BSS HiveView Warning",
				"Tween or WalkSpeed is ON while HiveView is active — disable in Settings -> Movement to stay walk-only safe",
				{ Type = "warning" }
			)
		end
	end

	local ClaimHive = __ATLAS_REQUIRE("@s/checks/hive")
	ClaimHive()

	__ATLAS_REQUIRE("@s/listeners/hooks")
	__ATLAS_REQUIRE("@s/tasks/setup")
	__ATLAS_REQUIRE("@s/tasks").Start()
end)

_G.loading = nil
if not init_ok then
	local msg = `Atlas BSS failed to initialize: {init_err}`
	warn(msg)
	pcall(function()
		Services.StarterGui:SetCore("SendNotification", {
			Title = "Atlas Clean — Init Failed",
			Text = tostring(init_err):sub(1, 180),
			Duration = 12,
		})
	end)
end
