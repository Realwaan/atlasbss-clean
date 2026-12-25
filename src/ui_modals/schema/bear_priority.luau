const UI = require("@s/ui_schema/builder")

const BEARS = {
	{ Name = "Bee Bear", Key = "beebear" },
	{ Name = "Spirit Bear", Key = "spiritbear" },
	{ Name = "Gummy Bear", Key = "gummybear" },
	{ Name = "Onett", Key = "onett" },
	{ Name = "Dapper Bear", Key = "dapperbear" },
	{ Name = "Science Bear", Key = "sciencebear" },
	{ Name = "Black Bear", Key = "blackbear" },
	{ Name = "Mother Bear", Key = "motherbear" },
	{ Name = "Panda Bear", Key = "pandabear" },
	{ Name = "Brown Bear", Key = "brownbear" },
	{ Name = "Polar Bear", Key = "polarbear" },
	{ Name = "Bucko Bee", Key = "buckobee" },
	{ Name = "Riley Bee", Key = "rileybee" },
	{ Name = "Honey Bee", Key = "honeybee" },
}

const items = {}
for idx, bear in BEARS do
	table.insert(items, UI.Slider(bear.Name, `quest_bear_prio_{bear.Key}`, 1, #BEARS, idx))
end

return UI.Tab("Bear Priority", "", {
	UI.Folder("Bear Priority (1 = Highest)", items),
})