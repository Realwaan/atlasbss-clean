const Utils = require("@s/library/utils")
const Config = require("@s/core/config")
const OnChange = Config.OnChange
const CameraComfort = require("@s/library/features/camera_comfort")
const Services = require("@s/services")
const RunService = Services.RunService
const Players = Services.Players
const Player = Services.LocalPlayer
const Listeners = require("@s/core/listeners")
const Websocket = require("@s/integrations/websocket")
const Diagnostics = require("@s/remotes/diagnostics")
const State = require("@s/state")
const Tween = require("@s/movement/tween")
const TweenTo = Tween.TweenTo
const ReleaseGlide = Tween.ReleaseGlide
const DupedToggle = require("@s/listeners/functions/duped")
const MarksToggle = require("@s/listeners/functions/marks")
const BloomsToggle = require("@s/listeners/functions/blooms")
const BalloonsToggle = require("@s/listeners/events/balloons")
const RbcMobsToggle = require("@s/listeners/functions/rbc_mobs")

const function sync_hide_duped()
	const s = Config.Values
	pcall(DupedToggle, s["hide_duped_tokens"] == true or s["duped_tokens"] == true or s["quest_duped_tokens"] == true)
end

const function sync_hide_marks()
	const s = Config.Values
	pcall(MarksToggle, s["hide_marks"] == true or s["marks"] == true or s["precise_mark"] == true or s["precise_mark_stand"] == true)
end

const function sync_hide_blooms()
	const s = Config.Values
	pcall(BloomsToggle, s["hide_blooms"] == true or s["blooms"] == true or s["quest_near_blooms"] == true or s["face_blooms"] == true)
end

const function sync_hide_balloons()
	const s = Config.Values
	const hide = s["hide_balloons"] == true
	pcall(BalloonsToggle, hide or s["balloons"] == true or s["face_balloons"] == true or s["face_gballoons"] == true)
	pcall(function()
		const bf = if workspace then workspace:FindFirstChild("Balloons") else nil
		const fb = if bf then bf:FindFirstChild("FieldBalloons") else nil
		if not fb then
			return
		end
		for _, child in fb:GetChildren() do
			const body = child:FindFirstChild("BalloonBody")
			if body and body:IsA("BasePart") then
				body.LocalTransparencyModifier = if hide then 1 else 0
			end
		end
	end)
end

const function sync_hide_bees()
	const s = Config.Values
	pcall(RbcMobsToggle, s["hide_bees"] == true or s["roboparty"] == true or s["rbc_enabled"] == true)
end

const function apply_color(value: Config.ConfigValue?)
	if type(value) ~= "string" then
		return
	end
	const ok, color = pcall(Color3.fromHex, value)
	if ok then
		Utils.SetMainColor(color)
	end
end

const function apply_3d_rendering(value: Config.ConfigValue?)
	if type(value) == "boolean" then
		pcall(function()
			RunService:Set3dRenderingEnabled(not value)
		end)
	end
end

local hidden_gui: ScreenGui? = nil
local was_enabled = false
const function apply_bss_ui(value: Config.ConfigValue?)
	if type(value) ~= "boolean" then
		return
	end
	pcall(function()
		if not value then
			const previous = hidden_gui
			hidden_gui = nil
			if previous then previous.Enabled = was_enabled end
			return
		end
		const gui = Player.PlayerGui:FindFirstChild("ScreenGui")
		if gui and gui:IsA("ScreenGui") and gui ~= hidden_gui then
			hidden_gui = gui
			was_enabled = gui.Enabled
			gui.Enabled = false
		end
	end)
end

const saved_transparencies: { [BasePart]: number? } = setmetatable({}, { __mode = "k" }) :: any
const saved_flower_transparencies: { [BasePart]: number? } = setmetatable({}, { __mode = "k" }) :: any
const saved_decal_transparencies: { [Instance]: number? } = setmetatable({}, { __mode = "k" }) :: any
const saved_deco_transparencies: { [BasePart]: number? } = setmetatable({}, { __mode = "k" }) :: any

const function apply_hide_decorations(value: Config.ConfigValue?)
	if type(value) ~= "boolean" then
		return
	end
	pcall(function()
		for _, folder_name in { "FieldDecos", "Decorations" } do
			const folder = workspace:FindFirstChild(folder_name)
			if not folder then
				continue
			end
			for _, desc in folder:GetDescendants() do
				if desc:IsA("BasePart") then
					if value then
						if saved_deco_transparencies[desc] == nil then
							saved_deco_transparencies[desc] = desc.LocalTransparencyModifier
						end
						desc.LocalTransparencyModifier = 1
					elseif saved_deco_transparencies[desc] ~= nil then
						desc.LocalTransparencyModifier = saved_deco_transparencies[desc] :: number
						saved_deco_transparencies[desc] = nil
					end
				end
			end
		end
	end)
	const ok_l, los = pcall(require, "@s/movement/pathfinding/los_filter")
	if ok_l and type(los) == "table" and type(los.Reset) == "function" then
		los.Reset()
	end
