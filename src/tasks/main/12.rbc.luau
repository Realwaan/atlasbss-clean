const Config = require("@s/core/config")
const StateConfig = Config.Values
const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context

const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Player = Services.LocalPlayer
const Items = require("@s/listeners/state").Items
const Field = require("@s/movement/field")
const Move = require("@s/movement").Move
const RBC = require("@s/features/rbc")
const Amulets = require("@s/features/amulets")

local upgrade_rerolls = 0
local last_gumdrop = 0

const function chase_rbc_mob(round: number): boolean
	const want_gold = StateConfig["rbc_gold_cog"] == true
	const max_gold = if type(StateConfig["rbc_gold_cog_max"]) == "number" then StateConfig["rbc_gold_cog_max"] else 6
	const buckets = if want_gold and round <= max_gold
		then { Items.GoldCog, Items.Cog, Items.CogTurret, Items.Mech, Items.MegaMech }
		else { Items.Cog, Items.CogTurret, Items.Mech, Items.MegaMech }

	for _, bucket in buckets do
		if type(bucket) ~= "table" then
			continue
		end
		for _, ent in bucket do
			const pos = if type(ent) == "table" and ent.Model and ent.Model.PrimaryPart
				then ent.Model.PrimaryPart.Position
				elseif type(ent) == "table" and ent.Position then ent.Position
				else nil
			if pos then
				Move(pos + Vector3.new(0, 3, 0), "RBC Mob")
				return true
			end
		end
	end
	return false
end

Manager.Add("rbc", function()
	if StateConfig["rbc_enabled"] ~= true then
		Manager.EnabledTasks.rbc = nil
		return true
	end

	pcall(Amulets.StartListener)
	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" then
		return true
	end

	const active = RBC.GetActiveChallenge(cache)
	if not active then
		-- Try buying Robo Pass / Drives before starting a new RBC run
		if RBC.TryBuyDrivesAndPass(cache) then
			return true
		end
		const npcs = if workspace then workspace:FindFirstChild("NPCs") else nil
		const robo = if npcs then npcs:FindFirstChild("Robo Bear") else nil
		const platform = if robo then robo:FindFirstChild("Platform") else nil
		if platform and platform:IsA("BasePart") then
			if State.Console then
				State.Console.Status(true, "Starting Robo Bear Challenge")
			end
			if Move(platform.Position + Vector3.new(0, 3, 0), "Robo Bear") then
				task.wait(0.25)
				pcall(Remotes.Button, "NPCs", false, Player, robo)
				task.wait(0.6)
			end
		end
		return true
	end

	const round = if type(active.Round) == "number" then active.Round else 1
	const min_stop = if type(StateConfig["rbc_disable_at_round_min"]) == "number"
		then StateConfig["rbc_disable_at_round_min"]
		else 15

	-- Stop / Quit round boundaries
	if StateConfig["rbc_quit_at_round"] == true and round >= min_stop then
		pcall(Remotes.Event.RoboBearRoundEnd, true)
		pcall(Remotes.Event.RoboBearClaimRewards)
		return true
	end
	if StateConfig["rbc_disable_at_round"] == true and round >= min_stop then
		Config.Set("rbc_enabled", false)
		if State.Notify then
			State.Notify("Auto RBC", `Paused at Round {round} for manual play`, { Type = "info" })
		end
		return true
	end

	-- Phase 1: Bee selection
	if type(active.ActiveBeeOptions) == "table" and #active.ActiveBeeOptions > 0 then
		const rerolls = if type(active.RoundBeeRerolls) == "number" then active.RoundBeeRerolls else 0
		const idx, should_reroll = RBC.PickBestBeeIndex(active.ActiveBeeOptions, rerolls)
		if should_reroll then
			pcall(Remotes.Event.RoboBearReroll)
		elseif idx then
			pcall(Remotes.Event.RoboBearBeeSelect, idx)
		end
		task.wait(0.4)
		return true
	end

	-- Phase 2: Upgrade shop
	if type(active.ActiveUpgradeOptions) == "table" and #active.ActiveUpgradeOptions > 0 and active.InUpgradeShop == true then
		const cogs = if type(active.Cogs) == "number" then active.Cogs else 0
		const uidx = RBC.PickUpgradeIndex(active.ActiveUpgradeOptions, cogs)
		if uidx then
			pcall(Remotes.Event.RoboBearUpgradeSelect, uidx)
			task.wait(0.35)
			const max_u_reroll = if type(StateConfig["rbc_reroll_upgrades_max"]) == "number"
				then StateConfig["rbc_reroll_upgrades_max"]
				else 2
			if StateConfig["rbc_reroll_upgrades"] == true and upgrade_rerolls < max_u_reroll then
				upgrade_rerolls += 1
				pcall(Remotes.Event.RoboBearReroll)
				task.wait(0.35)
			end
			return true
		end
		upgrade_rerolls = 0
		RBC.ApplyRoundEquipment(round, nil)
		RBC.ApplyRoundBoosts(cache, round)
		pcall(Remotes.Event.RoboBearRoundStart)
		task.wait(0.5)
		return true
	end

	-- Phase 3: Quest selection
	if type(active.ActiveQuestOptions) == "table" and #active.ActiveQuestOptions > 0 then
		const qidx, should_reroll = RBC.PickBestQuestIndex(active.ActiveQuestOptions, round)
		if should_reroll then
			pcall(Remotes.Event.RoboBearReroll)
		elseif qidx then
			pcall(Remotes.Event.RoboBearQuestSelect, qidx)
		end
		task.wait(0.4)
		return true
	end

	-- Phase 4: Challenge ended -> claim rewards (hands Cog Amulet offer to Amulets listener)
	if active.Completed == true or active.Failed == true then
		pcall(Remotes.Event.RoboBearClaimRewards)
		task.wait(0.6)
		return true
	end

	-- Phase 5: Active round execution
	if State.Console then
		State.Console.Status(true, `RBC Round {round}`)
	end
	RBC.ApplyRoundEquipment(round, active.QuestColor)

	if RBC.CheckHomepageReady(cache, round) then
		-- Digital Bee / Homepage priority field focus
	end

	if StateConfig["rbc_precise"] == true then
		const min_p = if type(StateConfig["rbc_precise_min"]) == "number" then StateConfig["rbc_precise_min"] else 5
		if round >= min_p then
			const _, combo = Remotes.GetBuffInfo("Precision")
			if not combo or combo < 10 then
				Context.MaintainPrecision = true
			end
		end
	end

	if chase_rbc_mob(round) then
		return true
	end

	const target_field = RBC.ResolveRBCField(active.QuestColor)
	if target_field ~= State.FieldName then
		Field.Set(target_field, true, true)
	end

	if StateConfig["rbc_goo_method"] == "Gumdrops" and (os.clock() - last_gumdrop) >= 4 then
		last_gumdrop = os.clock()
		pcall(Remotes.Event.PlayerActivesCommand, { Name = "Gumdrops" })
	end

	return "farm"
end)

if StateConfig["rbc_enabled"] == true then
	Manager.EnabledTasks.rbc = true
end

return true