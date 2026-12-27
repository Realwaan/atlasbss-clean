const Types = require("@s/types")
const Config = require("@s/core/config")
const CreateModal = require("@s/library/elements/modal")
const CreateSwitch = require("@s/library/elements/switch")
const CreateSlider = require("@s/library/elements/slider")
const BeequipSchema = require("@s/ui_modals/schema/beequips")

local modal_instance: Frame?
local modal_mode: string?

return function(library: Types.UI, mode: "buy" | "delete")
	if modal_instance then
		const same = modal_mode == mode
		modal_instance:Destroy()
		modal_instance = nil
		modal_mode = nil
		if same then return end
	end

	const is_buy = mode == "buy"
	const key = if is_buy then "beequips_to_buy" else "discard_beequips"
	const title = if is_buy then "Dapper Shop — Beequips To Buy" else "Auto Delete Beequips"
	const modal = CreateModal(library.Screen, library.Main, title)
	modal_instance = modal.Instance
	modal_mode = mode

	const box = modal.Box
	const search = box.TextBox
	const switches: { [GuiObject]: string } = {}
	const updates: { [string]: (Types.ConfigValue) -> () } = {}

	if not is_buy then
		const cur_pot = Config.Values["bq_del_max_pot"]
		CreateSlider(box, "Max Potential To Delete (★)", "bq_del_max_pot", 1, 5, if type(cur_pot) == "number" then cur_pot else 3, function(id, val)
			Config.Set(id, val)
		end)
	end

	const folder = BeequipSchema.Children[1]
	const dd = if folder and folder.Children then folder.Children[1] else nil
	const names = if dd and dd.Kind == "dropdown" and dd.Values then dd.Values else {}
	const saved = Config.Values[key]

	for _, name in names do
		const sw_id = `{key}_{name}`
		const enabled = type(saved) == "table" and saved[name] == true
		const sw = CreateSwitch(box, name, sw_id, enabled, function(_id, value)
			const cur = Config.Values[key]
			const updated = if type(cur) == "table" then table.clone(cur) else {}
			updated[name] = if value then true else nil
			Config.Set(key, updated)
		end)
		updates[name] = Config.GetUpdateEvent(sw_id)
		switches[sw] = string.lower(name)
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		const q = string.lower(search.Text)
		for sw, label in switches do
			sw.Visible = string.find(label, q, 1, true) ~= nil
		end
	end)

	const unsub = Config.Subscribe(key, function(value)
		if type(value) == "table" then
			for name, update in updates do
				update(value[name] == true)
			end
		end
	end)

	modal.Instance.Destroying:Once(function()
		if modal_instance == modal.Instance then
			modal_instance = nil
			modal_mode = nil
		end
		unsub()
	end)
end