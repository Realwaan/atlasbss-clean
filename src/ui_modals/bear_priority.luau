const Types = require("@s/types")
const Config = require("@s/core/config")
const CreateModal = require("@s/library/elements/modal")
const CreateSlider = require("@s/library/elements/slider")
const BearSchema = require("@s/ui_modals/schema/bear_priority")

local modal_instance: Frame?

return function(library: Types.UI)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	const modal = CreateModal(library.Screen, library.Main, "Quest Bear Priority (1 = Highest)")
	modal_instance = modal.Instance

	const box = modal.Box
	const search = box.TextBox
	const rows: { [GuiObject]: string } = {}

	const folder = BearSchema.Children[1]
	if folder and folder.Children then
		for _, item in folder.Children do
			if item.Kind == "slider" then
				const cur = Config.Values[item.ID]
				const val = if type(cur) == "number" then cur else (item.Default or item.Min)
				const row = CreateSlider(box, item.Title, item.ID, item.Min, item.Max, val, function(id, value)
					Config.Set(id, value)
				end)
				rows[row] = string.lower(item.Title)
			end
		end
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		const q = string.lower(search.Text)
		for row, label in rows do
			row.Visible = string.find(label, q, 1, true) ~= nil
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
	end)
end