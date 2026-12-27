const State = require("@s/state")
const Config = require("@s/core/config")

const Autoload = require("@s/utils/autoload")
const FieldNames = require("@s/movement/field").FieldNames
const HttpService = require("@s/services").HttpService

const StateConfig = Config.Values
const Defaults = Config.Defaults
const Sliders = Config.Sliders

const WriteConfig = Config.WriteConfig
const validate_name = Config.ValidateName
const DEFAULT = "default"

const function ListConfigs(): { string }
	const ok_dir, found = pcall(isfolder, "atlas")
	if not ok_dir or not found then
		return { DEFAULT }
	end

	-- stylua: ignore start
	const ok, files = pcall(listfiles, "atlas")
	if not ok or type(files) ~= "table" then return { DEFAULT } end
	-- stylua: ignore end

	const names = {}
	for _, path in files do
		if type(path) ~= "string" then continue end
		const name = path:match("([^/\\]+)%.json$")
		if name and validate_name(name) then
			table.insert(names, name)
		end
	end

	if #names == 0 then
		table.insert(names, DEFAULT)
	end

	return names
end

const function CreateConfig(name: string): (boolean, string?)
	-- stylua: ignore start
	const ok, err = validate_name(name)
	if not ok then return false, err end

	const checked, exists = pcall(isfile, `atlas/{name}.json`)
	if not checked then return false, "Cannot check config file" end
	if exists then
		return false, "Config already exists"
	end

	const ok2, err2 = WriteConfig(name, "{}")
	if not ok2 then return false, err2 end

	State.SelectedConfig = name
	return true, nil
end

const function DeleteConfig(name: string): (boolean, string?)
	const valid, reason = validate_name(name)
	if not valid then return false, reason end

	if name:lower() == State.ActiveConfig:lower() then
		return false, "Cannot delete the active config"
	end

	-- stylua: ignore start
	const path = `atlas/{name}.json`
	const checked, exists = pcall(isfile, path)
	if not checked or not exists then return false, "Config file not found" end

	const ok, err = Autoload.Redirect(name, State.ActiveConfig)
	if not ok then return false, err end

	State.SelectedConfig = State.ActiveConfig
	return true, nil
end

const function read_config(name: string, save: boolean): (string?, string?)
	const valid, reason = validate_name(name)
	if not valid then return nil, reason end

	-- stylua: ignore start
	const path = `atlas/{name}.json`
	const checked, exists = pcall(isfile, path)
	if not checked or not exists then return nil, "Config file not found" end
	-- stylua: ignore end

	if save then
		-- stylua: ignore start
		const saved, err = Config.SaveConfig(true)
		if not saved then return nil, err end
	end

	-- stylua: ignore start
	const ok, raw = pcall(readfile, path)
	if not ok then return nil, `Failed to read config file: {raw}` end
	-- stylua: ignore end

	return raw, nil
end

const function copy_config(name: string, new_name: string): (boolean, string?)
	const raw, err = read_config(name, name:lower() == State.ActiveConfig:lower())

	if raw == nil then
		return false, err
	end

	return WriteConfig(new_name, raw)
end

const function DuplicateConfig(name: string): (boolean, string?)
	const valid, reason = validate_name(name)
	if not valid then return false, reason end

	local new_name = `{name}_copy`
	local index = 1
	while true do
		const allowed, err = validate_name(new_name)
		if not allowed then return false, err end
		const checked, exists = pcall(isfile, `atlas/{new_name}.json`)
		if not checked then return false, "Cannot check config file" end
		if not exists then break end
		index += 1
		new_name = `{name}_copy{index}`
	end

	-- stylua: ignore start
	const ok, err = copy_config(name, new_name)
	if not ok then return false, err end

	State.SelectedConfig = new_name
	return true, nil
end

const function RenameConfig(old_name: string, new_name: string): (boolean, string?)
	const valid, reason = validate_name(old_name)
	if not valid then return false, reason end

	-- stylua: ignore start
	const ok, err = validate_name(new_name)
	if not ok then return false, err end

	const path = `atlas/{new_name}.json`
	const checked, exists = pcall(isfile, path)
	if not checked then return false, "Cannot check config file" end
	if exists or old_name:lower() == new_name:lower() then
		return false, "Config already exists"
	end

	const ok2, err2 = copy_config(old_name, new_name)
	if not ok2 then return false, err2 end

	const ok3, err3, keep_copy = Autoload.Redirect(old_name, new_name)
	if not ok3 then
		if not keep_copy and not pcall(delfile, path) then
			return false, `{err3} (could not remove {new_name} copy)`
		end
		return false, err3
	end

	if State.ActiveConfig:lower() == old_name:lower() then
		State.ActiveConfig = new_name
	end

	State.SelectedConfig = new_name
	return true, nil
end

const function SaveToConfig(name: string): (boolean, string?)
	const valid, reason = validate_name(name)
	if not valid then return false, reason end

	const checked, exists = pcall(isfile, `atlas/{name}.json`)
	if not checked or not exists then
		return false, "Config file not found"
	end

	return WriteConfig(name)
end

--- Replaces loaded config when pasting json into textbox.
--- If called from LoadConfig then old config is already saved.
const function ImportJSON(json_string: string, loaded_name: string?): (boolean, string?)
	-- stylua: ignore start
	-- Older local profiles may contain [] when all settings were at defaults.
	const legacy_empty = loaded_name ~= nil and json_string:match("^%s*%[%s*%]%s*$") ~= nil
	if not legacy_empty and not json_string:match("^%s*{") then
		return false, "Expected a JSON object containing settings"
	end
	const ok, content = pcall(HttpService.JSONDecode, HttpService, json_string)
	if not ok or type(content) ~= "table" then return false, "Invalid config JSON" end
	-- stylua: ignore end

	if not next(content) and not legacy_empty and not json_string:match("^%s*{%s*}%s*$") then
		return false, "No settings in config"
	end
	if next(content) then
		local recognized = false
		for id, value in content do
			const default = Defaults[id]
			if default ~= nil and not Config.ExcludedFromExport[id] then
				recognized = true
				if type(default) == "number" then
					-- Older numeric text boxes saved strings.
					const numeric = if type(value) == "string" and not Sliders[id] then tonumber(value) else value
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
		const valid, reason = validate_name(loaded_name)
		if not valid then return false, reason end
		State.ActiveConfig = loaded_name
	end

	const changed: {
		{
			Id: string,
			Value: Config.ConfigValue,
			Old: Config.ConfigValue?,
		}
	} = {}

	for id, default in Defaults do
		if Config.ExcludedFromExport[id] then
			continue
		end

		const old = StateConfig[id]
		const import: unknown = content[id]
		local new = default

		if type(import) == "table" and type(default) == "table" then
			const selected: { [string]: boolean? } = {}

			for key, value in import do
				if type(key) == "string" and value == true then
					selected[key] = true
				end
			end

			new = selected
		elseif type(import) == "number" and type(default) == "number" and math.abs(import) < math.huge then
			const slider = Sliders[id]
			if slider then
				const step = if slider.Options then slider.Options.Step else nil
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

const function LoadConfig(name: string): (boolean, string?)
	const raw, err = read_config(name, true)

	if raw == nil then
		return false, err
	end

	const ok_s, err_s = Config.LoadSecrets()
	if not ok_s and err_s then
		warn(err_s)
	end
	const ok, err2 = ImportJSON(raw, name)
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
