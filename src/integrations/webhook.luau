const Config = require("@s/core/config")
const StateConfig = Config.State
const Tasks = require("@s/core/tasks")
const State = require("@s/state")
const Remotes = require("@s/remotes")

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

local session_start = os.clock()

const NECTAR_ENTRIES = {
	{ Buff = "Comforting Nectar", Short = "Comforting" },
	{ Buff = "Motivating Nectar", Short = "Motivating" },
	{ Buff = "Satisfying Nectar", Short = "Satisfying" },
	{ Buff = "Refreshing Nectar", Short = "Refreshing" },
	{ Buff = "Invigorating Nectar", Short = "Invigorating" },
}

const TRACKED_ITEMS = {
	{ Key = "Ticket", Label = "Tickets" },
	{ Key = "Stinger", Label = "Stingers" },
	{ Key = "Gumdrops", Label = "Gumdrops" },
	{ Key = "Glue", Label = "Glue" },
	{ Key = "Oil", Label = "Oil" },
	{ Key = "Enzymes", Label = "Enzymes" },
	{ Key = "TropicalDrink", Label = "Tropical Drinks" },
	{ Key = "MicroConverter", Label = "Micro-Converters" },
}

const TRACKED_DRIVES = {
	{ Key = "RedDrive", Label = "Red" },
	{ Key = "BlueDrive", Label = "Blue" },
	{ Key = "WhiteDrive", Label = "White" },
	{ Key = "GlitchedDrive", Label = "Glitched" },
}

export type EmbedField = {
	name: string,
	value: string,
	inline: boolean?,
}

const function get_honey(): number
	const ok, value = pcall(function()
		return Player.CoreStats.Honey.Value
	end)
	return if ok and type(value) == "number" then value else 0
end

local honey_start = get_honey()

const function ResetStats()
	session_start = os.clock()
	honey_start = get_honey()
end

const function safe_cache(): any
	const ok, cache = pcall(Remotes.Cache)
	return if ok and type(cache) == "table" then cache else nil
end

