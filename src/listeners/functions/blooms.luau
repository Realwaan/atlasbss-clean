const Types = require("@s/types")
const Manager = require("@s/core/manager")
const StateConfig = require("@s/core/config").State

const StateHooks = require("@s/listeners/state")
const Hooks = StateHooks.List
const Blooms = StateHooks.Items.Bloom

const Events = require("@s/remotes").Events

const function first_conn_fn(ev: any): any
	if not ev or not ev.OnClientEvent or type(getconnections) ~= "function" then
		return nil
	end
	const ok, conns = pcall(getconnections, ev.OnClientEvent)
	if ok and type(conns) == "table" and conns[1] then
		return conns[1].Function
	end
	return nil
end

local func_spawn: any = nil
local func_update: any = nil
local func_remove: any = nil
local func_init: any = nil

const function ensure_funcs()
	if not func_spawn then
		func_spawn = first_conn_fn((Events :: any).PoppablePlant_Spawn)
	end
	if not func_update then
		func_update = first_conn_fn((Events :: any).PoppablePlant_Update)
	end
	if not func_remove then
		func_remove = first_conn_fn((Events :: any).PoppablePlant_Remove)
	end
	if not func_init then
		func_init = first_conn_fn((Events :: any).PoppablePlant_InitPlants)
	end
end

local orig_spawn: (...unknown) -> ...unknown
local orig_update: (...unknown) -> ...unknown
local orig_remove: (...unknown) -> ...unknown
local orig_init: (...unknown) -> ...unknown

const function register_bloom(data: Types.BloomSpawnData)
	if type(data) ~= "table" or data.ID == nil then
		return
	end
	-- Real BSS PoppablePlant_Spawn sends `Pos`; support `Position` fallback for mocks/legacy
	const pos = data.Pos or data.Position
	if not pos then
		return
	end

	const farm = StateConfig.blooms or StateConfig.quest_near_blooms
	if farm or StateConfig.face_blooms then
		Blooms[data.ID] = {
			Position = pos,
		}

		if farm then
			Manager.EnabledTasks.blooms = true
			Manager.CancelTask2("blooms")
		end
	end
end

const function get_model_pos(model: Instance): Vector3?
	if model:IsA("Model") then
		const primary = model.PrimaryPart or model:FindFirstChild("CorePart")
		if primary and primary:IsA("BasePart") then
			return primary.Position
		end
		const ok, cf = pcall(model.GetPivot, model)
		if ok and cf then
			return cf.Position
		end
	elseif model:IsA("BasePart") then
		return model.Position
	end
	return nil
end

const function seed_existing_blooms()
	const farm = StateConfig.blooms or StateConfig.quest_near_blooms
	if not farm and not StateConfig.face_blooms then
		return
	end
	const happenings = if workspace then workspace:FindFirstChild("Happenings") else nil
	const folder = if happenings then happenings:FindFirstChild("PoppablePlants") else nil
	if not folder then
		return
	end
	local seeded = false
	for _, child in folder:GetChildren() do
		const pos = get_model_pos(child)
		if pos then
			Blooms[child] = { Position = pos }
			seeded = true
		end
	end
	if seeded and farm then
		Manager.EnabledTasks.blooms = true
	end
end

const function on_spawn(data: Types.BloomSpawnData, ...: unknown): ...unknown
	register_bloom(data)

	if not StateConfig.hide_blooms and orig_spawn then
		return orig_spawn(data, ...)
	end
end

const function on_init(list: { Types.BloomSpawnData }?, ...: unknown): ...unknown
	if type(list) == "table" then
		for _, entry in pairs(list) do
			register_bloom(entry)
		end
	end

	if not StateConfig.hide_blooms and orig_init then
		return orig_init(list, ...)
	end
end

const function on_update(...: unknown): ...unknown
	if not StateConfig.hide_blooms and orig_update then
		return orig_update(...)
	end
end

const function on_remove(id: number, ...: unknown): ...unknown
	Blooms[id] = nil
	if orig_remove then
		return orig_remove(id, ...)
	end
end

const function is_blooms_needed(enabled: Types.ConfigValue?): boolean
	return enabled == true
		or StateConfig.blooms == true
		or StateConfig.quest_near_blooms == true
		or StateConfig.face_blooms == true
		or StateConfig.hide_blooms == true
end

return function(enabled: Types.ConfigValue?)
	const needed = is_blooms_needed(enabled)
	if needed then
		ensure_funcs()
	end

	if func_spawn and func_update and func_remove then
		const hooked = isfunctionhooked(func_spawn)

		if not needed then
			if hooked then
				for _, func in { func_spawn, func_update, func_remove, func_init } do
					if func and isfunctionhooked(func) then
						restorefunction(func)
						Hooks[func] = nil
					end
				end
			end

			table.clear(Blooms)
			Manager.EnabledTasks.blooms = nil
		elseif not hooked then
			orig_spawn = hookfunction(func_spawn, newcclosure(on_spawn))
			Hooks[func_spawn] = true

			orig_update = hookfunction(func_update, newcclosure(on_update))
			Hooks[func_update] = true

			orig_remove = hookfunction(func_remove, newcclosure(on_remove))
			Hooks[func_remove] = true

			if func_init then
				orig_init = hookfunction(func_init, newcclosure(on_init))
				Hooks[func_init] = true
			end
		end
	elseif not needed then
		table.clear(Blooms)
		Manager.EnabledTasks.blooms = nil
	end

	if needed then
		seed_existing_blooms()
	end
end
