const UI = require("@s/ui_schema/builder")
const Field = require("@s/movement/field")
const IsBeesmas = require("@s/remotes").IsBeesmas
const Bees = require("@s/utils/constants/bees")

return UI.Tab("Toys", "rbxassetid://10747361919", {
	UI.Folder("Toys", {
		UI.Switch("Auto Toys", "toys_enabled", false),
		UI.Switch(
			"Allow Gather Interrupt",
			"toys_interrupt",
			true,
			{ Tooltip = "If to stop farming when planters or other things are ready" }
		),
		UI.Dropdown("Gather Interrupt Whitelist", "toys_int_wl", {
			"Combat",
			"Planters",
			"Quests",
			"Toys",
		}, nil, { Multiple = true, Width = 250 }),
	}, { Enabled = true }),

	UI.Folder("Miscellaneous", {
		UI.Switch("Auto Honeystorm", "honeystorm", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Wealth Clock", "wealth_clock", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Sprout Summoner", "sprout_summoner", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Meteor Shower", "meteor", false, { Tooltip = "Requires Auto Toys.", Cannon = true }),
	}, { Right = true, Enabled_D = true }),

	UI.Folder("Boosters", {
		UI.Switch("Auto Boosters", "boosters_enabled", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch(
			"Require Field Booster",
			"boosters_required",
			false,
			{ Tooltip = "Requires a field booster before using any other boosters" }
		),
		UI.Dropdown(
			"Allowed Fields",
			"boosters_fields_bl",
			nil,
			{},
			{ Field = true, Multiple = true, Blacklist = true, Values = Field.List }
		),
		UI.Dropdown("Allowed Boosters", "boosters_allowed", {
			"Field Booster",
			"Blue Field Booster",
			"Red Field Booster",
			"Loaded Dice",
			"Smooth Dice",
			"Field Dice",
			"Glitter",
		}, nil, { Multiple = true }),

		UI.Slider("Minimum Field Boost To Farm", "boosters_min", 1, 4, 1),
		UI.Slider("Wanted Field Boost", "boosters_wanted", 1, 4, 1),
		UI.Slider("Min Time Left To Roll Dice", "boosters_dice_time", 0, 120, 90),
	}),

	UI.Folder("Beesmas", {
		UI.Switch("Auto Beesmas Feast", "beesmas_feast", false, { Tooltip = "Requires Auto Toys.", ShowIf = { Id = IsBeesmas } }),
		UI.Switch("Auto Candles", "candles", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Gingerbread House", "gingerbread_house", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Onett's Lid Art", "onett_lid_art", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Samovar", "samovar", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Stockings", "stockings", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Snow Machine", "snow_machine", false, { Tooltip = "Requires Auto Toys." }),
		UI.Button("Check Gingerbread House", "check_gingerbread_house"),
	}, { Right = true }),

	UI.Folder("Gummy Beacon", {
		UI.Switch("Auto Gummy Beacon", "gummy_beacon", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Activate", "gummy_beacon_activate", false),
		UI.Dropdown(
			"Allowed Fields",
			"gummy_beacon_fields_bl",
			nil,
			{},
			{ Field = true, Multiple = true, Blacklist = true, Values = Field.List }
		),
	}, { Right = true }),

	UI.Folder("Dispensers", {
		UI.Switch("Auto Blueberry Dispenser", "dispenser_blueberry", false, { Tooltip = "Requires Auto Toys.", Group = true }),
		UI.Switch("Auto Honey Dispenser", "dispenser_honey", false, { Tooltip = "Requires Auto Toys.", Group = true }),
		UI.Switch("Auto Strawberry Dispenser", "dispenser_strawberry", false, { Tooltip = "Requires Auto Toys.", Group = true }),
		UI.Switch("Auto Treat Dispenser", "dispenser_treat", false, { Tooltip = "Requires Auto Toys.", Group = true }),
		UI.Switch("Auto Coconut Dispenser", "dispenser_coconut", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Ant Pass Dispenser", "dispenser_antpass", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Robo Pass Dispenser", "dispenser_robopass", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Royal Jelly Dispenser", "dispenser_royaljelly", false, { Tooltip = "Requires Auto Toys.", Cannon = true }),
		UI.Switch("Auto Glue Dispenser", "dispenser_glue", false, { Tooltip = "Requires Auto Toys." }),
	}),

	UI.Folder("Memory Match", {
		UI.Switch("Auto Memory Match", "memorymatch_basic", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Mega Memory Match", "memorymatch_mega", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Night Memory Match", "memorymatch_night", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Extreme Memory Match", "memorymatch_extreme", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Auto Winter Memory Match", "memorymatch_winter", false, { Tooltip = "Requires Auto Toys.", ShowIf = { Id = IsBeesmas } }),
		UI.Button("Configure Item Blacklist", "memorymatch_bl_open"),
	}),

	UI.Folder("Wind Shrine", {
		UI.Switch("Auto Wind Shrine", "windshrine", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Farm Winds", "winds_farm", false, { Tooltip = "Requires Auto Toys." }),
		UI.Dropdown(
			"Allowed Fields",
			"winds_fields_bl",
			nil,
			{},
			{ Field = true, Multiple = true, Blacklist = true, Values = Field.List }
		),
		UI.TextBox("Item Name", "windshrine_item", "Gumdrops", { Width = 200 }),
		UI.TextBox("Amount", "windshrine_amount", 1, { Width = 200, Number = true }),
		UI.Button("Check Favour", "windshrine_check_favour"),
	}),

	UI.Folder("Materials", {
		UI.Switch("Auto Materials", "materials", false),
		UI.Button("Configure Materials", "materials_open"),
	}),

	UI.Folder("Stickers", {
		UI.Switch("Auto Sticker Stacker", "stacker", false, { Tooltip = "Requires Auto Toys." }),
		UI.Switch("Use Tickets If No Sticker", "stacker_tickets", true),
		UI.Button("Configure Stickers", "sticker_stacker_open"),

		UI.Switch("Auto Discard Stickers", "stacker_discard", false, { Tooltip = "Requires Auto Toys.",
			Confirm = "Permanently discard unplaced stickers selected in Configure Stickers (Discard)?",
		}),
		UI.Button("Configure Stickers", "sticker_discard_open"),

		UI.Switch("Auto Sticker Printer", "printer", false, { Tooltip = "Requires Auto Toys.",
			Confirm = "Spend selected Eggs in the Sticker Printer?",
		}),
		UI.Dropdown("Egg Types", "printer_eggs", {
			"Basic Egg",
			"Silver Egg",
			"Gold Egg",
			"Diamond Egg",
			"Mythic Egg",
			"Star Egg",
			"Gifted Silver Egg",
			"Gifted Gold Egg",
			"Gifted Diamond Egg",
			"Gifted Mythic Egg",
		}, nil, { Multiple = true }),
	}),

	UI.Folder("Progression", {
		UI.Label("Default route is blue."),

		UI.Switch("Auto Progression", "prog", false),
		UI.TextBox("Import Route", "prog_import", nil, { Clear = true, Width = 200 }),
		UI.Button("Export Route", "prog_export"),
		UI.Button("Reset Route", "prog_reset"),
		UI.Space(10),

		UI.Label("Next hive slot: 0?", "prog_next_slot"),
		UI.Label("Next item: ?", "prog_next_item"),
		UI.Label("Requirements: ?", "prog_reqs"),
	}),

	UI.Folder("Dapper Bear Shop", {
		UI.Switch("Auto Buy Beequips", "dapper", false, { Tooltip = "Requires Auto Toys." }),
		UI.Slider("Allowed Slots", "dapper_slots", 1, 5, 5),
		UI.Button("Beequips To Buy", "bqs_buy_open"),

		UI.Switch("Auto Delete Beequips", "bq_del", false, { Tooltip = "Requires Auto Toys.",
			Confirm = "Permanently delete unequipped beequips matching Configure Delete?",
		}),
		UI.Button("Configure Delete", "bqs_del_open"),

		UI.Switch("Show Real Potential", "bq_real_pot", false),
		UI.Switch("Show Wax Predictor", "bq_wax_predictor", false),
	}, { Right = true }),

	UI.Folder("Nectar Condenser", {
		UI.Switch("Auto Nectar Condenser", "condenser", false, { Tooltip = "Requires Auto Toys." }),
		UI.Dropdown("Nectars", "condenser_nectars", {
			"Comforting",
			"Motivating",
			"Satisfying",
			"Refreshing",
			"Invigorating",
		}, nil, { Multiple = true }),
	}, { Right = true }),

	--todo pathfinding moon amulet
	--[[ UI.Folder("Auto Moon Amulet", {
		UI.Switch("Auto Moon Amulet", "moon_amulet", false, {
			Tooltip = "This will stop after finding an amulet to replace",
		}),
		UI.Button("Configure Amulet (Moon)", "moon_amulet_open"),
	}, { Right = true }), ]]

	UI.Folder("Auto Star Amulet", {
		UI.Switch(
			"Auto Star Amulet",
			"star_amulet",
			false,
			{
				Cannon = true,
				Tooltip = "This will stop after finding an amulet to replace",
				Confirm = "Spend 10B (or 500B Double Passive) Honey rolling Star Amulets?",
			}
		),
		UI.Switch("Roll Double Passive", "star_amulet_double", false),
		UI.Button("Configure Amulet (Star)", "star_amulet_open"),
		UI.Space(5),

		UI.Label("Available Rolls: 0?", "star_amulet_rolls"),
		UI.Button("Refresh Available Rolls", "star_amulet_refresh"),
	}, { Right = true }),

	UI.Folder("Hive", {
		UI.Button("Select Position (Bee)", "hive_bee_open"),
		UI.Switch("Auto Gifted Basic Bee", "hive_gifted_basic", false, {
			Bee = true,
			Confirm = "Spend Basic Eggs & Royal Jelly transforming the selected hive slot?",
		}),
		UI.Switch("Purchase Basic Eggs", "hive_buy_eggs", true),
		UI.Slider("Amount To Purchase (Eggs)", "hive_eggs_amount", 5, 100, 10, { Step = 5 }),
		UI.Switch("Purchase Royal Jelly", "hive_buy_rj", true),
		UI.Slider("Amount To Purchase (RJ)", "hive_rj_amount", 10, 100, 100, { Step = 10 }),
		UI.Switch("Buy All At Once", "hive_buy_all", false, {
			Confirm = "Custom bulk purchase amounts (>1 Basic Egg) carry detection risk. Continue?",
		}),

		-- stylua: ignore
		UI.Label("Warning: Buying all at once using custom amounts that are not possible in the game (basic eggs >1) could be detected, use at your own risk"),
		UI.Space(10),

		UI.Switch("Auto Royal Jelly", "hive_rj", false, {
			Bee = true,
			Confirm = "Spend Royal Jelly transforming the selected hive slot?",
		}),
		UI.Switch("Stop On Any Gifted", "hive_rj_stop_gifted", false),
		UI.Dropdown("Bee Types (RJ)", "hive_rj_bee_types", Bees.RJNames, nil, { Multiple = true }),
		UI.Dropdown("Stop On Bee Rarity", "hive_rj_rarity", {
			"Any Common",
			"Any Rare",
			"Any Epic",
			"Any Legendary",
			"Any Mythic",
		}, nil, { Multiple = true }),
		UI.Space(10),

		UI.Switch("Auto Mutations", "hive_mutations", false, {
			Bee = true,
			Confirm = "Spend Neonberries / Bitterberries / Royal Jelly rolling bee mutations?",
		}),
		UI.Switch("Use Neonberry", "hive_neonberry", true),
		UI.Dropdown("Feed Type", "hive_feed_type", { "Bitterberry", "Royal Jelly" }, "Bitterberry"),
		UI.Slider("Feed Amount", "hive_feed_amount", 1, 200, 50),
		UI.Dropdown("Bee Types", "hive_mutations_bee_types", Bees.AllNames, nil, { Multiple = true }),
		UI.Button("Configure Mutations", "hive_mutations_open"),
		UI.Space(10),

		UI.Switch("Auto Level Up Hive", "hive_lvl_up", false),
		UI.Switch("Auto Buy Treats", "hive_buy_treats", false),
		UI.Switch("Buy All At Once (Level)", "hive_lvl_up_buy_all", false, {
			Confirm = "Buy all Treats needed at once in a single bulk purchase?",
		}),
		UI.Slider("Target Level", "hive_target_lvl", 2, 25, 10),

		UI.Label("Honey Needed: 0?", "hive_honey_needed"),
		UI.Button("Refresh Honey", "hive_refresh_honey"),
	}, { Right = true }),
})
