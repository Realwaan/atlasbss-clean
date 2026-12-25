const Config = require("@s/core/config")
const StateConfig = Config.Values
const State = require("@s/state")
const Tasks = require("@s/core/tasks")
const Services = require("@s/services")
const HttpService = Services.HttpService
const Player = Services.LocalPlayer
const Integrations = require("@s/integrations")
const Remotes = require("@s/remotes")

const SYNC_INTERVAL_SEC = 60
const MAX_CONSECUTIVE_ERRORS = 3

local error_streak = 0

const function BuildPayload(): { [string]: any }
	const honey = if Player and Player.CoreStats and Player.CoreStats.Honey then Player.CoreStats.Honey.Value else 0
	const ok, cache = pcall(Remotes.Cache)
	const balloon = if ok and type(cache) == "table" and type(cache.HiveBalloon) == "table"
		then (cache.HiveBalloon.Pollen or 0)
		else 0
	return {
		user_id = if Player then Player.UserId else 0,
		field = State.FieldName or "None",
		autofarm = StateConfig["autofarm"] == true,
		honey = honey,
		balloon_pollen = balloon,
		timestamp = os.time(),
	}
end

const function SendTelemetry(): (boolean, string?)
	if StateConfig["dashboard"] ~= true then
		return false, "Dashboard disabled"
	end
	const key = StateConfig["dashboard_key"]
	if type(key) ~= "string" or key == "" then
		return false, "Missing Dashboard API Key"
	end

	const ok_enc, body = pcall(HttpService.JSONEncode, HttpService, BuildPayload())
	if not ok_enc or type(body) ~= "string" then
		return false, "Failed to encode dashboard payload"
	end

	const url = Integrations.GetUrl("telemetry", "dashboard_api")
	const res_body, status = Integrations.Req({
		Url = url,
		Method = "POST",
		Headers = {
			["Content-Type"] = "application/json",
			Authorization = `Bearer {key}`,
		},
		Body = body,
	}, "Dashboard sync")

	if res_body == nil and status ~= 204 then
		error_streak += 1
		if error_streak >= MAX_CONSECUTIVE_ERRORS then
			error_streak = 0
			Config.Set("dashboard", false)
			if State.Console then
				State.Console.Warn("Dashboard paused after 3 consecutive failures (external api.gumtune.net unreachable)")
			end
			if State.Notify then
				State.Notify("Dashboard Paused", "External dashboard API unreachable (3 failures)", { Type = "warning" })
			end
		end
		return false, if status then `HTTP {status}` else "Endpoint unreachable"
	end

	error_streak = 0
	return true, nil
end

const function SetEnabled(enabled: boolean)
	Tasks.Cancel("dashboard_sync")
	error_streak = 0
	if not enabled then
		return
	end
	Tasks.Add("dashboard_sync", function()
		while State.Active and StateConfig["dashboard"] == true do
			SendTelemetry()
			task.wait(SYNC_INTERVAL_SEC)
		end
	end)
end

return {
	BuildPayload = BuildPayload,
	SendTelemetry = SendTelemetry,
	SetEnabled = SetEnabled,
}