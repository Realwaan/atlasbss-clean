const Config = require("@s/core/config")
const StateConfig = Config.Values
const Remotes = require("@s/remotes")
const Services = require("@s/services")
const State = require("@s/state")
const Listeners = require("@s/core/listeners")

export type AmuletKind = "kb" | "snail" | "ant" | "star" | "cog"

export type AmuletOffer = {
	Type: string,
	Group: string?,
	Stats: { [string]: number }?,
	Passives: { string }?,
	ModsDescription: string?,
}

const KIND_CONFIG: { [AmuletKind]: { EnabledKey: string, OldKey: string?, GroupName: string, MatchPrefix: string } } = {
	kb = { EnabledKey = "amulet_kb", OldKey = "amulet_kb_old", GroupName = "King Beetle", MatchPrefix = "King Beetle" },
	snail = { EnabledKey = "amulet_snail", OldKey = "amulet_snail_old", GroupName = "Shell", MatchPrefix = "Shell" },
	ant = { EnabledKey = "amulet_ant", OldKey = "amulet_ant_old", GroupName = "Ant", MatchPrefix = "Ant" },
	star = { EnabledKey = "star_amulet", OldKey = nil, GroupName = "Star", MatchPrefix = "Star" },
	cog = { EnabledKey = "amulet_cog", OldKey = "amulet_cog_old", GroupName = "Cog", MatchPrefix = "Cog" },
}

const function detect_kind(amulet_type: string, group: string?): AmuletKind?
	const hay = (tostring(amulet_type) .. " " .. tostring(group or "")):lower()
	if hay:find("king beetle", 1, true) then
		return "kb"
	elseif hay:find("shell", 1, true) then
		return "snail"
	elseif hay:find("ant", 1, true) then
		return "ant"
	elseif hay:find("star", 1, true) then
		return "star"
	elseif hay:find("cog", 1, true) then
		return "cog"
	end
	return nil
end

const function is_keep_old(kind: AmuletKind): boolean
	if kind == "kb" then
		return StateConfig["amulet_kb_old"] == true
	elseif kind == "snail" then
		return StateConfig["amulet_snail_old"] == true
	elseif kind == "ant" then
		return StateConfig["amulet_ant_old"] == true
	elseif kind == "cog" then
		return StateConfig["amulet_cog_old"] == true
	end
	return false
end

const function EvaluateOffer(kind: AmuletKind, offer: AmuletOffer): (boolean, string)
	const meta = KIND_CONFIG[kind]
	if not meta then
		return false, "Unknown amulet kind"
	end
	if is_keep_old(kind) then
		return false, "Auto Keep Old enabled"
	end

	const req_stats = StateConfig[`amulet_cfg_{kind}_stats`]
	const req_passives = StateConfig[`amulet_cfg_{kind}_passives`]
	const min_matches = StateConfig[`amulet_cfg_{kind}_min_stats`]
	const min_needed = if type(min_matches) == "number" then min_matches else 0

	const offer_stats = if type(offer.Stats) == "table" then offer.Stats else {}
	const offer_passives = if type(offer.Passives) == "table" then offer.Passives else {}

	-- Check required passives (for Star / Supreme Amulets)
	if type(req_passives) == "table" and next(req_passives) then
		local wanted_count = 0
		local matched_passives = 0
		for pname, wanted in req_passives do
			if wanted == true then
				wanted_count += 1
				for _, actual in offer_passives do
					if actual == pname then
						matched_passives += 1
						break
					end
				end
			end
		end
		const need_double = kind == "star" and StateConfig["star_amulet_double"] == true
		const required_passives = if need_double then math.min(2, wanted_count) else math.min(1, wanted_count)
		if matched_passives < required_passives then
			return false, `Passives {matched_passives}/{required_passives}`
		end
	end

	-- Check desired stats match count
	if type(req_stats) == "table" and next(req_stats) then
		local matched = 0
		for sname, wanted in req_stats do
			if wanted == true and offer_stats[sname] ~= nil and offer_stats[sname] > 0 then
				matched += 1
			end
		end
		if matched < min_needed then
			return false, `Stats {matched}/{min_needed}`
		end
		return true, `Matched {matched} stat(s)`
	end

	return true, "No filter restrictions"
end

