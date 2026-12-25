const Types = require("@s/types")
const Config = require("@s/core/config")
const CreateModal = require("@s/library/elements/modal")
const CreateSwitch = require("@s/library/elements/switch")
const CreateSlider = require("@s/library/elements/slider")
const HiveSchema = require("@s/ui_modals/schema/hive")

const MUTATION_LABELS: { [string]: string } = {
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

local modal_instance: Frame?

return function(library: Types.UI)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	const modal = CreateModal(library.Screen, library.Main, "Configure Bee Mutations")
	modal_instance = modal.Instance

	const box = modal.Box
	const search = box.TextBox
	const switches: { [GuiObject]: string } = {}
	const updates: { [string]: (Types.ConfigValue) -> () } = {}

	const cur_min = Config.Values["hive_mutations_min_val"]
	CreateSlider(box, "Minimum Mutation Value", "hive_mutations_min_val", 0, 100, if type(cur_min) == "number" then cur_min else 10, function(id, val)
		Config.Set(id, val)
	end)

	const saved = Config.Values["hive_mutations_types"]
	const folder = HiveSchema.Children[1]
	const dd = if folder and folder.Children then folder.Children[3] else nil
	const muts = if dd and dd.Kind == "dropdown" and dd.Values then dd.Values else {}

	for _, mkey in muts do
		const label = MUTATION_LABELS[mkey] or mkey
		const sw_id = `hive_mut_{mkey}`
		const enabled = type(saved) == "table" and saved[mkey] == true
		const sw = CreateSwitch(box, label, sw_id, enabled, function(_id, value)
			const cur = Config.Values["hive_mutations_types"]
			const updated = if type(cur) == "table" then table.clone(cur) else {}
			updated[mkey] = if value then true else nil
			Config.Set("hive_mutations_types", updated)
		end)
		updates[mkey] = Config.GetUpdateEvent(sw_id)
		switches[sw] = string.lower(label .. " " .. mkey)
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		const q = string.lower(search.Text)
		for sw, label in switches do
			sw.Visible = string.find(label, q, 1, true) ~= nil
		end
	end)

	const unsub = Config.Subscribe("hive_mutations_types", function(value)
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