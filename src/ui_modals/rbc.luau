const Types = require("@s/types")
const Config = require("@s/core/config")
const CreateModal = require("@s/library/elements/modal")
const CreateSwitch = require("@s/library/elements/switch")
const RbcSchema = require("@s/ui_modals/schema/rbc")

const MODE_META: { [string]: { Title: string, Key: string, Index: number } } = {
	bees = { Title = "RBC Bee Priority", Key = "rbc_bee_priority", Index = 1 },
	upgrades = { Title = "RBC Custom Upgrades", Key = "rbc_custom_upgrades", Index = 2 },
	materials = { Title = "RBC Materials", Key = "rbc_materials_list", Index = 3 },
}

local modal_instance: Frame?
local modal_mode: string?

return function(library: Types.UI, mode: "bees" | "upgrades" | "materials")
	if modal_instance then
		const same = modal_mode == mode
		modal_instance:Destroy()
		modal_instance = nil
		modal_mode = nil
		if same then return end
	end

	const meta = MODE_META[mode] or MODE_META.bees
	const modal = CreateModal(library.Screen, library.Main, meta.Title)
	modal_instance = modal.Instance
	modal_mode = mode

	const box = modal.Box
	const search = box.TextBox
	const switches: { [GuiObject]: string } = {}
	const updates: { [string]: (Types.ConfigValue) -> () } = {}

	const folder = RbcSchema.Children[1]
	const dd = if folder and folder.Children then folder.Children[meta.Index] else nil
	const values = if dd and dd.Kind == "dropdown" and dd.Values then dd.Values else {}
	const saved = Config.Values[meta.Key]

	for _, name in values do
		const sw_id = `{meta.Key}_{name}`
		const enabled = type(saved) == "table" and saved[name] == true
		const sw = CreateSwitch(box, name, sw_id, enabled, function(_id, value)
			const cur = Config.Values[meta.Key]
			const updated = if type(cur) == "table" then table.clone(cur) else {}
			updated[name] = if value then true else nil
			Config.Set(meta.Key, updated)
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

	const unsub = Config.Subscribe(meta.Key, function(value)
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