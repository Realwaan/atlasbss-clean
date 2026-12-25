const Types = require("@s/types")
const Config = require("@s/core/config")
const Remotes = require("@s/remotes")
const Utils = require("@s/library/utils")
const CreateModal = require("@s/library/elements/modal")

local modal_instance: Frame?

return function(library: Types.UI)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	const modal = CreateModal(library.Screen, library.Main, "Select Hive Bee Slot (5x10)")
	modal_instance = modal.Instance

	const box = modal.Box
	box.TextBox:Destroy()

	const ok, cache = pcall(Remotes.Cache)
	const honeycomb = if ok and type(cache) == "table" and type(cache.Honeycomb) == "table" then cache.Honeycomb else {}

	const grid = Instance.new("Frame")
	grid.AutomaticSize = Enum.AutomaticSize.XY
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, 0, 0, 0)
	grid.Parent = box

	const layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(92, 34)
	layout.CellPadding = UDim2.fromOffset(4, 4)
	layout.FillDirectionMaxCells = 5
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	const buttons: { { Btn: TextButton, Col: number, Row: number } } = {}

	const function refresh_selection()
		const sel_c = Config.Values["hive_slot_col"] or 1
		const sel_r = Config.Values["hive_slot_row"] or 1
		for _, entry in buttons do
			const is_sel = entry.Col == sel_c and entry.Row == sel_r
			entry.Btn.BackgroundColor3 = if is_sel then Utils.OriginalColor else Utils.ModalTabsBackColor
		end
	end

	local order = 0
	for row = 10, 1, -1 do
		for col = 1, 5 do
			order += 1
			const col_tbl = honeycomb[col] or honeycomb[tostring(col)]
			const cell = if type(col_tbl) == "table" then (col_tbl[row] or col_tbl[tostring(row)]) else nil
			const bee_name = if type(cell) == "table" and type(cell.EL) == "string" then cell.EL else "Empty"
			const lvl = if type(cell) == "table" and type(cell.Lvl) == "number" then ` L{cell.Lvl}` else ""
			const gifted = if type(cell) == "table" and (cell.G == true or cell.Gifted == true) then "★" else ""

			const btn = Instance.new("TextButton")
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