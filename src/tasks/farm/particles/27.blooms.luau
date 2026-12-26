const Manager = require("@s/core/manager")
const State = require("@s/state")

const Bucket = require("@s/listeners/state").Items.Bloom
const StateConfig = require("@s/core/config").State

const FarmParticle = require("@s/movement").FarmParticle
const GetBuffInfo = require("@s/remotes").GetBuffInfo
const GetField = require("@s/tasks/farm/get_field")
const Hit = require("@s/utils/hit")

const BLOOM_FARM_RANGE = 16
const BLOOM_FARM_RANGE_SQ = BLOOM_FARM_RANGE * BLOOM_FARM_RANGE

const function get_live_plant_pos(plant: Instance): Vector3?
	if plant:IsA("Model") then
		const primary = plant.PrimaryPart or plant:FindFirstChild("CorePart")
		if primary and primary:IsA("BasePart") then
			return primary.Position
		end
		const ok, cf = pcall(plant.GetPivot, plant)
		if ok and cf then
			return cf.Position
		end
	elseif plant:IsA("BasePart") then
		return plant.Position
	end
	return nil
end

const function sync_live_blooms()
	const happenings = if workspace then workspace:FindFirstChild("Happenings") else nil
	const folder = if happenings then happenings:FindFirstChild("PoppablePlants") else nil
	if not folder then
		return
	end
	for _, child in folder:GetChildren() do
		if not Bucket[child] then
			const pos = get_live_plant_pos(child)
			if pos then
				Bucket[child] = { Position = pos }
			end
		end
	end
end

Manager.Add("blooms", function(context)
	if not (StateConfig.blooms or StateConfig.quest_near_blooms) then
		return true
	end

	-- stylua: ignore start
	const field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	if
		StateConfig.scorching and GetBuffInfo("Scorching Star Aura")
		or StateConfig.pop_star and GetBuffInfo("Pop Star Aura")
		or StateConfig.gummy_star and GetBuffInfo("Gummy Star Aura")
	then
		return true
	end

	if not next(Bucket) then
		sync_live_blooms()
		if not next(Bucket) then
			return true
		end
	end

	const root = State.Root
	const start_pos = root.Position
	local nearest: Vector3? = nil
	local nearestd: number? = nil

	for i, data in pairs(Bucket) do
		if typeof(i) == "Instance" and (i :: Instance).Parent == nil then
			Bucket[i] = nil
			continue
		end

		const pos = if data then data.Position else nil
		if not pos then
			Bucket[i] = nil
			continue
		end

		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		const dx = pos.X - start_pos.X
		const dz = pos.Z - start_pos.Z
		const distance = dx * dx + dz * dz

		if nearestd and distance >= nearestd or context.Avoid and Hit(context.Avoid, start_pos, pos) then
			continue
		end

		nearest = pos
		nearestd = distance
	end

	if nearest then
		context.Origin = nearest
		context.Range = BLOOM_FARM_RANGE

		if nearestd and nearestd > BLOOM_FARM_RANGE_SQ then
			FarmParticle(nearest, 10)
		end
	end

	return true
end, true, { "Avoid", "Loot", "Range", "Origin" })
return nil
