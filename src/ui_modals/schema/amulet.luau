const UI = require("@s/ui_schema/builder")

const STAT_CHOICES = {
	"Pollen",
	"Blue Pollen",
	"Red Pollen",
	"White Pollen",
	"Pollen From Bees",
	"Critical Chance",
	"Critical Power",
	"Instant Conversion",
	"Convert Rate",
	"Bee Ability Rate",
	"Bee Attack",
	"Bamboo Field Pollen",
	"Blue Flower Field Pollen",
	"Cactus Field Pollen",
	"Clover Field Pollen",
	"Coconut Field Pollen",
	"Dandelion Field Pollen",
	"Mountain Top Field Pollen",
	"Mushroom Field Pollen",
	"Pepper Patch Pollen",
	"Pine Tree Forest Pollen",
	"Pineapple Patch Pollen",
	"Pumpkin Patch Pollen",
	"Rose Field Pollen",
	"Spider Field Pollen",
	"Strawberry Field Pollen",
	"Stump Field Pollen",
	"Sunflower Field Pollen",
	"Goo",
	"Goo Conversion",
	"Movement Collection",
}

const STAR_PASSIVES = {
	"Pop Star",
	"Scorching Star",
	"Gummy Star",
	"Guiding Star",
	"Star Saw",
	"Star Shower",
}

const KINDS = {
	{ Key = "kb", Title = "King Beetle Amulet" },
	{ Key = "snail", Title = "Shell Amulet" },
	{ Key = "ant", Title = "Ant Amulet" },
	{ Key = "star", Title = "Star Amulet" },
	{ Key = "cog", Title = "Cog Amulet" },
}

const folders = {}
for _, k in KINDS do
	const children = {
		UI.Slider("Minimum Matched Stats", `amulet_cfg_{k.Key}_min_stats`, 0, 5, 2),
		UI.Dropdown("Wanted Stats", `amulet_cfg_{k.Key}_stats`, STAT_CHOICES, {}, { Multiple = true }),
	}
	if k.Key == "star" then
		table.insert(
			children,
			UI.Dropdown("Wanted Passives", `amulet_cfg_{k.Key}_passives`, STAR_PASSIVES, {}, { Multiple = true })
		)
	end
	table.insert(folders, UI.Folder(k.Title, children))
end

return UI.Tab("Amulet Filters", "", folders)