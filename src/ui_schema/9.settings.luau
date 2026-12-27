const UI = require("@s/ui_schema/builder")
const Utils = require("@s/library/utils")
const Services = require("@s/services")

const function movement_risk_confirm(): string
	const rs = Services.ReplicatedStorage
	local hive_view = false
	if rs and type(rs.FindFirstChild) == "function" then
		const ok, found = pcall(rs.FindFirstChild, rs, "HiveView")
		hive_view = ok and found ~= nil
	end
	if hive_view then
		return "WARNING: ReplicatedStorage.HiveView detected! Tween & WalkSpeed are reportedly detected on this BSS version. Click again within 4s to enable anyway."
	end
	return "Tween & Custom WalkSpeed may be detected after BSS updates (HiveView). Click again within 4s to enable."
end

return UI.Tab("Settings", Utils.SettingsIcon, {
	UI.Folder("Movement", {
		UI.Switch("Use Red Cannon", "cannon", false),
		UI.Switch("Use Jump Shortcuts", "jump_shortcuts", false),
		UI.Switch("Enable Tween Movement", "tween_enabled", false, {
			Tooltip = "Tweens directly to fields, hive, toys, and NPCs instead of A* walking (avoid when HiveView is active)",
			Confirm = movement_risk_confirm,
			ConfirmOn = "Enable",
		}),
		UI.Switch("Tween In-Field (Tokens)", "tween_farm", false, {
			Indent = true,
			Tooltip = "Also tweens to tokens and flowers while farming inside a field (avoid when HiveView is active)",
			Confirm = movement_risk_confirm,
			ConfirmOn = "Enable",
		}),
		UI.Slider("Tween Speed (studs/s)", "tween_speed", 20, 150, 65, {
			Indent = true,
		}),
		UI.Button("Tween To Selected Field", "tween_to_field", {
			Confirm = movement_risk_confirm,
		}),
		UI.Switch("Custom WalkSpeed", "walkspeed_enabled", false, {
			Tooltip = "Enforces custom Humanoid.WalkSpeed on Heartbeat (avoid when HiveView is active)",
			Confirm = movement_risk_confirm,
			ConfirmOn = "Enable",
		}),
		UI.Slider("WalkSpeed", "walkspeed_value", 16, 120, 60, {
			Indent = true,
		}),
		UI.Slider("Token Hold Dwell (ms)", "token_hold_ms", 50, 2000, 500, {
			Tooltip = "Max wait on each token to confirm server collection (exits immediately once collected)",
		}),
	}, { Enabled = true }),

	UI.Folder("Settings", {
		UI.Switch("Anonymous Mode", "anonymous", false, {
			Tooltip = "This hides names at hives and alerts (client side)",
		}),
		UI.Switch("Auto Rejoin", "auto_rejoin", false),
		UI.Switch("Enable Websocket", "enable_websocket", false, {
			Tooltip = "Opt-in: enables live graph relay and follow sync over external WebSocket.",
			Confirm = "This connects to an external WebSocket server (ws://88.99.190.15:8080) for graphs and follow sync.",
			ConfirmOn = "Enable",
		}),
		UI.Button("Run BSS Self-Test", "run_self_test"),
		UI.Button("Copy Diagnostics Report", "copy_diagnostics"),
		UI.Button("Open Changelogs", "changelogs_open"),
	}, { Enabled_D = true }),

	UI.Folder("User Interface", {
		UI.Switch("Smooth Tween Camera", "camera_comfort", false, {
			Tooltip = "Ease third-person turns during Tween travel outside combat. Hold the right mouse button for direct control.",
		}),
		UI.Slider("Camera turn limit (deg/s)", "camera_turn_rate", 60, 300, 150, {
			Indent = true, ShowIf = { Id = "camera_comfort" },
		}),
		UI.Switch("Slider Text Boxes", "slider_text_boxes", false),
		UI.Switch("Mobile Toggle Button", "mobile_toggle", false),
		UI.Switch("Start Minimized", "start_minimized", false, { Indent = true, ShowIf = { Id = "mobile_toggle" } }),

		UI.TextBox("Window Title", "window_title", ""),
		UI.TextBox("Window Background", "window_background", ""),
		UI.TextBox("Window Scale", "window_scale", 1, { Number = true }),
		UI.ColorPicker("Configure Color", "color", `#{Utils.OriginalColor:ToHex()}`),
	}, { Enabled_D = true }),

	UI.Folder("Anti Lag", {
		UI.Switch("Hide Tokens", "hide_tokens", false),
		UI.Switch("Only Hide Honey Tokens", "hide_honey_tokens", false, { Indent = true }),

		UI.Switch("Hide Particles", "hide_particles", false),
		UI.Dropdown("Hidden Particles", "hide_particles_bl", {
			"Precise Targets",
			"Combo Coconuts",
			"Coconuts",
			"Bubbles",
			"Showers",
			"Star Saw",
			"Cog Saw Projectiles",
			"Petals",
			"Flames",
		}, nil, { Multiple = true, Blacklist = true, Width = 250 }),

		UI.Switch("Hide Duped Tokens", "hide_duped_tokens", false),
		UI.Switch("Hide Blooms", "hide_blooms", false),
		UI.Switch("Hide Marks", "hide_marks", false),
		UI.Switch("Hide Bees", "hide_bees", false),
		UI.Switch("Hide Flowers", "hide_flowers", false),
		UI.Switch("Destroy Balloons", "hide_balloons", false),
		UI.Switch("Hide Textures", "hide_textures", false),
		UI.Switch("Destroy Decorations", "hide_decorations", false),
		UI.Switch("Disable 3D Rendering", "hide_3d_rendering", false),
		UI.Switch("Hide Other Players", "hide_other_players", false),
		UI.Switch("Hide BSS UI", "hide_bssui", false),
		UI.Switch("Hide Monster Damage Effects", "hide_main", false),
	}, { Right = true, Enabled_D = true }),
})
