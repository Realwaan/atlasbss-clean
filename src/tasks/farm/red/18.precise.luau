const Manager = require("@s/core/manager")
const State = require("@s/state")

const StateConfig = require("@s/core/config").State
const FarmParticle = require("@s/movement").FarmParticle
const FindField = require("@s/movement/field").Find
const Hit = require("@s/utils/hit")

const Items = require("@s/listeners/state").Items
const Bucket = Items.Precise
const Collected = Items.PreciseCollected
const Marks = Items.Mark
const PreciseMarks = Items.PreciseMark

const GetMesh = require("@s/movement/pathfinding/mesh_cache")
const GetPath = require("@s/movement/pathfinding").GetPath
const GetBuffInfo = require("@s/remotes").GetBuffInfo

const Services = require("@s/services")
const RunService = Services.RunService
const Heartbeat = RunService.Heartbeat
const WaitWhile = Services.WaitWhile

const CoreStats = Services.LocalPlayer.CoreStats
const Capacity = CoreStats.Capacity
const Pollen = CoreStats.Pollen

Manager.Add("precise", function(context)
	const data = context.Precise
	if not data then
		return true
	end

	local convert = StateConfig.convert_precise_stand and Capacity.Value > 0
		and Pollen.Value / Capacity.Value * 100 >= StateConfig.convert_precise_stand_at

	local id = data.ID
	local nearest = data.Pos

	if data.Action == "Purple" then
		const field_pos = State.FieldPosition
		const field_size = State.FieldSize

		if not field_pos or not field_size then
			return true
		end

		const mesh = GetMesh(field_pos, field_size, context.Avoid)
		const waypoints = GetPath(State.Root.Position, nearest, nil, mesh.Waypoints, mesh.Connections)

		if context.Cancelled or context.Cancelled2 then
			return false
		elseif not waypoints then
			const console = assert(State.Console)
			console.Warn("No path to precise found")

			Collected[id] = true
			return false
		else
			for _, point in ipairs(waypoints) do
				if not FarmParticle(point.Position, 4, Bucket, id) then
					return false
				end
			end

			convert = StateConfig.convert_precise_stand and Capacity.Value > 0
				and Pollen.Value / Capacity.Value * 100 >= StateConfig.convert_precise_stand_at

			Collected[id] = true

			if
				convert
				or (StateConfig.convert_precise_stand or StateConfig.precise_mark_stand)
					and not GetBuffInfo("Scorching Star Aura")
			then
				context.Priority = Manager.Priorities.preciseavoid
				const end_time = os.clock() + 4

				while not context.Cancelled and not context.Cancelled2 and Bucket[id] and os.clock() < end_time do
					Heartbeat:Wait()
				end
			end

			return true
		end
	elseif StateConfig.precise_mark_stand and not GetBuffInfo("Scorching Star Aura") and next(PreciseMarks) then
		const rpos = State.Root.Position
		const rx, ry, rz = rpos.X, rpos.Y, rpos.Z
		local nearest_mark_id: any = nil
		local nearest_mark_pos: Vector3? = nil
		local best_dist_sq = math.huge
		for mark_id in PreciseMarks do
			const mark = Marks[mark_id]
			if mark and mark.Position and State.FieldName and FindField(mark.Position) == State.FieldName then
				const mpos = mark.Position
				if context.Avoid and Hit(context.Avoid, rpos, mpos) then
					continue
				end
				const dx, dy, dz = mpos.X - rx, mpos.Y - ry, mpos.Z - rz
				const d_sq = dx * dx + dy * dy + dz * dz
				if d_sq < best_dist_sq then
					best_dist_sq = d_sq
					nearest_mark_id = mark_id
					nearest_mark_pos = mpos
				end
			end
		end
		if nearest_mark_pos and FarmParticle(nearest_mark_pos, 4, Marks, nearest_mark_id) then
			context.Priority = Manager.Priorities.preciseavoid
			WaitWhile(function()
				return not context.Cancelled
					and not context.Cancelled2
					and PreciseMarks[nearest_mark_id] ~= nil
					and not GetBuffInfo("Scorching Star Aura")
			end, 3)
			return true
		end
	end

	if convert then
		-- stylua: ignore start
		const field = State.FieldName
		if not field then return false end
		-- stylua: ignore end

		const root = State.Root
		const speed = State.Humanoid.WalkSpeed
		const group = Items.PreciseGroup[id]
		if speed <= 0 then return false end
		const end_time = os.clock() + 4

		while nearest and os.clock() < end_time and Heartbeat:Wait() do
			if not FarmParticle(nearest, 6, Bucket, id, nil, true) then
				return false
			end

			const rpos = root.Position
			const rx, rz = rpos.X, rpos.Z
			const now = os.clock()
			const avoid = context.Avoid
			local valid, amount = 0, 0
			local id2, nearest2, nearestd2

			for i, instance in Bucket do
				if instance.Field ~= field or instance.End <= now or Items.PreciseGroup[i] ~= group then continue end
				amount += 1

				if
					not instance.Touched
					and not Collected[i]
					and not (avoid and Hit(avoid, rpos, instance.Position))
				then
					const ipos = instance.Position
					const dx = ipos.X - rx
					const dz = ipos.Z - rz
					const distance = dx * dx + dz * dz

					if instance.End - now - 0.5 < math.sqrt(distance) / speed then
						continue
					end

					valid += 1
					if not nearestd2 or distance < nearestd2 then
						nearest2 = ipos
						nearestd2 = distance
						id2 = i
					end
				end
			end

			if group ~= nil and amount >= 3 and valid == 0 then
				context.Priority = Manager.Priorities.preciseavoid

				WaitWhile(function()
					return not context.Cancelled and not context.Cancelled2 and id ~= nil and Bucket[id] ~= nil
				end, 4)

				return if context.Cancelled or context.Cancelled2 then false else true
			else
				nearest = nearest2
				id = id2
			end
		end
	elseif not FarmParticle(nearest, 6, Bucket, id, nil, true) then
		return if context.Cancelled or context.Cancelled2 then false else true
	end

	return true
end, true, { "Loot" })
return nil
