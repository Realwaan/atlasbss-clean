const StateConfig = require("@s/core/config").State
const StateFollow = require("@s/tasks/main/30.follow")

const Tasks = require("@s/core/tasks")
const FieldNames = require("@s/movement/field").FieldNames

const Integrations = require("@s/integrations")
const HttpRequest = Integrations.Req
const GetUrl = Integrations.GetUrl
const IsValidDiscordWebhook = Integrations.IsValidDiscordWebhook
const BuildMultipartPNG = Integrations.BuildMultipartPNG

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const Players = Services.Players
const Player = Services.LocalPlayer
const HttpService = Services.HttpService

const MIN_BACKOFF = 5
const MAX_BACKOFF = 60

local closing = false
local generation = 0
local socket: typeof(WebSocket.connect(nil :: any))?

const function close_socket()
	if socket then
		const s = socket
		socket = nil
		pcall(function()
			s:Close()
		end)
	end
end

const function send_follow_state(active_socket: typeof(WebSocket.connect(nil :: any)), console: any)
	const saved = StateConfig.follow
	const player = if saved ~= "None" then Players:FindFirstChild(saved) else nil

	const msg = HttpService:JSONEncode({
		type = "follow",
		data = if saved ~= "None" and player and player:IsA("Player") then player.UserId else nil,
	})

	if _G.dev then
		console.Log("Sending", msg)
	end

	pcall(function()
		active_socket:Send(msg)
	end)
end

const function connect_loop(my_gen: number)
	if not WebSocket or not WebSocket.connect then
		const console = State.Console
		if console then
			console.Error("Executor does not support WebSocket.connect")
		end
		return
	end

	local backoff = MIN_BACKOFF

	while State.Active and not closing and generation == my_gen do
		const url = GetUrl(tostring(Player.UserId), "websocket")
		const console = assert(State.Console)

		if url:sub(1, 5) == "ws://" then
			console.Warn("WebSocket endpoint uses unencrypted ws:// transport:", url)
		end

		const start = os.clock()
		const ok, res = pcall(WebSocket.connect, url)

		if not State.Active or closing or generation ~= my_gen then
			if ok and res then
				pcall(function()
					res:Close()
				end)
			end
			return
		end

		if not ok or not res then
			console.Error("Failed to connect to websocket:", res)
			task.wait(backoff)
			backoff = math.min(backoff * 2, MAX_BACKOFF)
			continue
		end

		backoff = MIN_BACKOFF
		console.Log("Connected to websocket in", math.floor((os.clock() - start) * 100) / 100, "seconds")
		socket = res

		local closed_flag = false

		res.OnMessage:Connect(function(message)
			-- stylua: ignore
			if socket ~= res or not State.Active or closing or not StateConfig.enable_websocket or type(message) ~= "string" then return end
			const char = string.sub(message, 1, 1)

			if char == "{" then
				if _G.dev then
					console.Log("Received", message)
				end

				const decoded_ok, content = pcall(HttpService.JSONDecode, HttpService, message)
				if not decoded_ok or type(content) ~= "table" or type(content.type) ~= "string" then
					return
				end

				if content.type == "farm_field" then
					if StateConfig.follow ~= "None" and type(content.field) == "string" and FieldNames[content.field] and not StateConfig.follow_fields_bl[content.field] then
						StateFollow.Following = true

						const t1 = State.Task1
						if t1 and t1.Name == "setfield" then
							Context.Cancelled = true
						end

						StateFollow.Field = content.field
					end
				elseif content.type == "follow_stop" then
					StateFollow.Following = nil
					StateFollow.Field = nil
				elseif content.type == "followed" then
					if type(content.value) == "boolean" or content.value == nil then
						StateFollow.Followed = content.value
					end
				elseif content.type == "planter_times" then
					--todo plantersdata.timers = content.data
				end

				if socket == res and content._id ~= nil then
					pcall(function()
						res:Send(HttpService:JSONEncode({
							_id = content._id,
							type = "ack",
						}))
					end)
				end
			elseif char == "g" and StateConfig.webhook_graph == true then
				const webhook_url = StateConfig.webhook_graph_url
				if not IsValidDiscordWebhook(webhook_url) then
					console.Warn("Skipped graph upload: invalid or unset Discord webhook URL")
					return
				end

				const exec_name = if identifyexecutor then tostring(identifyexecutor()) else "Unknown"
				const json = HttpService:JSONEncode({
					username = "Atlas BSS",
					avatar_url = GetUrl("icon.png"),
					embeds = {
						{
							author = {
								name = `{if string.sub(message, 2, 2) == "t" then "Webhook Test" else "Atlas BSS"} - {exec_name}`,
								icon_url = GetUrl("icon.png"),
							},
							image = {
								url = "attachment://image.png",
							},
						},
					},
				})

				const png_bytes = string.sub(message, 3)
				const form_data, content_type, build_err = BuildMultipartPNG(json, png_bytes)
				if not form_data or not content_type then
					console.Warn("Rejected invalid graph payload from websocket:", build_err)
					return
				end

				HttpRequest({
					Method = "POST",
					Url = webhook_url,
					Headers = { ["Content-Type"] = content_type },
					Body = form_data,
				}, "Failed to send graph:")
			end
		end)

		res.OnClose:Connect(function()
			closed_flag = true
			if socket ~= res then return end
			socket = nil

			StateFollow.Field = nil
			StateFollow.Following = nil
			StateFollow.Followed = nil

			if not State.Active or closing then
				return
			end

			console.Warn("Connection to websocket closed")

			const t1 = State.Task1
			if t1 and t1.Name == "setfield" then
				Context.Cancelled = true
			end
		end)

		send_follow_state(res, console)

		while State.Active and not closing and generation == my_gen and not closed_flag do
			task.wait(1)
		end

		if State.Active and not closing and generation == my_gen then
			task.wait(backoff)
			backoff = math.min(backoff * 2, MAX_BACKOFF)
		end
	end
end

const function close()
	generation += 1
	closing = true
	close_socket()
	StateFollow.Following = nil
	StateFollow.Field = nil
	StateFollow.Followed = nil
end

const function SendFollowState()
	const active = socket
	if active and State.Active and not closing then
		send_follow_state(active, State.Console)
	end
end

const toggle = function(enabled: boolean)
	if not enabled then
		close()
		Tasks.Cancel("websocket")
		return
	end

	close()
	Tasks.Cancel("websocket")
	closing = false
	const my_gen = generation
	Tasks.Add("websocket", function()
		connect_loop(my_gen)
	end)
end

return setmetatable({
	SendFollowState = SendFollowState,
}, {
	__call = function(_, enabled: boolean)
		return toggle(enabled)
	end,
})
