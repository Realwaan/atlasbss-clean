const Config = require("@s/core/config")
const Move = require("@s/movement").Move

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const TeleportService = Services.TeleportService :: any
const load = loadstring :: any

Config.OnChange("dev_open_console", function()
	Services.StarterGui:SetCore("DevConsoleVisible", true)
end)

Config.OnChange("dev_rejoin", function()
	TeleportService:TeleportCancel()
	TeleportService:Teleport(game.PlaceId, Player)
end)

const function run_remote_tool(label: string, url: string)
	const notify = State.Notify
	const fetch_ok, src = pcall(function()
		return game:HttpGet(url)
	end)
	if not fetch_ok or type(src) ~= "string" or src == "" then
		if notify then
			notify(label, `Download failed: {src}`, { Type = "error" })
		else
			warn(`[{label}] Download failed: {src}`)
		end
		return
	end

	const fn, compile_err = load(src)
	if not fn then
		if notify then
			notify(label, `Compile failed: {compile_err}`, { Type = "error" })
		else
			warn(`[{label}] Compile failed: {compile_err}`)
		end
		return
	end

	const exec_ok, exec_err = pcall(fn)
	if not exec_ok then
		if notify then
			notify(label, `Execution failed: {exec_err}`, { Type = "error" })
		else
			warn(`[{label}] Execution failed: {exec_err}`)
		end
	end
end

Config.OnChange("dev_copy_pos", function()
	const ok, err = pcall(setclipboard, tostring(State.Root.Position))
	if not ok and State.Notify then
		State.Notify("Dev", `Clipboard unavailable: {err}`, { Type = "error" })
	end
end)

Config.OnChange("dev_open_mesh_editor", function()
	run_remote_tool("Mesh Editor", "http://localhost:5501/dist/mesh_editor.luau")
end)

Config.OnChange("dev_open_remote_spy", function()
	run_remote_tool("Remote Spy", "https://gitlab.com/upio/cobalt/-/releases/permalink/latest/downloads/Cobalt.luau")
end)

Config.OnChange("dev_open_dex", function()
	run_remote_tool("Dex", "https://raw.githubusercontent.com/Vezise/2026/main/Vez/VexExplorer/VEXExplorer.lua")
end)

do -- Waypoints
	const function waypoint_position(folder_name: string, name: string): Vector3?
		const folder = workspace:FindFirstChild(folder_name)
		const object = if folder then folder:FindFirstChild(name) else nil

		if not object then
			return nil
		end

		local part: Instance?
		if folder_name == "FlowerZones" then
			part = object
		elseif folder_name == "Shops" then
			const items = object:FindFirstChild("Items")
			part = if items then items:FindFirstChildWhichIsA("BasePart") else nil
		else
			part = object:FindFirstChild("Platform")
		end

		return if part and part:IsA("BasePart") then part.Position else nil
	end

	const waypoint_folders: { [string]: string? } = {
		waypoint_fields = "FlowerZones",
		waypoint_npcs = "NPCs",
		waypoint_shops = "Shops",
		waypoint_toys = "Toys",
	}

	const action = {
		Text = "Stop",
		Callback = function()
			Context.Cancelled = true
		end,
	}

	for id, folder_name in waypoint_folders do
		Config.OnChange(id, function(value)
			if type(value) ~= "string" then
				return
			end

			const position = waypoint_position(folder_name, value)
			if position then
				--[[ const platforms = workspace:FindFirstChild("Platforms")
				const night_platforms = if platforms then platforms:FindFirstChild("NightPlatforms") else nil

				if night_platforms then
					for _, part in night_platforms:GetChildren() do
						if part:IsA("BasePart") then
							part.Transparency = 0
							part.CanCollide = true
						end
					end
				end ]]

				const notify = assert(State.Notify)
				Config.Set("autofarm", false)

				const dismiss = notify("Waypoint", `Moving to {value}`, {
					Persistent = true,
					Actions = { action },
				})

				WaitWhile(function()
					return State.Task1 ~= nil or State.Task2 ~= nil
				end, 2)

				Context.Cancelled = nil
				Move(position, value)
				dismiss()
			end
		end)
	end
end

return true
