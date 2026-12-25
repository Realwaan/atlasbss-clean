const Types = require("@s/types")
const Config = require("@s/core/config")
const CreateModal = require("@s/library/elements/modal")
const CreateSwitch = require("@s/library/elements/switch")
const RewardsSchema = require("@s/ui_modals/schema/planters_rewards")

local modal_instance: Frame?

return function(library: Types.UI)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	const modal = CreateModal(library.Screen, library.Main, "Planter Monthly Wax Rewards")
	modal_instance = modal.Instance

	const box = modal.Box
	const search = box.TextBox
	const switches: { [GuiObject]: string } = {}
	const updates: { [string]: (Types.ConfigValue) -> () } = {}

	const saved = Config.Values["planters_rewards_targets"]
	const folder = RewardsSchema.Children[1]
	const dropdown = if folder and folder.Children then folder.Children[1] else nil
	const values = if dropdown and dropdown.Kind == "dropdown" and dropdown.Values then dropdown.Values else {}

	for _, name in values do
		const item_id = `planters_rewards_target_{name}`
		const enabled = type(saved) == "table" and saved[name] == true

		const sw = CreateSwitch(box, name, item_id, enabled, function(_id, value)
			const cur = Config.Values["planters_rewards_targets"]
			const updated = if type(cur) == "table" then table.clone(cur) else {}
			updated[name] = if value then true else nil
			Config.Set("planters_rewards_targets", updated)
		end)

		updates[name] = Config.GetUpdateEvent(item_id)
		switches[sw] = string.lower(name)
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		const q = string.lower(search.Text)
		for sw, label in switches do
			sw.Visible = string.find(label, q, 1, true) ~= nil
		end
	end)

	const unsubscribe = Config.Subscribe("planters_rewards_targets", function(value)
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