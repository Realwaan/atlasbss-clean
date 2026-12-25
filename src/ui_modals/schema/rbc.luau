const UI = require("@s/ui_schema/builder")
const Bees = require("@s/utils/constants/bees")

const RBC_UPGRADE_CATALOG = {
	"Bit By Bit",
	"Blue Upgrade",
	"Red Upgrade",
	"White Upgrade",
	"Cog Boost",
	"Cog Collector",
	"Crit Charge",
	"Data Download",
	"Defragment",
	"Firewall",
	"Goo Drive",
	"Hardware Upgrade",
	"Hyperthreading",
	"Kernel Panic",
	"Overclock",
	"Pollen Protocol",
	"RAM Expansion",
	"Runtime Boost",
	"Software Patch",
	"Turbo Cog",
}

const RBC_MATERIALS = {
	"Blue Extract",
	"Red Extract",
	"Enzymes",
	"Oil",
	"Glue",
	"Tropical Drink",
	"Purple Potion",
	"Super Smoothie",
	"Stinger",
	"Cloud Vial",
	"Gumdrops",
	"Jelly Beans",
}

return UI.Tab("RBC Config", "", {
	UI.Folder("RBC Modals", {
		UI.Dropdown("RBC Priority Bees", "rbc_bee_priority", Bees.AllNames, {
			Digital = true,
			Precise = true,
			Spicy = true,
			Buoyant = true,
			Tadpole = true,
			Vector = true,
			Fuzzy = true,
			Music = true,
			Baby = true,
		}, { Multiple = true }),
		UI.Dropdown("RBC Custom Upgrades", "rbc_custom_upgrades", RBC_UPGRADE_CATALOG, {
			["Cog Boost"] = true,
			["Cog Collector"] = true,
			Overclock = true,
		}, { Multiple = true }),
		UI.Dropdown("RBC Materials", "rbc_materials_list", RBC_MATERIALS, {}, { Multiple = true }),
	}),
})