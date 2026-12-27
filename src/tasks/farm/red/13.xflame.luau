const Manager = require("@s/core/manager")
const State = require("@s/state")

const Items = require("@s/listeners/state").Items
const Bucket = Items.Flame

const GetField = require("@s/tasks/farm/get_field")
const CheckRange = require("@s/tasks/farm/check_range")
const Hit = require("@s/utils/hit")

const StateConfig = require("@s/core/config").State
const GetBuffInfo = require("@s/remotes").GetBuffInfo
const FarmParticle = require("@s/movement").FarmParticle

const RANGE = 15
const RANGE_SQ = RANGE * RANGE

Manager.Add("xflame", function(context)
	const field = State.FieldName
	const field_pos = State.FieldPosition
	const field_size = State.FieldSize

	if not field or not field_pos or not field_size then
		return false
	end

	const _, scorching = GetBuffInfo("Scorching Star Aura")
	if not scorching or StateConfig.scorching_score ~= 0 and scorching > StateConfig.scorching_score then
		return true
	end

	-- Maintain precision if <20s left
	const started, combo = GetBuffInfo("Precision")
	const now_srv = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()
	const maintain = started and StateConfig.precise and combo == 10 and now_srv - started > 40

	if maintain then
		-- Farm Precise Targets
		if Manager.EnabledTasks.precise then
			const bucket = Items.Precise
			const collected = Items.PreciseCollected

			if not next(bucket) then
				Manager.EnabledTasks.preciseavoid = nil
				Manager.EnabledTasks.precisemaintain = nil
				Manager.EnabledTasks.precise = nil
			else
				const speed = State.Humanoid.WalkSpeed
				const speed_sq = speed * speed
				const now = os.clock()
				const start_pos = State.Root.Position
				const sx, sz = start_pos.X, start_pos.Z

				local id
				local nearest, nearestd

				for i, instance in bucket do
					if instance.Touched or instance.Field ~= field or collected[i] then
						continue
					end

					const pos = instance.Position
					const dx = pos.X - sx
					const dz = pos.Z - sz
					const distance = dx * dx + dz * dz

					if instance.End - now - 0.5 < distance / speed_sq then
						continue
					end

					if nearestd and distance >= nearestd or context.Avoid and Hit(context.Avoid, start_pos, pos) then
						continue
					end

					id = i
					nearest = pos
					nearestd = distance
				end

				if nearest then
					FarmParticle(nearest, 6, bucket, id, nil, true)
					return if context.Cancelled or context.Cancelled2 then false else true
				end
			end
		end

		-- Farm Target Practice Tokens
		const bucket = Items.Field[field]
		if not bucket then
			return false
		end

		const bucket_buff = bucket.BuffToken
		const start_pos = State.Root.Position

		local id
		local nearest, nearestd

		for i, data in bucket_buff do
			const pos = data.Pos
			if data.Name ~= "Precision" or not context.IgnoreHeight and math.abs(pos.Y - start_pos.Y) > 6 then
				continue
			end

			const dx = pos.X - start_pos.X
			const dz = pos.Z - start_pos.Z
			const distance = dx * dx + dz * dz

			if nearestd and distance >= nearestd or context.Avoid and Hit(context.Avoid, start_pos, pos) then
				continue
			end

			id = i
			nearest = pos
			nearestd = distance
		end

		if nearest and not FarmParticle(nearest, 4, bucket_buff, id, true) then
			return true
		end
	end

	const ax: { number } = {}
	const az: { number } = {}
	local allowed_count = 0
	local min_fx, max_fx = math.huge, -math.huge
	local min_fz, max_fz = math.huge, -math.huge

	for pos, data in Bucket do
		-- stylua: ignore
		if GetField(pos, data, Bucket, pos) ~= field
			or not CheckRange(pos, context.Origin, context.Range)
		then
			continue
		end

		const fx, fz = pos.X, pos.Z
		allowed_count += 1
		ax[allowed_count] = fx
		az[allowed_count] = fz
		if fx < min_fx then
			min_fx = fx
		end
		if fx > max_fx then
			max_fx = fx
		end
		if fz < min_fz then
			min_fz = fz
		end
		if fz > max_fz then
			max_fz = fz
		end
	end

	if allowed_count == 0 then
		return true
	end

	const start_pos = State.Root.Position
	const start_pos_y = start_pos.Y
	const avoid = context.Avoid

	const half_x = field_size.X * 0.5
	const half_z = field_size.Z * 0.5
	const base_x = field_pos.X - half_x
	const base_z = field_pos.Z - half_z
	const x_start = base_x + math.max(0, math.ceil((min_fx - RANGE - base_x) / 3)) * 3
	const x_end = math.min(field_pos.X + half_x, max_fx + RANGE)
	const z_start = base_z + math.max(0, math.ceil((min_fz - RANGE - base_z) / 3)) * 3
	const z_end = math.min(field_pos.Z + half_z, max_fz + RANGE)

	local best_count = 0
	local best_dist = math.huge
	local best_x: number? = nil
	local best_z = 0

	for x = x_start, x_end, 3 do
		for z = z_start, z_end, 3 do
			local count = 0
			local dist = 0

			for i = 1, allowed_count do
				const dx = ax[i] - x
				const dz = az[i] - z
				const distance = dx * dx + dz * dz

				if distance <= RANGE_SQ then
					count += 1
					dist += distance
				end
			end

			if
				count > 0
				and (count > best_count or (count == best_count and dist < best_dist))
				and not (avoid and Hit(avoid, start_pos, Vector3.new(x, start_pos_y, z)))
			then
				best_dist = dist
				best_count = count
				best_x = x
				best_z = z
			end
		end
	end

	return if best_x then FarmParticle(Vector3.new(best_x, 0, best_z), 5) else true
end, true, { "Loot" })
return nil