const function close_rewards_popup()
	const rs = Services.ReplicatedStorage
	const gui = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("Gui") else nil
	const popup_mod = if gui and type(gui.FindFirstChild) == "function" then gui:FindFirstChild("RewardsPopUp") else nil
	if popup_mod then
		const ok, popup = pcall(require, popup_mod)
		if ok and type(popup) == "table" and type(popup.Close) == "function" then
			pcall(popup.Close)
		end
	end
end

const function HandleOffer(offer: AmuletOffer): (boolean, string)
	const kind = detect_kind(offer.Type, offer.Group)
	if not kind then
		return false, "Unrecognized amulet type"
	end
	const meta = KIND_CONFIG[kind]
	if StateConfig[meta.EnabledKey] ~= true then
		return false, `Auto {meta.GroupName} Amulet disabled`
	end

	const accept, reason = EvaluateOffer(kind, offer)
	const group = offer.Group or meta.GroupName
	if accept then
		pcall(Remotes.Event.ClientAcceptAmulet, group, offer.Type, offer.ModsDescription or "")
		close_rewards_popup()
		if State.Console then
			State.Console.Log(`Accepted {offer.Type}: {reason}`)
		end
		if kind == "star" then
			-- Auto Star Amulet stops immediately on finding a match
			Config.Set("star_amulet", false)
			if State.Notify then
				State.Notify("Star Amulet Found", `Accepted {offer.Type} ({reason})`, { Type = "success" })
			end
		end
		return true, reason
	else
		pcall(Remotes.Event.ClientRejectAmulet, group, offer.Type)
		close_rewards_popup()
		if State.Console then
			State.Console.Log(`Rejected {offer.Type}: {reason}`)
		end
		return false, reason
	end
end

const function get_amulets_module(): any
	const rs = Services.ReplicatedStorage
	const mod = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("Amulets") else nil
	if mod then
		const ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			return res
		end
	end
	return nil
end

const function ExtractAmuletFromRewards(payload: any): any?
	if type(payload) ~= "table" then
		return nil
	end
	if payload.Category == "Amulet" and type(payload.Type) == "string" then
		return payload
	end
	for _, entry in ipairs(payload) do
		if type(entry) == "table" and entry.Category == "Amulet" and type(entry.Type) == "string" then
			return entry
		end
	end
	if type(payload.Type) == "string" then
		return payload
	end
	return nil
end

const function StartListener()
	if Listeners.Get("amulet_prompt") then
		return
	end
	const events = Remotes.Events
	-- Verified against BSS ClientScripts/Listeners/ItemListener.luau: ServerOfferReward(rewardsList, amuletsTable, title)
	const reward_ev = if events and type(events.FindFirstChild) == "function"
		then events:FindFirstChild("ServerOfferReward")
		elseif type(events) == "table" then events.ServerOfferReward
		else nil
	const sig = if reward_ev then (reward_ev :: any).OnClientEvent else nil
	if not sig then
		return
	end

	Listeners.Add(
		"amulet_prompt",
		sig:Connect(function(rewards_payload: any)
			const amulet_data = ExtractAmuletFromRewards(rewards_payload)
			if not amulet_data then
				return
			end
			const amod = get_amulets_module()
			const group = if amod and type(amod.GetGroup) == "function"
				then amod.GetGroup(amulet_data.Type)
				else nil
			const desc = if amod and type(amod.ModsDescription) == "function"
				then amod.ModsDescription(amulet_data)
				else ""
			const stats: { [string]: number } = {}
			if type(amulet_data.Mods) == "table" then
				for _, m in amulet_data.Mods do
					if type(m) == "table" and type(m[1]) == "string" and type(m[2]) == "number" then
						stats[m[1]] = m[2]
					end
				end
			end
			const passives: { string } = {}
			if type(amulet_data.Passives) == "table" then
				for _, p in amulet_data.Passives do
					if type(p) == "string" then
						table.insert(passives, p)
					end
				end
			end
			task.delay(0.75, function()
				HandleOffer({
					Type = amulet_data.Type,
					Group = group,
					Stats = stats,
					Passives = passives,
					ModsDescription = desc,
				})
			end)
		end)
	)
end

return {
	KindConfig = KIND_CONFIG,
	DetectKind = detect_kind,
	ExtractAmuletFromRewards = ExtractAmuletFromRewards,
	EvaluateOffer = EvaluateOffer,
	HandleOffer = HandleOffer,
	StartListener = StartListener,
}