const function build_status_fields(elapsed: number, gained: number): { EmbedField }
	const per_hour = gained / math.max(elapsed, 1) * 3600
	const fields: { EmbedField } = {
		{ name = "Uptime", value = FormatTime(elapsed), inline = true },
		{ name = "Session Honey", value = FormatNum(gained), inline = true },
		{ name = "Honey / Hour", value = FormatNum(per_hour), inline = true },
		{ name = "Active Config", value = State.ActiveConfig, inline = true },
	}
	const total_sprouts = (State :: any).TotalSprouts
	if type(total_sprouts) == "number" and total_sprouts > 0 then
		table.insert(fields, { name = "Total Sprouts", value = tostring(total_sprouts), inline = true })
	end

	const need_cache = StateConfig.webhook_balloon
		or StateConfig.webhook_items
		or StateConfig.webhook_drives
		or StateConfig.webhook_stickers
		or StateConfig.webhook_beequips
		or StateConfig.webhook_dappershop
	const cache = if need_cache then safe_cache() else nil

	if StateConfig.webhook_balloon and cache then
		const hb = cache.HiveBalloon
		const balloon = if type(hb) == "table" and type(hb.Pollen) == "number"
			then hb.Pollen
			else cache.BalloonPollen
		if type(balloon) == "number" and balloon > 0 then
			table.insert(fields, { name = "Balloon Pollen", value = FormatNum(balloon), inline = true })
		end
	end

	if StateConfig.webhook_nectars then
		const lines = {}
		const now = if workspace and type(workspace.GetServerTimeNow) == "function"
			then workspace:GetServerTimeNow()
			else os.time()
		const NECTAR_MAX_DUR = 86400
		for _, entry in NECTAR_ENTRIES do
			const ok, tile = pcall(Remotes.GetBuffTile, entry.Buff)
			if ok and type(tile) == "table" then
				local pct = "Active"
				if type(tile.TimerStart) == "number" and type(tile.TimerDur) == "number" and tile.TimerDur > 0 then
					const remaining = math.clamp((tile.TimerStart + tile.TimerDur) - now, 0, NECTAR_MAX_DUR)
					if remaining > 0 then
						const p = math.clamp(math.floor((remaining / NECTAR_MAX_DUR) * 100 + 0.5), 1, 100)
						pct = `{p}%`
					else
						continue
					end
				end
				table.insert(lines, `{entry.Short}: {pct}`)
			end
		end
		if #lines > 0 then
			table.insert(fields, { name = "Nectars", value = table.concat(lines, " | "), inline = false })
		end
	end

	if StateConfig.webhook_planters and type(debug) == "table" and type(debug.getupvalue) == "function" then
		const ok, planters = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
		if ok and type(planters) == "table" then
			const lines = {}
			for _, p in planters do
				if type(p) == "table" and p.Type and p.Active ~= false and not p.Collected then
					const pct = if type(p.GrowthPercent) == "number"
						then `{math.floor(p.GrowthPercent * 100)}%`
						else "?"
					table.insert(lines, `{tostring(p.Type)} ({pct})`)
				end
			end
			if #lines > 0 then
				table.insert(fields, { name = "Planters", value = table.concat(lines, ", "), inline = false })
			end
		end
	end

	if StateConfig.webhook_items and cache and type(cache.Eggs) == "table" then
		const parts = {}
		for _, item in TRACKED_ITEMS do
			const count = cache.Eggs[item.Key]
			if type(count) == "number" and count > 0 then
				table.insert(parts, `{item.Label}: {FormatNum(count)}`)
			end
		end
		if #parts > 0 then
			table.insert(fields, { name = "Items", value = table.concat(parts, " | "), inline = false })
		end
	end

	if StateConfig.webhook_drives and cache and type(cache.Eggs) == "table" then
		const parts = {}
		for _, drive in TRACKED_DRIVES do
			const count = cache.Eggs[drive.Key]
			if type(count) == "number" then
				table.insert(parts, `{drive.Label}: {count}`)
			end
		end
		if #parts > 0 then
			table.insert(fields, { name = "Digital Bee Drives", value = table.concat(parts, " | "), inline = false })
		end
	end

	if StateConfig.webhook_stickers and cache and type(cache.Stickers) == "table" then
		const stickers = cache.Stickers
		local book_count = 0
		if type(stickers.Book) == "table" then
			for _ in stickers.Book do
				book_count += 1
			end
		end
		const stack_count = if type(stickers.Stack) == "table" and type(stickers.Stack.IDs) == "table"
			then #stickers.Stack.IDs
			else 0
		const book_cap = if type(stickers.BookSize) == "number" then stickers.BookSize else book_count
		table.insert(
			fields,
			{ name = "Stickers", value = `Book: {book_count}/{book_cap} | Stack: {stack_count}`, inline = true }
		)
	end

	if StateConfig.webhook_beequips and cache then
		const bq = (cache :: any).Beequips
		if type(bq) == "table" then
			local stored = 0
			for _ in bq do
				stored += 1
			end
			table.insert(fields, { name = "Beequips", value = `Stored: {stored}`, inline = true })
		end
	end

	-- Keep the old config key so existing opt-outs continue to apply.
	if StateConfig.webhook_dappershop and cache and type(cache.ToyTimes) == "table" then
		const last = cache.ToyTimes.Samovar
		if type(last) == "number" and last > 0 then
			table.insert(fields, { name = "Samovar", value = `Last used {FormatTime(math.max(0, os.time() - last))} ago`, inline = true })
		end
	end

	if StateConfig.webhook_console and State.Console and State.Console.GetRecentLines then
		const ok, lines = pcall(State.Console.GetRecentLines, 8)
		if ok and type(lines) == "table" and #lines > 0 then
			local text = table.concat(lines, "\n")
			if #text > 950 then
				text = text:sub(#text - 949)
			end
			table.insert(fields, { name = "Console", value = "```\n" .. text .. "\n```", inline = false })
		end
	end

	return fields
end

const function send_to(
	url: string,
	title: string,
	description: string,
	fields: { EmbedField }?,
	color: number?
): (boolean, string?)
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
			text = `Atlas Clean - {exec_name}`,
		},
	}

	const payload = HttpService:JSONEncode({
		username = "Atlas Clean",
		avatar_url = GetUrl("icon.png"),
		embeds = { embed },
	})

	const _, status = HttpRequest({
		Method = "POST",
		Url = url,
		Headers = { ["Content-Type"] = "application/json" },
		Body = payload,
	}, "Failed to send webhook:")

	if status == 200 or status == 204 then
		return true, nil
	end

	return false, if status then `HTTP status {status}` else "Webhook request failed. Check the console."
end

const function SendEmbed(title: string, description: string, fields: { EmbedField }?, color: number?): (boolean, string?)
	return send_to(StateConfig.webhook_url, title, description, fields, color)
end

const function TestGraphDestination(): (boolean, string?)
	return send_to(StateConfig.webhook_graph_url, "Atlas Clean Graph Destination Test",
		"Discord can receive messages at this URL. This test does not use the graph relay.", nil, 0x1E8E68)
end

const function SendStatus(): (boolean, string?)
	if not IsValidDiscordWebhook(StateConfig.webhook_url) then
		return false, "Invalid or unset Discord webhook URL (must start with https://discord.com/api/webhooks/)"
	end
	const current_honey = get_honey()
	const elapsed = math.max(os.clock() - session_start, 1)
	const gained = current_honey - honey_start
	const fields = build_status_fields(elapsed, gained)

	return SendEmbed(
		"Atlas Clean Status Update",
		`Player: {if StateConfig.anonymous then "[Anonymous]" else Player.Name}`,
		fields
	)
end

const function SendTest(): (boolean, string?)
	return SendEmbed("Atlas Clean Webhook Test", "Webhook configuration is valid and reachable.", nil, 0x1E8E68)
end

const function NotifyQuestDone(npc_name: string, quest_name: string)
	if not StateConfig.webhook or not StateConfig.webhook_quest_done then
		return
	end
	task.spawn(SendEmbed, "Quest Completed", `{npc_name}: {quest_name}`, nil, 0x2E7D32)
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
	BuildStatusFields = build_status_fields,
	ResetStats = ResetStats,
	SendEmbed = SendEmbed,
	SendStatus = SendStatus,
	SendTest = SendTest,
	TestGraphDestination = TestGraphDestination,
	NotifyQuestDone = NotifyQuestDone,
	SetEnabled = SetEnabled,
}
