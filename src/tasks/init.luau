const Types = require("@s/types")
const StateConfig = require("@s/core/config").State

const State = require("@s/state")
const Context = State.Context

const Manager = require("@s/core/manager")
const EnabledTasks = Manager.EnabledTasks
const Queue = Manager.Queue
const Fallback = Manager.Fallback

const IsPlayerFrozen = require("@s/remotes").IsPlayerFrozen
const Field = require("@s/movement/field")
const Tasks = require("@s/core/tasks")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const RunService = Services.RunService

const TASK_ERROR_INTERVAL = 1
const CIRCUIT_BREAKER_LIMIT = 3
const CIRCUIT_BREAKER_WINDOW = 30
const CORE_TASKS: { [string]: boolean? } = {
	movetofield = true,
	convert = true,
	setfield = true,
}
const EXCLUSIVE_FARM_TASKS: { [string]: boolean? } = {
	rbc = true,
	puffshrooms = true,
	guiding = true,
}
const last_task_error: { [string]: number? } = {}
const task_error_streak: { [string]: { Count: number, Last: number }? } = {}

const function should_skip(skip_conditions: { Types.TaskSkipCondition? }): boolean
	for _, v in skip_conditions do
		if Context[v] then
			return true
		end
	end

	return false
end

const function running(): boolean
	const humanoid = State.Humanoid
	return State.Active and StateConfig.autofarm == true and humanoid ~= nil and humanoid.Health > 0
end

const function run_task(data: Types.Task, fallback: boolean): (boolean | string)?
	Context.Cancelled = nil
	Context.Cancelled2 = nil

	if fallback then
		State.Task2 = data
		const prio = Manager.Priorities.movetofield

		if prio and data.Priority > prio then
			State.Status = "farm"
		end
	else
		State.Task1 = data
		State.Task2 = nil
	end

	const ok, result = pcall(data.FN, Context)
	State.Status = nil

	if fallback then
		State.Task2 = nil
		Context.Priority = nil
	end

	if ok then
		task_error_streak[data.Name] = nil
		return result
	end

	const now = os.clock()
	const prev = task_error_streak[data.Name]
	const count = if prev and (now - prev.Last) <= CIRCUIT_BREAKER_WINDOW then prev.Count + 1 else 1
	task_error_streak[data.Name] = { Count = count, Last = now }

	if count >= CIRCUIT_BREAKER_LIMIT then
		task_error_streak[data.Name] = nil
		if not CORE_TASKS[data.Name] then
			EnabledTasks[data.Name] = nil
			const msg = `Paused broken task '{data.Name}' after {CIRCUIT_BREAKER_LIMIT} consecutive errors: {tostring(result)}`
			if State.Console then
				State.Console.Error(msg)
			else
				warn(`[Atlas Clean] {msg}`)
			end
			if State.Notify then
				State.Notify(`Task Paused: {data.Name}`, "3 consecutive errors — check Console / Run BSS Self-Test", { Type = "error" })
			end
			return nil
		else
			task.wait(5)
		end
	end

	const last = last_task_error[data.Name]

	if not last or now - last >= TASK_ERROR_INTERVAL then
		last_task_error[data.Name] = now

		const notify = State.Notify
		if notify then
			notify(`Task Error: {data.Name}`, tostring(result), { Type = "error" })
		else
			warn(`Task Error ({data.Name}): {result}`)
		end
	end

	return nil
end

const function run_fallback(): boolean
	for _, data in Fallback do
		if not running() or Context.Cancelled then
			return false
		end

		if
			EnabledTasks[data.Name]
			and not (data.SkipConditions and should_skip(data.SkipConditions))
			and not run_task(data, true)
		then
			return false
		end
	end
	return true
end

const function Farm(task_context: Types.Context?): boolean
	table.clear(Context)

	if task_context then
		for k, v in task_context do
			Context[k] = v
		end
	end

	return run_fallback()
end

const function Start()
	Tasks.Add("farm", function()
		while State.Active and RunService.Heartbeat:Wait() do
			const humanoid = State.Humanoid
			if not humanoid or humanoid.Health <= 0 then
				while State.Active and (not State.Humanoid or State.Humanoid.Health <= 0) do
					task.wait(0.25)
				end
				if not State.Active then
					break
				end
				task.wait(1)
				continue
			end

			if running() then
				table.clear(Context)
				local farm_task: Types.Task? = nil
				local farm_field: string? = nil

				for _, data in Queue do
					if not running() then
						break
					end

					if
						EnabledTasks[data.Name]
						and (data.Name == "menus" or not IsPlayerFrozen())
						and not (data.SkipConditions and should_skip(data.SkipConditions))
					then
						-- stylua: ignore start
						const result = run_task(data, false)
						if result == "farm" then
							if EXCLUSIVE_FARM_TASKS[data.Name] then
								if not Context.Cancelled then
									run_fallback()
								end
								State.Task1 = nil
								break
							elseif not farm_task then
								farm_task = data
								farm_field = State.FieldName
								;(Context :: any).FarmClaimed = true
							end
						end
						State.Task1 = nil
						-- stylua: ignore end

						if not result or Context.Cancelled then
							break
						end
					end
				end

				if farm_task and running() and not Context.Cancelled then
					if farm_field and State.FieldName ~= farm_field then
						Field.Set(farm_field, true, true)
					end
					State.Task1 = farm_task
					run_fallback()
					State.Task1 = nil
				end
			else
				task.wait(0.05)
			end
		end
	end)
end

return {
	Farm = Farm,
	Start = Start,
}
