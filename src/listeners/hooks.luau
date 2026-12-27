const Items = require("@s/listeners/state").Items
const Listeners = require("@s/core/listeners")
const Tasks = require("@s/core/tasks")
const Config = require("@s/core/config")
const StateConfig = Config.State
const Webhook = require("@s/integrations/webhook")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const GuiService = Services.GuiService
const TeleportService = Services.TeleportService :: any

const expire_buckets = {
	Items.Shower,
	Items.CrabCoconut,
	Items.ComboCoconut,
	Items.Coconut,
	Items.PuffshroomSpore,
}

-- stylua: ignore
Listeners.Add("antiafk", Player.Idled:Connect(function()
	Services.VirtualUser:ClickButton2(Vector2.new())
end))

-- Auto-rejoin & disconnect webhook alert on Roblox disconnect error prompt
local disconnect_handled = false
Listeners.Add("disconnect_watch", GuiService.ErrorMessageChanged:Connect(function()
	const err_msg = GuiService:GetErrorMessage()
	if type(err_msg) ~= "string" or err_msg == "" or disconnect_handled then
		return
	end
	disconnect_handled = true

	if StateConfig.webhook and StateConfig.webhook_disconnect then
		const ping_id = StateConfig.webhook_disconnect_id
		const ping = if type(ping_id) == "string" and ping_id:match("^%d+$") then `<@{ping_id}> ` else ""
		task.spawn(function()
			Webhook.SendEmbed("Disconnected from Bee Swarm Simulator", `{ping}{err_msg}`, nil, 0xC62828)
		end)
	end

	if StateConfig.auto_rejoin then
		task.delay(3, function()
			pcall(function()
				TeleportService:Teleport(game.PlaceId, Player)
			end)
		end)
	end
end))

Tasks.Add("items", function()
	const clock = os.clock
	const wait = task.wait
	const min = math.min
	const clamp = math.clamp

	const duped_id_map = Items.DupedIdMap
	const tokens_id_map = Items.TokensIdMap
	const petals_id_map = Items.PetalsIdMap
	const fields = Items.Field

	const precise = Items.Precise
	const precise_group = Items.PreciseGroup
	const precise_collected = Items.PreciseCollected

	const flames = Items.Flame
	const cog_saws = Items.CogSaw
	const bubbles = Items.Bubble

	const petal_buckets = {}
	for _, data in fields do
		if data then
			petal_buckets[#petal_buckets + 1] = data.Petal
		end
	end
	const expire_count = #expire_buckets
	const petal_count = #petal_buckets

	while true do
		const now = clock()
		local nextwake = 1

		for pos, flame in flames do
			const remaining = flame.End - now

			if remaining <= 0 then
				flames[pos] = nil
			elseif remaining <= 1 then
				flame.Active = false
				nextwake = min(nextwake, remaining)
			else
				nextwake = min(nextwake, remaining - 1)
			end
		end

		for id, data in tokens_id_map do
			const remaining = data.End - now

			if remaining <= 0 then
				tokens_id_map[id] = nil
				data.Bucket1[id] = nil

				const bucket2 = data.Bucket2
				if bucket2 then
					bucket2[id] = nil
				end
			else
				nextwake = min(nextwake, remaining)
			end
		end

		for id, data in precise do
			const remaining = data.End - now

			if remaining <= 0 then
				precise[id] = nil
				precise_group[id] = nil
				precise_collected[id] = nil
			else
				nextwake = min(nextwake, remaining)
			end
		end

		for id, token in duped_id_map do
			const remaining = token.End - now

			if remaining <= 0 then
				duped_id_map[id] = nil
				token.Bucket[id] = nil
			else
				nextwake = min(nextwake, remaining)
			end
		end

		for i = 1, expire_count do
			const bucket = expire_buckets[i]
			for pos, data in bucket do
				const remaining = data.End - now

				if remaining <= 0 then
					bucket[pos] = nil
				else
					nextwake = min(nextwake, remaining)
				end
			end
		end

		for data in cog_saws do
			const remaining = data.End - now

			if remaining <= 0 then
				cog_saws[data] = nil
			else
				nextwake = min(nextwake, remaining)
			end
		end

		for id, bubble in bubbles do
			const bend = (bubble :: any).End
			if bend then
				const remaining = bend - now
				if remaining <= 0 then
					bubbles[id] = nil
				else
					nextwake = min(nextwake, remaining)
				end
			end
		end

		for i = 1, petal_count do
			const petals = petal_buckets[i]
			for key, entry in petals do
				const end_time = if type(entry) == "table" then (entry :: any).End else (entry :: number)
				const remaining = end_time - now

				if remaining <= -0.25 then
					petals[key] = nil
					if type(entry) == "table" and (entry :: any).ID ~= nil and petals_id_map then
						petals_id_map[(entry :: any).ID] = nil
					end
				elseif remaining > 0 then
					nextwake = min(nextwake, remaining)
				else
					nextwake = min(nextwake, 0.25)
				end
			end
		end

		wait(clamp(nextwake, 0.05, 1))
	end
end)

require("@s/listeners/events/monsters")
require("@s/listeners/events/particles")

require("@s/listeners/functions/alerts")
require("@s/listeners/functions/monsters")
require("@s/listeners/functions/movement")
require("@s/listeners/functions/particles")
require("@s/listeners/functions/tokens")
return true
