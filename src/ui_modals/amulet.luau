const Types = require("@s/types")
const Config = require("@s/core/config")
const Utils = require("@s/library/utils")
const ShowIf = require("@s/library/show_if")
const CreateModal = require("@s/library/elements/modal")
const CreateFolder = require("@s/library/elements/folder")
const CreateSlider = require("@s/library/elements/slider")
const CreateSwitch = require("@s/library/elements/switch")
const AmuletSchema = require("@s/ui_modals/schema/amulet")

const TITLE_MAP: { [string]: string } = {
	kb = "King Beetle Amulet Filter",
	snail = "Shell Amulet Filter",
	ant = "Ant Amulet Filter",
	star = "Star Amulet Filter",
	cog = "Cog Amulet Filter",
}

local modal_instance: Frame?
local modal_mode: string?

return function(library: Types.UI, kind: string)
	if modal_instance then
		const same = modal_mode == kind
		modal_instance:Destroy()
		modal_instance = nil
		modal_mode = nil
		if same then return end
	end

	const title = TITLE_MAP[kind] or "Amulet Filter"
	const modal = CreateModal(library.Screen, library.Main, title)
	modal_instance = modal.Instance
	modal_mode = kind

	const box = modal.Box
	const search = box.TextBox
	const switches: { [GuiObject]: string } = {}
	const unsubscribes: { () -> () } = {}

	const min_id = `amulet_cfg_{kind}_min_stats`
	const cur_min = Config.Values[min_id]
	CreateSlider(box, "Minimum Matched Stats", min_id, 0, 5, if type(cur_min) == "number" then cur_min else 2, function(id, val)
		Config.Set(id, val)
	end)

	const target_folder_title = if kind == "kb"
		then "King Beetle Amulet"
		elseif kind == "snail" then "Shell Amulet"
		elseif kind == "ant" then "Ant Amulet"
		elseif kind == "star" then "Star Amulet"
		else "Cog Amulet"

	local folder_def: any = nil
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
				const sub = CreateFolder(nil, item.Title, box, nil, if order == 2 then { Enabled = true } else nil)
				sub.Instance.BackgroundColor3 = Utils.ModalTabsBackColor
				sub.Instance.LayoutOrder = order

				const key = item.ID
				const saved = Config.Values[key]
				const updates: { [string]: (Types.ConfigValue) -> () } = {}

				for _, choice in item.Values do
					const sw_id = `{key}_{choice}`
					const enabled = type(saved) == "table" and saved[choice] == true
					const sw = CreateSwitch(sub.Box, choice, sw_id, enabled, function(_id, value)
						const cur = Config.Values[key]
						const updated = if type(cur) == "table" then table.clone(cur) else {}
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
		const q = string.lower(search.Text)
		for sw, label in switches do
			ShowIf.SetVisible(sw, string.find(label, q, 1, true) ~= nil, false)
		end
	end)

	modal.Instance.Destroying:Once(function()
		if modal_instance == modal.Instance then
			modal_instance = nil
			modal_mode = nil
		end
		for _, unsub in unsubscribes do
			unsub()
		end
	end)
end