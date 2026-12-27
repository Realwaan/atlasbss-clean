const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Player = require("@s/services").LocalPlayer

const StateHooks = require("@s/listeners/state")
const Hooks = StateHooks.List

const Marks = StateHooks.Items.Mark
const PreciseMarks = StateHooks.Items.PreciseMark

const PRECISE_MARK_TEXTURE = "http://www.roblox.com/asset/?id=8173559749"
const Events = require("@s/remotes").Events

const function first_conn_fn(signal: any): any
	if type(getconnections) ~= "function" or not signal then
		return nil
	end
	const ok, conns = pcall(getconnections, signal)
	return if ok and type(conns) == "table" and conns[1] then conns[1].Function else nil
end

local func: any = nil

const function ensure_func()
	if not func then
		func = first_conn_fn(if Events and Events.StationEvent then Events.StationEvent.OnClientEvent else nil)
	end
end
local original: (...unknown) -> ...unknown

const function on_event(t: unknown, name: string, ...: unknown): ...unknown
	if name == "Spawn" then
		if not StateConfig.hide_marks then
			original(t, name, ...)
		end

		const data = t :: Types.MarkSpawnData
		const model = data.Model
		const id = data.Id

		if data.Targets then
			local mine = false
			for _, target in data.Targets do
				if target == Player then
					mine = true
					break
				end
			end

			if not mine then
				return
			end
		end

		const base = model:WaitForChild("Base", 1)
		if not base or not base:IsA("Part") or not State.Active then
			return
		end

		Marks[id] = {
			Position = base.Position,
			Radius = data.Radius,
		}

		const sign = model:WaitForChild("Sign", 1)
		const decal = if sign then sign:WaitForChild("FrontDecal", 1) else nil

		if not decal or not decal:IsA("Decal") or not State.Active then
			return
		end

		if decal.Texture == PRECISE_MARK_TEXTURE then
			PreciseMarks[id] = true
		end
	else
		if name == "AnimDestroy" or name == "Destroy" then
			const data = t :: Types.MarkCollectData
			const id = data.Id

			Marks[id] = nil
			PreciseMarks[id] = nil
		end

		if name == "AnimDestroy" or name == "Destroy" or not StateConfig.hide_marks then
			return original(t, name, ...)
		end
	end
end

return function(enabled: boolean)
	if enabled then
		ensure_func()
	end
	if func then
		const hooked = isfunctionhooked(func)

		if not enabled then
			if hooked then
				restorefunction(func)
				Hooks[func] = nil
			end

			table.clear(Marks)
			table.clear(PreciseMarks)
		elseif not hooked then
			original = hookfunction(func, newcclosure(on_event))
			Hooks[func] = true
		end
	end
end
