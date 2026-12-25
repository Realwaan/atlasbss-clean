const UI = require("@s/ui_schema/builder")

-- Verified against ReplicatedStorage/BeeStats/BeeMutations/init.luau
const MUTATION_TYPES = {
	"ConvRateMul",
	"ConvRateAdd",
	"AttackMul",
	"AttackAdd",
	"GatherMul",
	"GatherAdd",
	"Energy",
	"InstantConversion",
	"AbilityRate",
}

return UI.Tab("Hive Config", "", {
	UI.Folder("Hive Slot & Mutations", {
		UI.Slider("Selected Hive Column", "hive_slot_col", 1, 5, 1),
		UI.Slider("Selected Hive Row", "hive_slot_row", 1, 10, 1),
		UI.Dropdown("Wanted Mutation Types", "hive_mutations_types", MUTATION_TYPES, {
			AbilityRate = true,
			AttackMul = true,
			ConvRateMul = true,
			GatherMul = true,
		}, { Multiple = true }),
		UI.Slider("Minimum Mutation Value", "hive_mutations_min_val", 0, 100, 10),
	}),
})