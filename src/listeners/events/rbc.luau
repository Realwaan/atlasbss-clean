const Context = require("@s/state").Context
const EnabledTasks = require("@s/core/manager").EnabledTasks
const Listeners = require("@s/core/listeners")
const Events = require("@s/remotes").Events
const RBC = require("@s/features/rbc")

const function find_event(name: string): any
	if not Events then
		return nil
	end
	if type(Events.FindFirstChild) == "function" then
		const ev = Events:FindFirstChild(name)
		return if ev then (ev :: any).OnClientEvent else nil
	end
	const ev = (Events :: any)[name]
	return if ev then ev.OnClientEvent else nil
end

const function on_bee_select(options: any)
	const live = RBC.LiveState
	live.Phase = "Bee"
	live.BeeOptions = if type(options) == "table" then options else nil
	live.UpgradeOptions = nil
	live.QuestOptions = nil
	EnabledTasks.rbc = true
	Context.Cancelled = true
end

const function on_upgrade_select(options: any)
	const live = RBC.LiveState
	live.Phase = "Upgrade"
	live.UpgradeOptions = if type(options) == "table" then options else nil
	live.BeeOptions = nil
	live.QuestOptions = nil
	EnabledTasks.rbc = true
	Context.Cancelled = true
end

const function on_quest_select(options: any, max_rerolls: any)
	const live = RBC.LiveState
	live.Phase = "Quest"
	live.QuestOptions = if type(options) == "table" then options else nil
	live.MaxQuestRerolls = if type(max_rerolls) == "number" then max_rerolls else 0
	live.BeeOptions = nil
	live.UpgradeOptions = nil
	EnabledTasks.rbc = true
	Context.Cancelled = true
end

const function on_round_start()
	const live = RBC.LiveState
	live.Phase = "Round"
	live.BeeOptions = nil
	live.UpgradeOptions = nil
	live.QuestOptions = nil
	EnabledTasks.rbc = true
	Context.Cancelled = true
end

const function on_round_end()
	const live = RBC.LiveState
	live.Phase = "Idle"
	Context.Cancelled = true
end

const function on_challenge_end()
	const live = RBC.LiveState
	live.Phase = "End"
	live.BeeOptions = nil
	live.UpgradeOptions = nil
	live.QuestOptions = nil
	Context.Cancelled = true
end

const KEYS = { "rbc1", "rbc2", "rbc3", "rbc4", "rbc5", "rbc6" }

return function(enabled: boolean)
	if enabled and not Listeners.Get("rbc1") then
		const bindings: { { Key: string, Event: string, Fn: (...any) -> () } } = {
			{ Key = "rbc1", Event = "RoboBearRoundStart", Fn = on_round_start },
			{ Key = "rbc2", Event = "RoboBearRoundEnd", Fn = on_round_end },
			{ Key = "rbc3", Event = "RoboBearBeeSelect", Fn = on_bee_select },
			{ Key = "rbc4", Event = "RoboBearUpgradeSelect", Fn = on_upgrade_select },
			{ Key = "rbc5", Event = "RoboBearQuestSelect", Fn = on_quest_select },
			{ Key = "rbc6", Event = "RoboBearChallengeEnd", Fn = on_challenge_end },
		}
		for _, b in ipairs(bindings) do
			const sig = find_event(b.Event)
			if sig then
				Listeners.Add(b.Key, sig:Connect(b.Fn))
			end
		end
	elseif not enabled then
		for _, k in ipairs(KEYS) do
			Listeners.Disconnect(k)
		end
		RBC.ResetLiveState()
	end
end