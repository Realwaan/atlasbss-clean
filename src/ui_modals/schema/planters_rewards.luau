const UI = require("@s/ui_schema/builder")

const REWARD_OPTIONS = {
	"Swirled Wax (Red Clay - Rose)",
	"Swirled Wax (Blue Clay - Pine Tree)",
	"Swirled Wax (Candy - Strawberry)",
	"Swirled Wax (Pesticide - Spider)",
	"Swirled Wax (Tacky - Sunflower)",
	"Swirled Wax (Petal - Pumpkin)",
	"Swirled Wax (Heat-Treated - Pepper)",
	"Swirled Wax (Hydroponic - Pine Tree)",
	"Swirled Wax (Plastic - Mountain Top)",
	"Caustic Wax (Red Clay - Pepper)",
	"Caustic Wax (Blue Clay - Blue Flower)",
	"Caustic Wax (Candy - Coconut)",
	"Caustic Wax (Pesticide - Bamboo)",
	"Caustic Wax (Tacky - Dandelion)",
	"Caustic Wax (Petal - Pineapple)",
	"Caustic Wax (Heat-Treated - Rose)",
	"Caustic Wax (Hydroponic - Stump)",
	"Caustic Wax (Plastic - Clover)",
}

const defaults: { [string]: boolean } = {}
for _, name in REWARD_OPTIONS do
	defaults[name] = true
end

return UI.Tab("Planter Monthly Rewards", "", {
	UI.Folder("Monthly Wax Targets", {
		UI.Dropdown("Enabled Monthly Rewards", "planters_rewards_targets", REWARD_OPTIONS, defaults, {
			Multiple = true,
		}),
	}),
})