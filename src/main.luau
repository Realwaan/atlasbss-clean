-- Copyright (C) 2026 Chris12089
-- SPDX-License-Identifier: AGPL-3.0-only

while not game:IsLoaded() do
	task.wait()
end

const Services = require("@s/services")
const Player = Services.LocalPlayer

Services.WaitWhile(function()
	const gui = Player.PlayerGui:FindFirstChild("LoadingScreenGui")
	const message = if gui then gui:FindFirstChild("LoadingMessage") else nil
	return not message or message:IsA("GuiObject") and message.Visible
end, 10)

-- stylua: ignore
if _G.loading then return end
_G.loading = true

const init_ok, init_err = pcall(function()
	if not require("@s/checks/executor_support")() then
		return
	end

	--this also loads other config actions
	const LibraryConfigActions = require("@s/ui_config_actions")
	require("@s/movement/field").Load()

	const ConfigSchema = require("@s/ui_schema")
	const Config = require("@s/core/config")
	Config.GenerateDefaults(ConfigSchema)
	Config.GenerateDefaults(require("@s/ui_modals").Schemas)
	require("@s/utils/autoload").LoadPlayerConfig(require("@s/utils/config").LoadConfig)

	const Title = require("@s/build_title")
	const Library = require("@s/library")(Title)
	Library:Load(ConfigSchema)
	LibraryConfigActions(Library)

	-- Report any BSS schema / upvalue drift directly to Atlas Console
	const Remotes = require("@s/remotes")
	const State = require("@s/state")
	if type(Remotes.CheckCompatibility) == "function" then
		const issues = Remotes.CheckCompatibility()
		if #issues > 0 then
			for _, issue in issues do
				warn(`[Atlas Clean] Compatibility warning: {issue}`)
				if State.Console then
					State.Console.Warn(`Compat: {issue}`)
				end
			end
			if State.Notify then
				State.Notify(
					"BSS Compatibility Check",
					`{#issues} warning(s) logged in Console (possible game update)`,
					{ Type = "warning" }
				)
			end
		end
	end

	-- Warn immediately if BSS HiveView anti-cheat update is live
	if type(Remotes.IsHiveViewActive) == "function" and Remotes.IsHiveViewActive() then
		const hv_msg = "ReplicatedStorage.HiveView detected — Tween & WalkSpeed are reportedly detected; prefer walk-only A*"
		warn(`[Atlas Clean] {hv_msg}`)
		if State.Console then
			State.Console.Warn(`Anti-Cheat: {hv_msg}`)
		end
		const vals = Config.Values
		if State.Notify and (vals["tween_enabled"] == true or vals["tween_farm"] == true or vals["walkspeed_enabled"] == true) then
			State.Notify(
				"BSS HiveView Warning",
				"Tween or WalkSpeed is ON while HiveView is active — disable in Settings -> Movement to stay walk-only safe",
				{ Type = "warning" }
			)
		end
	end

	const ClaimHive = require("@s/checks/hive")
	ClaimHive()

	require("@s/listeners/hooks")
	require("@s/tasks/setup")
	require("@s/tasks").Start()
end)

_G.loading = nil
if not init_ok then
	const msg = `Atlas BSS failed to initialize: {init_err}`
	warn(msg)
	pcall(function()
		Services.StarterGui:SetCore("SendNotification", {
			Title = "Atlas Clean — Init Failed",
			Text = tostring(init_err):sub(1, 180),
			Duration = 12,
		})
	end)
end
