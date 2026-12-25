const Utils = require("@s/library/utils")
const Config = require("@s/core/config")
const OnChange = Config.OnChange
const Services = require("@s/services")
const RunService = Services.RunService
const Players = Services.Players
const Player = Services.LocalPlayer
const Listeners = require("@s/core/listeners")
const Websocket = require("@s/integrations/websocket")
const Diagnostics = require("@s/remotes/diagnostics")
const State = require("@s/state")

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

const function apply_bss_ui(value: Config.ConfigValue?)
	if type(value) ~= "boolean" then
		return
	end
	pcall(function()
		const gui = Player.PlayerGui:FindFirstChild("ScreenGui")
		if gui and gui:IsA("ScreenGui") then
			gui.Enabled = not value
		end
	end)
end

const saved_transparencies: { [BasePart]: number? } = setmetatable({}, { __mode = "k" }) :: any
const saved_flower_transparencies: { [BasePart]: number? } = setmetatable({}, { __mode = "k" }) :: any
const saved_decal_transparencies: { [Instance]: number? } = setmetatable({}, { __mode = "k" }) :: any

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
			else
				desc.LocalTransparencyModifier = 0
			end
		end
	end
end

const function apply_hide_other_players(value: Config.ConfigValue?)
	if type(value) ~= "boolean" then
		return
	end
	pcall(function()
		for _, p in Players:GetPlayers() do
			if p ~= Player then
				set_character_hidden(p.Character, value)
			end
		end
	end)
	if value then
		Listeners.Add("hide_other_players_added", Players.PlayerAdded:Connect(function(p)
			if p == Player then
				return
			end
			p.CharacterAdded:Connect(function(char)
				if Config.State.hide_other_players then
					task.defer(set_character_hidden, char, true)
				end
			end)
		end))
	else
		Listeners.Disconnect("hide_other_players_added")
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
				else
					child.LocalTransparencyModifier = 0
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
	if type(value) == "boolean" then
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

OnChange("color", apply_color)
OnChange("hide_3d_rendering", apply_3d_rendering)
OnChange("hide_bssui", apply_bss_ui)
OnChange("hide_other_players", apply_hide_other_players)
OnChange("hide_flowers", apply_hide_flowers)
OnChange("hide_textures", apply_hide_textures)

return {
	ApplyInitial = function()
		const s = Config.State
		apply_color(s.color)
		apply_3d_rendering(s.hide_3d_rendering)
		apply_bss_ui(s.hide_bssui)
		apply_hide_other_players(s.hide_other_players)
		apply_hide_flowers(s.hide_flowers)
		apply_hide_textures(s.hide_textures)
		if s.enable_websocket == true then
			Websocket(true)
		end
	end,
	RestoreVisuals = function()
		apply_3d_rendering(false)
		apply_bss_ui(false)
		apply_hide_other_players(false)
		apply_hide_flowers(false)
		apply_hide_textures(false)
	end,
}
