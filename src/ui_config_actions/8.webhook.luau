const Config = require("@s/core/config")
const OnChange = Config.OnChange
const StateConfig = Config.State
const State = require("@s/state")

const Integrations = require("@s/integrations")
const IsValidDiscordWebhook = Integrations.IsValidDiscordWebhook
const Webhook = require("@s/integrations/webhook")

OnChange("webhook", function(value)
	if type(value) == "boolean" then
		Webhook.SetEnabled(value)
	end
end)

OnChange("webhook_interval", function()
	if StateConfig.webhook then
		Webhook.SetEnabled(true)
	end
end)

OnChange("webhook_url", function(value)
	if type(value) == "string" and value ~= "" and not IsValidDiscordWebhook(value) then
		const notify = State.Notify
		if notify then
			notify("Webhook", "Invalid Discord webhook URL format", { Type = "error" })
		end
	end
end)

OnChange("webhook_graph_url", function(value)
	if type(value) == "string" and value ~= "" and not IsValidDiscordWebhook(value) then
		const notify = State.Notify
		if notify then
			notify("Graph Webhook", "Invalid Discord webhook URL format", { Type = "error" })
		end
	end
end)

OnChange("webhook_test", function()
	const notify = assert(State.Notify)
	const ok, err = Webhook.SendTest()
	if ok then
		notify("Webhook", "Sent test webhook message", { Type = "success" })
	else
		notify("Webhook", err or "Failed to send test webhook", { Type = "error" })
	end
end)

OnChange("webhook_graph_test", function()
	const notify = assert(State.Notify)
	if not IsValidDiscordWebhook(StateConfig.webhook_graph_url) then
		notify("Graph Webhook", "Set a valid Discord webhook URL first", { Type = "error" })
		return
	end
	if not StateConfig.enable_websocket then
		notify("Graph Webhook", "Enable Websocket in Settings to request live graphs", { Type = "error" })
		return
	end
	notify("Graph Webhook", "Graph webhook URL validated; waiting for WebSocket graph relay", { Type = "success" })
end)

OnChange("dashboard_copy", function()
	const notify = assert(State.Notify)
	const url = Integrations.GetUrl("", "dashboard")
	const ok, err = pcall(setclipboard, url)
	if ok then
		notify("Dashboard", `Copied dashboard link to clipboard ({url})`, { Type = "success" })
	else
		notify("Dashboard", `Clipboard unavailable: {err}`, { Type = "error" })
	end
end)

return true
