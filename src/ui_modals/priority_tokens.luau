const Types = require("@s/types")
const Config = require("@s/core/config")
const Utils = require("@s/library/utils")
const ShowIf = require("@s/library/show_if")
const CreateModal = require("@s/library/elements/modal")
const CreateFolder = require("@s/library/elements/folder")
const CreateSwitch = require("@s/library/elements/switch")
const PriorityTokens = require("@s/utils/constants/priority_tokens")

local modal_instance: Frame?

return function(library: Types.UI)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	const modal = CreateModal(library.Screen, library.Main, "Priority Tokens")
	modal_instance = modal.Instance

	const box = modal.Box
	const search = box.TextBox

	const switches: { [GuiObject]: string } = {}
	const unsubscribes: { () -> () } = {}

	const sections = {
		{ Title = "AutoFarm Priority", Key = "priority_autofarm_tokens", Enabled = true },
		{ Title = "Loot Priority", Key = "priority_loot_tokens", Enabled = false },
	}

	for idx, sec in sections do
		const folder = CreateFolder(nil, sec.Title, box, nil, if sec.Enabled then { Enabled = true } else nil)
		folder.Instance.BackgroundColor3 = Utils.ModalTabsBackColor
		folder.Instance.LayoutOrder = idx

		const saved = Config.Values[sec.Key]
		const updates: { [string]: (Types.ConfigValue) -> () } = {}

		for _, entry in PriorityTokens do
			const name = entry.Name
			const item_id = `{sec.Key}_{name}`
			const enabled = type(saved) == "table" and saved[name] == true

			const sw = CreateSwitch(folder.Box, name, item_id, enabled, function(_id, value)
				const cur = Config.Values[sec.Key]
				const updated = if type(cur) == "table" then table.clone(cur) else {}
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
		const query = string.lower(search.Text)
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