end

const function set_character_hidden(char: Model?, hidden: boolean)
	if not char then
		return
	end
	for _, desc in char:GetDescendants() do
		if desc:IsA("BasePart") then
			if hidden then
				if saved_transparencies[desc] == nil then
					saved_transparencies[desc] = desc.LocalTransparencyModifier
				end
				desc.LocalTransparencyModifier = 1
			elseif saved_transparencies[desc] ~= nil then
				desc.LocalTransparencyModifier = saved_transparencies[desc] :: number
				saved_transparencies[desc] = nil
			end
		end
	end
end

const function watch_player(p: Player)
	if p == Player then return end
	Listeners.Add(`hide_character_{p.UserId}`, p.CharacterAdded:Connect(function(char)
		if Config.State.hide_other_players then set_character_hidden(char, true) end
	end))
	set_character_hidden(p.Character, true)
end

const function apply_hide_other_players(value: Config.ConfigValue?)
	if type(value) ~= "boolean" then
		return
	end
	if value then
		Listeners.Add("hide_other_players_added", Players.PlayerAdded:Connect(watch_player))
		Listeners.Add("hide_other_players_removed", Players.PlayerRemoving:Connect(function(p)
			Listeners.Disconnect(`hide_character_{p.UserId}`)
		end))
		for _, p in Players:GetPlayers() do watch_player(p) end
	else
		Listeners.Disconnect("hide_other_players_added")
		Listeners.Disconnect("hide_other_players_removed")
		for _, p in Players:GetPlayers() do
			Listeners.Disconnect(`hide_character_{p.UserId}`)
			if p ~= Player then set_character_hidden(p.Character, false) end
		end
	end
end

const function apply_hide_flowers(value: Config.ConfigValue?)
	if type(value) ~= "boolean" then
		return
	end
	pcall(function()
		const flowers = workspace:FindFirstChild("Flowers")
		if not flowers then
			return
		end
		for _, child in flowers:GetChildren() do
			if child:IsA("BasePart") then
				if value then
					if saved_flower_transparencies[child] == nil then
						saved_flower_transparencies[child] = child.LocalTransparencyModifier
					end
					child.LocalTransparencyModifier = 1
				elseif saved_flower_transparencies[child] ~= nil then
					child.LocalTransparencyModifier = saved_flower_transparencies[child] :: number
					saved_flower_transparencies[child] = nil
				end
			end
		end
	end)
end

const function apply_hide_textures(value: Config.ConfigValue?)
	if type(value) ~= "boolean" then
		return
	end
	pcall(function()
		for _, folder_name in { "Map", "FieldDecos" } do
			const folder = workspace:FindFirstChild(folder_name)
			if not folder then
				continue
			end
			for _, desc in folder:GetDescendants() do
				if desc:IsA("Decal") or desc:IsA("Texture") then
					if value then
						if saved_decal_transparencies[desc] == nil then
							saved_decal_transparencies[desc] = desc.Transparency
						end
						desc.Transparency = 1
					elseif saved_decal_transparencies[desc] ~= nil then
						desc.Transparency = saved_decal_transparencies[desc] :: number
						saved_decal_transparencies[desc] = nil
					end
				end
			end
		end
	end)
end

OnChange("enable_websocket", function(value)
	if State.Console and type(value) == "boolean" then
		Websocket(value)
	end
end)

OnChange("run_self_test", function()
	const report = Diagnostics.Run()
	const notify = State.Notify
	if notify then
		const ntype = if report.Failed > 0 then "error" elseif report.Warned > 0 then "warning" else "success"
		notify(
			"BSS Self-Test",
			`{report.Passed}/{report.Total} PASS | {report.Warned} WARN | {report.Failed} FAIL (see Console)`,
			{ Type = ntype }
		)
	end
end)

OnChange("copy_diagnostics", function()
	const report = Diagnostics.GetLastReport() or Diagnostics.Run()
	const notify = State.Notify
	const ok, err = pcall(setclipboard, report.Text)
	if notify then
		if ok then
			notify("Diagnostics", "Copied BSS Self-Test report to clipboard", { Type = "success" })
		else
			notify("Diagnostics", `Clipboard unavailable: {tostring(err)}`, { Type = "error" })
		end
	end
end)

local saved_walkspeed: number? = nil

const function get_target_walkspeed(): number
	const v = Config.Values["walkspeed_value"]
	return if type(v) == "number" then math.clamp(v, 16, 200) else 60
end

const function apply_walkspeed(enabled: Config.ConfigValue?)
	if enabled == true then
		const hum = State.Humanoid
		if hum and saved_walkspeed == nil then
			saved_walkspeed = hum.WalkSpeed
		end
		const target = get_target_walkspeed()
		if hum and hum.Health > 0 then
			hum.WalkSpeed = target
		end
		Listeners.Add("walkspeed_loop", RunService.Heartbeat:Connect(function()
			if Config.Values["walkspeed_enabled"] ~= true then
				return
			end
			const h = State.Humanoid
			if h and h.Health > 0 then
				const spd = get_target_walkspeed()
				if math.abs(h.WalkSpeed - spd) > 0.1 then
					h.WalkSpeed = spd
				end
			end
		end))
	else
		Listeners.Disconnect("walkspeed_loop")
		const hum = State.Humanoid
		if hum and saved_walkspeed ~= nil then
			pcall(function()
				hum.WalkSpeed = saved_walkspeed :: number
			end)
		end
		saved_walkspeed = nil
	end
