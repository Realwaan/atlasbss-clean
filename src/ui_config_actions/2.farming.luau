const Types = require("@s/types")

const Config = require("@s/core/config")
const OnChange = Config.OnChange
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Manager = require("@s/core/manager")
const EnabledTasks = Manager.EnabledTasks

const FaceToggle = require("@s/features/face")
const BalloonsToggle = require("@s/listeners/events/balloons")
const BloomsToggle = require("@s/listeners/functions/blooms")
const DupedToggle = require("@s/listeners/functions/duped")
const MarksToggle = require("@s/listeners/functions/marks")
const AlertsToggle = require("@s/listeners/events/alerts")
const PassivesToggle = require("@s/listeners/events/passives")
const StateFollow = require("@s/tasks/main/30.follow")

const function sync_follow_task(value: Types.ConfigValue?)
	const active = type(value) == "string" and value ~= "" and value ~= "None"
	StateFollow.Field = nil
	StateFollow.Following = nil
	StateFollow.Followed = nil
	EnabledTasks.follow = if active then true else nil
	const t1 = State.Task1
	if t1 and (t1.Name == "setfield" or t1.Name == "follow") then
		Context.Cancelled = true
	end
	const ok_ws, ws = pcall(require, "@s/integrations/websocket")
	if ok_ws and type(ws) == "table" and type(ws.SendFollowState) == "function" then
		ws.SendFollowState()
	end
end

const function sync_duped_hooks()
	const active = StateConfig.duped_tokens == true
		or StateConfig.quest_duped_tokens == true
		or StateConfig.hide_duped_tokens == true
	pcall(DupedToggle, active)
	pcall(AlertsToggle, StateConfig.duped_tokens == true or StateConfig.quest_duped_tokens == true)
end

const function sync_overlap_task()
	EnabledTasks.overlap = if StateConfig.balloons == true or StateConfig.marks == true then true else nil
end

const function sync_balloons_hooks()
	const active = StateConfig.balloons == true
		or StateConfig.face_balloons == true
		or StateConfig.face_gballoons == true
		or StateConfig.hide_balloons == true
	pcall(BalloonsToggle, active)
	sync_overlap_task()
end

const function sync_marks_hooks()
	const active = StateConfig.marks == true
		or StateConfig.precise_mark == true
		or StateConfig.precise_mark_stand == true
		or StateConfig.hide_marks == true
	pcall(MarksToggle, active)
	sync_overlap_task()
end

const function sync_interrupt_task()
	EnabledTasks.interrupt = if StateConfig.scorching == true or StateConfig.pop_star == true or StateConfig.gummy_star == true then true else nil
end

const function sync_passives_hooks()
	const active = StateConfig.xflame == true or StateConfig.scorching == true
	pcall(PassivesToggle, active)
	sync_interrupt_task()
end

const function sync_badges_task()
	const active = StateConfig.badges == true or StateConfig.badges_claim == true
	Manager.Cancel("badges", active, State.Task1, "Cancelled", true)
end

const function sync_puffs_task()
	const active = StateConfig.puffs_enabled == true or (StateConfig.quest_enabled == true and StateConfig.quest_puffs == true)
	Manager.Cancel("puffshrooms", active, State.Task1, "Cancelled", true)
end

const function sync_blooms_hooks()
	const active = StateConfig.blooms == true
		or StateConfig.quest_near_blooms == true
		or StateConfig.face_blooms == true
		or StateConfig.hide_blooms == true
	pcall(BloomsToggle, active)
	if StateConfig.blooms == true or StateConfig.quest_near_blooms == true then
		EnabledTasks.blooms = true
	else
		EnabledTasks.blooms = nil
	end
end

const function sync_petals_task()
	if not (StateConfig.petals or StateConfig.blooms or StateConfig.quest_petals) then
		EnabledTasks.petals = nil
	end
end

do -- Features
	OnChange("field", function(value: Types.ConfigValue?)
		const t1 = State.Task1

		if value and t1 and t1.Name == "setfield" then
			Context.Cancelled = true
		end
	end)

	OnChange("guiding", function(value: Types.ConfigValue?)
		if not value then
			EnabledTasks.guiding = nil
		else
			const ok_s, state_items = pcall(require, "@s/listeners/state")
			if ok_s and type(state_items) == "table" and type(state_items.Items) == "table" and type(state_items.Items.Guiding) == "table" and next(state_items.Items.Guiding) then
				EnabledTasks.guiding = true
			end
		end
	end)

	OnChange("follow", sync_follow_task)

	OnChange("badges", sync_badges_task)
	OnChange("badges_claim", sync_badges_task)
	OnChange("puffs_enabled", sync_puffs_task)
	OnChange("duped_tokens", sync_duped_hooks)
	OnChange("quest_duped_tokens", sync_duped_hooks)
	OnChange("marks", sync_marks_hooks)
	OnChange("balloons", sync_balloons_hooks)
	OnChange("precise_mark", sync_marks_hooks)
	OnChange("precise_mark_stand", sync_marks_hooks)
	OnChange("xflame", sync_passives_hooks)
	OnChange("scorching", sync_passives_hooks)
	OnChange("blooms", function()
		sync_blooms_hooks()
		sync_petals_task()
	end)
	OnChange("quest_near_blooms", sync_blooms_hooks)
	OnChange("petals", sync_petals_task)
	OnChange("quest_petals", sync_petals_task)

	do -- Face
		const balloons = function(value: Types.ConfigValue?)
			sync_balloons_hooks()
			FaceToggle(value)
		end

		for _, name in { "face_balloons", "face_gballoons" } do
			OnChange(name, balloons)
		end

		for _, name in { "face_bubbles", "face_gbubbles", "face_center", "face_fires" } do
			OnChange(name, FaceToggle)
		end

		OnChange("face_blooms", function(value: Types.ConfigValue?)
			sync_blooms_hooks()
			FaceToggle(value)
		end)
	end
end

do -- Tokens
	const simple_tasks = {
		"fuzzbombs",
		"combo",
		"coconuts",
		"showers",
	}

	for _, name in simple_tasks do
		OnChange(name, function(value: Types.ConfigValue?)
			if not value then
				EnabledTasks[name] = nil
			end
		end)
	end

	const bubbles = function(value: Types.ConfigValue?)
		if not StateConfig.bubbles and not StateConfig.pop_star then
			EnabledTasks.bubbles = nil
		end
		sync_interrupt_task()
	end

	OnChange("bubbles", bubbles)
	OnChange("pop_star", bubbles)
	OnChange("gummy_star", sync_interrupt_task)
end

return true
