const Types = require("@s/types")
const State = require("@s/state")
const HttpService = require("@s/services").HttpService

export type ConfigValue = boolean | number | string | { [string]: boolean? }
export type ActionCallback = (new: ConfigValue?, old: ConfigValue?) -> ()

export type ConfigEvents = {
	Update: ((value: ConfigValue) -> ())?,
	Listeners: { (value: ConfigValue) -> ()? },
	DropdownClose: (() -> ())?,
}

const StateConfig: { [string]: ConfigValue? } = {}
const Defaults: { [string]: ConfigValue? } = {}
const Sliders: { [string]: Types.SchemaSlider? } = {}
const Actions: { [string]: ActionCallback? } = {}
const Events: { [string]: ConfigEvents? } = {}

--- Keys excluded from config export/import and stored separately in `atlas/_secrets.json`
--- so sharing exported JSON or config files never exposes credentials or discard lists.
const EXCLUDED_FROM_EXPORT: { [string]: boolean? } = {
	webhook_url = true,
	webhook_graph_url = true,
	webhook_disconnect_id = true,
	dashboard_key = true,
	discard_stickers = true,
	discard_beequips = true,
}

const SECRETS_PATH = "atlas/_secrets.json"
local secrets_load_failed = false

const function values_equal(a: ConfigValue?, b: ConfigValue?): boolean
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

const function GetSliderValue(value: number, min: number, max: number, step: number?): number
	const clamped = math.clamp(value, min, max)
	const rounded = if step then math.floor(clamped / step + 0.5) * step else math.floor(clamped)
	return math.clamp(rounded, min, max)
end

const function GenerateDefaults(schema: Types.Schema)
	for _, tab in schema do
		const folders: { Types.SchemaFolder } = {}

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
				local id: string
				local default: ConfigValue?

				if item.Kind == "slider" then
					id = item.ID
					Sliders[id] = item

					const val = item.Default or item.Min
					const step = if item.Options then item.Options.Step else nil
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

const function Export(include_excluded: boolean?)
	const config = {}

	for id, default in Defaults do
		if not include_excluded and EXCLUDED_FROM_EXPORT[id] then
			continue
		end

		const current = StateConfig[id]

		if not values_equal(current, default) then
			config[id] = current
		end
	end

	-- Empty Luau tables may encode as arrays. Config imports expect objects.
	return if next(config) == nil then "{}" else HttpService:JSONEncode(config)
end

const function SaveSecrets(): (boolean, string?)
	if secrets_load_failed then
		return false, "Private settings could not be loaded. Repair the file and reload before saving."
	end
	const secrets = {}
	for id in EXCLUDED_FROM_EXPORT do
		const default = Defaults[id]
		const current = StateConfig[id]
		if default ~= nil and not values_equal(current, default) then
			secrets[id] = current
		end
	end

	const ok, err = pcall(function()
		-- stylua: ignore
		if not isfolder("atlas") then makefolder("atlas") end
		writefile(SECRETS_PATH, HttpService:JSONEncode(secrets))
	end)

	return ok, if ok then nil else tostring(err)
end

const function notify_widgets(id: string, value: ConfigValue)
	const events_map = Events[id]

	if events_map then
		-- stylua: ignore start
		const update = events_map.Update
		if update then update(value) end
		-- stylua: ignore end

		-- A listener can remove itself or open a replacement widget during an update.
		if #events_map.Listeners > 0 then
			for _, listener in table.clone(events_map.Listeners) do
				listener(value)
			end
		end
	end
end

const function LoadSecrets(): (boolean, string?)
	const ok, decoded = pcall(function()
		if not isfile(SECRETS_PATH) then return {} end
		const raw = readfile(SECRETS_PATH)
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
		const default = Defaults[id]
		if default ~= nil then
			const value = if not secrets_load_failed and decoded[id] ~= nil then decoded[id] else default
			if not values_equal(StateConfig[id], value) then
				StateConfig[id] = value
				notify_widgets(id, value)
			end
		end
	end
	if secrets_load_failed then return false, "Failed to load private settings. The original file was preserved." end
	return true, nil
end

const function ValidateName(name: string): (boolean, string?)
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

const function WriteConfig(name: string, contents: string?): (boolean, string?)
	const valid, reason = ValidateName(name)
	if not valid then
		return false, reason
	end

	const ok, err = pcall(function()
		-- stylua: ignore
		if not isfolder("atlas") then makefolder("atlas") end
		writefile(`atlas/{name}.json`, contents or Export(false))
	end)

	return ok, if ok then nil else tostring(err)
end

local pending_save: thread?
local changed = false

const function SaveConfig(now: boolean?, force: boolean?): (boolean, string?)
	if pending_save then
		task.cancel(pending_save)
		pending_save = nil
	end

	if now then
		-- stylua: ignore start
		changed = changed or force == true
		if not changed then return true, nil end

		const ok, err = WriteConfig(State.ActiveConfig)
		if not ok then return false, err end
		-- Keep ordinary profiles usable while a damaged private file is protected.
		if not secrets_load_failed then
			const ok_s, err_s = SaveSecrets()
			if not ok_s then return false, err_s end
		end
		changed = false
	else
		changed = true
		pending_save = task.delay(1, function()
			pending_save = nil
			const ok, err = SaveConfig(true)

			if not ok and err then
				const notify = State.Notify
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

const function RunAction(id: string, value: ConfigValue?, old: ConfigValue?)
	-- stylua: ignore start
	const action = Actions[id]
	if not action then
		if value == nil and old == nil and State.Notify then
			State.Notify("Action unavailable", `No action is registered for {id} in this build.`, { Type = "warning" })
		end
		return
	end
	-- stylua: ignore end

	const ok, err = pcall(action, value, old)

	if not ok then
		const notify = State.Notify
		if notify then
			notify(`Action Failed: {id}`, tostring(err), { Type = "error" })
		else
			warn(`Config action failed for {id}: {err}`)
		end
	end
end

--- `silent = true` skips calling the action and automatic save but still updates the UI.
const function Set(id: string, value: ConfigValue, silent: boolean?): boolean
	const old = StateConfig[id]
	if secrets_load_failed and EXCLUDED_FROM_EXPORT[id] then
		const events = Events[id]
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
	notify_widgets(id, value)

	if not silent then
		RunAction(id, value, old)

		if Defaults[id] ~= nil then
			SaveConfig()
		end
	end
	return true
end

const function GetUpdateEvent(id: string): ((value: ConfigValue) -> ())?
	const events_map = Events[id]
	return events_map and events_map.Update
end

const function GetEvents(id: string): ConfigEvents
	local events_map = Events[id]
	if events_map then
		return events_map
	else
		const new: ConfigEvents = { Listeners = {} }
		Events[id] = new
		return new
	end
end

const function BindUpdate(instance: Instance, id: string, update: (ConfigValue) -> ())
	const events = GetEvents(id)
	events.Update = update

	instance.Destroying:Once(function()
		if events.Update == update then
			events.Update = nil
		end
	end)
end

const function OnChange(id: string, fn: ActionCallback)
	Actions[id] = fn
end

const function Subscribe(id: string, fn: (value: ConfigValue) -> ())
	const listeners = GetEvents(id).Listeners
	table.insert(listeners, fn)

	return function()
		const index = table.find(listeners, fn)
		if index then
			table.remove(listeners, index)
		end
	end
end

return {
	State = StateConfig :: Types.StateConfig,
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
