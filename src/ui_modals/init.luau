return {
	--no ui schema
	Changelogs = require("@s/ui_modals/changelogs"),

	DupedTokens = require("@s/ui_modals/duped_tokens"),
	MemoryMatch = require("@s/ui_modals/memory_match"),
	Materials = require("@s/ui_modals/materials"),
	Stickers = require("@s/ui_modals/stickers"),
	Smiley = require("@s/ui_modals/smiley"),
	PriorityTokens = require("@s/ui_modals/priority_tokens"),
	BearPriority = require("@s/ui_modals/bear_priority"),
	PlantersRewards = require("@s/ui_modals/planters_rewards"),
	Amulet = require("@s/ui_modals/amulet"),
	Beequips = require("@s/ui_modals/beequips"),
	HiveSlot = require("@s/ui_modals/hive_slot"),
	Mutations = require("@s/ui_modals/mutations"),
	RBC = require("@s/ui_modals/rbc"),

	Schemas = {
		require("@s/ui_modals/schema/duped_tokens"),
		require("@s/ui_modals/schema/memory_match"),
		require("@s/ui_modals/schema/materials"),
		require("@s/ui_modals/schema/stickers"),
		require("@s/ui_modals/schema/smiley"),
		require("@s/ui_modals/schema/priority_tokens"),
		require("@s/ui_modals/schema/bear_priority"),
		require("@s/ui_modals/schema/planters_rewards"),
		require("@s/ui_modals/schema/amulet"),
		require("@s/ui_modals/schema/beequips"),
		require("@s/ui_modals/schema/hive"),
		require("@s/ui_modals/schema/rbc"),
	},
}
