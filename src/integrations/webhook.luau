const Config = require("@s/core/config")
const StateConfig = Config.State
const Tasks = require("@s/core/tasks")
const State = require("@s/state")

const Integrations = require("@s/integrations")
const HttpRequest = Integrations.Req
const GetUrl = Integrations.GetUrl
const IsValidDiscordWebhook = Integrations.IsValidDiscordWebhook

const Services = require("@s/services")
const HttpService = Services.HttpService
const Player = Services.LocalPlayer

const Format = require("@s/utils/format")
const FormatNum = Format.FormatNum
const FormatTime = Format.FormatTime

const session_start = os.clock()
local honey_start: number? = nil

const function get_honey(): number
	const ok, value = pcall(function()
		return Player.CoreStats.Honey.Value
	end)
	return if ok and type(value) == "number" then value else 0
end

const function SendEmbed(title: string, description: string, fields: { { name: string, value: string, inline: boolean? } }?, color: number?): (boolean, string?)
	const url = StateConfig.webhook_url
	if not IsValidDiscordWebhook(url) then
		return false, "Invalid or unset Discord webhook URL (must start with https://discord.com/api/webhooks/)"
	end

	const exec_name = if identifyexecutor then tostring(identifyexecutor()) else "Unknown"
	const embed = {
		title = title,
		description = description,
		color = color or 0x294A7A,
		fields = fields,
		footer = {
			text = `Atlas BSS - {exec_name}`,
		},
	}

	const payload = HttpService:JSONEncode({
		username = "Atlas BSS",
		avatar_url = GetUrl("icon.png"),
		embeds = { embed },
	})

	const body, status = HttpRequest({
		Method = "POST",
		Url = url,
		Headers = { ["Content-Type"] = "application/json" },
		Body = payload,
	}, "Failed to send webhook:")

	if status == 200 or status == 204 then
		return true, nil
	end

	return false, body or `HTTP status {tostring(status)}`
end

const function SendStatus(): (boolean, string?)
	const current_honey = get_honey()
	if honey_start == nil then
		honey_start = current_honey
	end

	const elapsed = math.max(os.clock() - session_start, 1)
	const gained = current_honey - (honey_start :: number)
	const per_hour = gained / elapsed * 3600

	const fields = {
		{ name = "Uptime", value = FormatTime(elapsed), inline = true },
		{ name = "Session Honey", value = FormatNum(gained), inline = true },
		{ name = "Honey / Hour", value = FormatNum(per_hour), inline = true },
		{ name = "Active Config", value = State.ActiveConfig, inline = true },
	}

	return SendEmbed("Atlas BSS Status Update", `Player: {if StateConfig.anonymous then "[Anonymous]" else Player.Name}`, fields)
end

const function SendTest(): (boolean, string?)
	return SendEmbed("Atlas BSS Webhook Test", "Webhook configuration is valid and reachable.", nil, 0x1E8E68)
end

const function SetEnabled(enabled: boolean)
	Tasks.Cancel("webhook")
	if not enabled then
		return
	end

	Tasks.Add("webhook", function()
		while State.Active and StateConfig.webhook do
			const interval_min = if type(StateConfig.webhook_interval) == "number"
				then math.clamp(StateConfig.webhook_interval, 1, 60)
				else 5

			const ok, err = SendStatus()
			if not ok and State.Console then
				State.Console.Warn("Periodic webhook skipped:", err)
			end

			task.wait(interval_min * 60)
		end
	end)
end

return {
	SendEmbed = SendEmbed,
	SendStatus = SendStatus,
	SendTest = SendTest,
	SetEnabled = SetEnabled,
}