end

OnChange("tween_enabled", function(value)
	State.Context.Cancelled = true
	if value ~= true and ReleaseGlide then
		pcall(ReleaseGlide)
	end
	if State.Notify then
		const spd = if type(Config.Values["tween_speed"]) == "number" then Config.Values["tween_speed"] else 65
		if value == true then
			State.Notify("Tween Movement", `Enabled ({spd} studs/s)`, { Type = "success" })
		elseif value == false then
			State.Notify("Tween Movement", "Disabled (reverted to A* walking)", { Type = "info" })
		end
	end
end)

OnChange("tween_farm", function(value)
	State.Context.Cancelled2 = true
	if value ~= true and ReleaseGlide then
		pcall(ReleaseGlide)
	end
	if value == true and Config.Values["tween_enabled"] ~= true then
		Config.Set("tween_enabled", true)
	end
end)

OnChange("tween_speed", function()
	-- Read dynamically by movement/tween.luau on every TweenTo()
end)

OnChange("tween_to_field", function()
	const notify = State.Notify
	const field_name = Config.Values["field"]
	const zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
	const zone = if zones and type(field_name) == "string" then zones:FindFirstChild(field_name) else nil
	if not zone or not zone:IsA("BasePart") then
		if notify then
			notify("Tween Movement", `Field not found: {tostring(field_name)}`, { Type = "error" })
		end
		return
	end

	const spd = if type(Config.Values["tween_speed"]) == "number" then Config.Values["tween_speed"] else 65
	if notify then
		notify("Tween Movement", `Tweening to {field_name} ({spd} studs/s)`, { Type = "info" })
	end
	State.Context.Cancelled = nil
	task.spawn(function()
		const ok = TweenTo(zone.Position + Vector3.new(0, 3.5, 0), spd, true)
		if notify and not ok then
			notify("Tween Movement", `Tween to {field_name} stopped`, { Type = "warning" })
		end
	end)
end)

OnChange("walkspeed_enabled", apply_walkspeed)

OnChange("walkspeed_value", function()
	if Config.Values["walkspeed_enabled"] == true then
		const hum = State.Humanoid
		if hum and hum.Health > 0 then
			hum.WalkSpeed = get_target_walkspeed()
		end
	end
end)

OnChange("camera_comfort", function(enabled)
	CameraComfort(enabled == true)
end)
OnChange("color", apply_color)
OnChange("hide_3d_rendering", apply_3d_rendering)
OnChange("hide_bssui", apply_bss_ui)
OnChange("hide_other_players", apply_hide_other_players)
OnChange("hide_flowers", apply_hide_flowers)
OnChange("hide_decorations", apply_hide_decorations)
OnChange("hide_textures", apply_hide_textures)
OnChange("hide_duped_tokens", sync_hide_duped)
OnChange("hide_marks", sync_hide_marks)
OnChange("hide_blooms", sync_hide_blooms)
OnChange("hide_balloons", sync_hide_balloons)
OnChange("hide_bees", sync_hide_bees)

return {
	ApplyInitial = function()
		const s = Config.State
		CameraComfort(s.camera_comfort == true)
		apply_color(s.color)
		apply_3d_rendering(s.hide_3d_rendering)
		apply_bss_ui(s.hide_bssui)
		apply_hide_other_players(s.hide_other_players)
		apply_hide_flowers(s.hide_flowers)
		apply_hide_decorations(s.hide_decorations)
		apply_hide_textures(s.hide_textures)
		sync_hide_duped()
		sync_hide_marks()
		sync_hide_blooms()
		sync_hide_balloons()
		sync_hide_bees()
		apply_walkspeed(Config.Values["walkspeed_enabled"])
		if s.enable_websocket == true then
			Websocket(true)
		end
	end,
	RestoreVisuals = function()
		CameraComfort(false)
		if ReleaseGlide then
			pcall(ReleaseGlide)
		end
		apply_walkspeed(false)
		apply_3d_rendering(false)
		apply_bss_ui(false)
		apply_hide_other_players(false)
		apply_hide_flowers(false)
		apply_hide_decorations(false)
		apply_hide_textures(false)
		pcall(function()
			const bf = if workspace then workspace:FindFirstChild("Balloons") else nil
			const fb = if bf then bf:FindFirstChild("FieldBalloons") else nil
			if not fb then
				return
			end
			for _, child in fb:GetChildren() do
				const body = child:FindFirstChild("BalloonBody")
				if body and body:IsA("BasePart") then
					body.LocalTransparencyModifier = 0
				end
			end
		end)
	end,
}
