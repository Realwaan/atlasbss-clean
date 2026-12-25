const Types = require("@s/types")
const Modals = require("@s/ui_modals")
const Utils = require("@s/library/utils")

const Config = require("@s/core/config")
const StateConfig = Config.State
const OnChange = Config.OnChange
const SettingsActions = require("@s/ui_config_actions/9.settings")
const Webhook = require("@s/integrations/webhook")

return function(library: Types.UI)
	const function update_title(value: Config.ConfigValue?)
		library.SetTitle(if type(value) == "string" then value else nil)
	end

	const ui_scale = Instance.new("UIScale")
	ui_scale.Scale = 1
	ui_scale.Parent = library.Main

	const function update_scale(value: Config.ConfigValue?)
		const n = if type(value) == "number" then value elseif type(value) == "string" then tonumber(value) else nil
		if n and n == n then
			ui_scale.Scale = math.clamp(n, 0.5, 2.0)
		else
			ui_scale.Scale = 1
		end
	end

	local mobile_btn: TextButton? = nil
	const function update_mobile_toggle(value: Config.ConfigValue?)
		const enabled = value == true
		if enabled and not mobile_btn then
			const btn = Instance.new("TextButton")
			btn.Name = "AtlasMobileToggle"
			btn.Size = UDim2.fromOffset(72, 30)
			btn.Position = UDim2.new(0, 12, 0.5, -15)
			btn.BackgroundColor3 = Utils.BackgroundColor
			btn.BorderSizePixel = 0
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 13
			btn.TextColor3 = Color3.new(1, 1, 1)
			btn.Text = "Atlas"
			btn.Active = true
			Utils.AddCorner(btn, 6)
			Utils.BindMainColor(btn)
			btn.Activated:Connect(function()
				library.Main.Visible = not library.Main.Visible
			end)
			btn.Parent = library.Screen
			mobile_btn = btn
		elseif not enabled and mobile_btn then
			mobile_btn:Destroy()
			mobile_btn = nil
			library.Main.Visible = true
		end
	end

	local bg_img: ImageLabel? = nil
	const function update_background(value: Config.ConfigValue?)
		local asset: string? = nil
		if type(value) == "string" and value ~= "" then
			if value:match("^rbxassetid://%d+$") then
				asset = value
			elseif value:match("^%d+$") then
				asset = `rbxassetid://{value}`
			end
		end

		if asset then
			if not bg_img then
				const img = Instance.new("ImageLabel")
				img.Name = "AtlasCustomBackground"
				img.Size = UDim2.fromScale(1, 1)
				img.BackgroundTransparency = 1
				img.ImageTransparency = 0.78
				img.ScaleType = Enum.ScaleType.Crop
				img.ZIndex = 0
				img.Parent = library.Main
				bg_img = img
			end
			(bg_img :: ImageLabel).Image = asset
		elseif bg_img then
			bg_img:Destroy()
			bg_img = nil
		end
	end

	OnChange("window_title", update_title)
	OnChange("window_scale", update_scale)
	OnChange("window_background", update_background)
	OnChange("mobile_toggle", update_mobile_toggle)

	update_title(StateConfig.window_title)
	update_scale(StateConfig.window_scale)
	update_background(StateConfig.window_background)
	update_mobile_toggle(StateConfig.mobile_toggle)
	if StateConfig.mobile_toggle and StateConfig.start_minimized then
		library.Main.Visible = false
	end

	SettingsActions.ApplyInitial()
	if StateConfig.webhook == true then
		Webhook.SetEnabled(true)
	end

	library.Screen.Destroying:Once(function()
		SettingsActions.RestoreVisuals()
	end)

	OnChange("duped_tokens_open", function()
		Modals.DupedTokens(library)
	end)

	OnChange("smiley_open", function()
		Modals.Smiley(library)
	end)

	OnChange("memorymatch_bl_open", function()
		Modals.MemoryMatch(library)
	end)

	OnChange("materials_open", function()
		Modals.Materials(library)
	end)

	OnChange("sticker_stacker_open", function()
		Modals.Stickers(library, "stacker")
	end)

	OnChange("sticker_discard_open", function()
		Modals.Stickers(library, "discard")
	end)

	OnChange("changelogs_open", function()
		Modals.Changelogs(library)
	end)

	OnChange("priority_tokens_open", function()
		Modals.PriorityTokens(library)
	end)

	OnChange("quest_bear_priority_open", function()
		Modals.BearPriority(library)
	end)

	OnChange("planters_rewards_open", function()
		Modals.PlantersRewards(library)
	end)

	OnChange("amulet_kb_open", function()
		Modals.Amulet(library, "kb")
	end)

	OnChange("amulet_snail_open", function()
		Modals.Amulet(library, "snail")
	end)

	OnChange("amulet_ant_open", function()
		Modals.Amulet(library, "ant")
	end)

	OnChange("star_amulet_open", function()
		Modals.Amulet(library, "star")
	end)

	OnChange("bqs_buy_open", function()
		Modals.Beequips(library, "buy")
	end)

	OnChange("bqs_del_open", function()
		Modals.Beequips(library, "delete")
	end)

	OnChange("hive_bee_open", function()
		Modals.HiveSlot(library)
	end)

	OnChange("hive_mutations_open", function()
		Modals.Mutations(library)
	end)

	OnChange("rbc_beepriority_open", function()
		Modals.RBC(library, "bees")
	end)

	OnChange("rbc_upgrades_open", function()
		Modals.RBC(library, "upgrades")
	end)

	OnChange("rbc_materials_open", function()
		Modals.RBC(library, "materials")
	end)

	OnChange("amulet_cog_open", function()
		Modals.Amulet(library, "cog")
	end)
end
