const Manager = require("@s/core/manager")
const State = require("@s/state")

const FarmParticle = require("@s/movement").FarmParticle
const Hit = require("@s/utils/hit")

const Items = require("@s/listeners/state").Items
const Bucket = Items.Field
const TokensIdMap = Items.TokensIdMap
const Telemetry = require("@s/utils/token_telemetry")
const GetBuffTile = require("@s/remotes").GetBuffTile

Manager.Add("prioritytoken", function(context, loot: boolean?)
	const field = State.FieldName
	const bucket = if field then Bucket[field] else nil

	if not bucket then
		return false
	end

	const root = State.Root
	const start_pos = root.Position
	const sx, sy, sz = start_pos.X, start_pos.Y, start_pos.Z
	const ignore_height = context.IgnoreHeight
	const xflame = context.XFlame
	const avoid = context.Avoid
	const origin = context.Origin
	const range = context.Range
	const has_range = origin ~= nil and range ~= nil
	const ox = if origin then origin.X else 0
	const oz = if origin then origin.Z else 0
	const range_sq = if range then range * range else 0

	local id_bucket
	local id, nearest, nearestd
	const now = os.clock()

	const bucket_loot = bucket.PriorityTokenLoot
	for i, pos in bucket_loot do
		const entry = TokensIdMap and TokensIdMap[i]
		if entry and entry.End and entry.End <= now then
			TokensIdMap[i] = nil
			bucket_loot[i] = nil
			if entry.Bucket1 then entry.Bucket1[i] = nil end
			if entry.Bucket2 then entry.Bucket2[i] = nil end
			Telemetry.RecordExpire(i)
			continue
		end
		if not Telemetry.CanTarget(i, now) then
			continue
		end
		if not ignore_height and math.abs(pos.Y - sy) > 6 then
			continue
		end

		const px, pz = pos.X, pos.Z
		const dx = px - sx
		const dz = pz - sz
		const raw_dist = dx * dx + dz * dz
		const rem = if entry and entry.End then (entry.End - now) else math.huge
		const distance = if rem <= 2.5 and raw_dist <= 2025 then raw_dist * 0.45 else raw_dist

		if nearestd and distance >= nearestd then
			continue
		end
		if xflame and has_range then
			const rx = px - ox
			const rz = pz - oz
			if rx * rx + rz * rz > range_sq then
				continue
			end
		end
		if avoid and Hit(avoid, start_pos, pos) then
			continue
		end

		id_bucket = bucket_loot
		id = i
		nearest = pos
		nearestd = distance
	end

	if not loot then
		const bucket_token = bucket.PriorityToken
		for i, pos in bucket_token do
			const entry = TokensIdMap and TokensIdMap[i]
			if entry and entry.End and entry.End <= now then
				TokensIdMap[i] = nil
				bucket_token[i] = nil
				if entry.Bucket1 then entry.Bucket1[i] = nil end
				if entry.Bucket2 then entry.Bucket2[i] = nil end
				Telemetry.RecordExpire(i)
				continue
			end
			if not ignore_height and math.abs(pos.Y - sy) > 6 then
				continue
			end

			const px, pz = pos.X, pos.Z
			const dx = px - sx
			const dz = pz - sz
			const distance = dx * dx + dz * dz

			if nearestd and distance >= nearestd then
				continue
			end
			if xflame and has_range then
				const rx = px - ox
				const rz = pz - oz
				if rx * rx + rz * rz > range_sq then
					continue
				end
			end
			if avoid and Hit(avoid, start_pos, pos) then
				continue
			end

			id_bucket = bucket_token
			id = i
			nearest = pos
			nearestd = distance
		end

		const bucket_buff = bucket.BuffToken
		if next(bucket_buff) ~= nil then
			const now_sec = os.time()
			local nearest_time

			for i, data in bucket_buff do
				const entry = TokensIdMap and TokensIdMap[i]
				if entry and entry.End and entry.End <= now then
					TokensIdMap[i] = nil
					bucket_buff[i] = nil
					Telemetry.RecordExpire(i)
					continue
				end
				if not Telemetry.CanTarget(i, now) then
					continue
				end
				const pos = data.Pos
				if not ignore_height and math.abs(pos.Y - sy) > 6 then
					continue
				end

				const px, pz = pos.X, pos.Z
				const dx = px - sx
				const dz = pz - sz
				const distance = dx * dx + dz * dz

				if nearestd and distance >= nearestd then
					continue
				end

				const tile = GetBuffTile(data.Name)
				local time_left = if tile then (tile.TimerDur - (now_sec - tile.TimerStart)) else 0
				local time_left_p = if tile then (time_left / tile.TimerDur) else 0

				if time_left > 4 or (nearest_time and time_left_p >= nearest_time) then
					continue
				end
				if has_range then
					const rx = px - ox
					const rz = pz - oz
					if rx * rx + rz * rz > range_sq then
						continue
					end
				end
				if avoid and Hit(avoid, start_pos, pos) then
					continue
				end

				nearest_time = time_left_p
				id_bucket = bucket_buff
				id = i
				nearest = pos
				nearestd = distance
			end
		end
	end

	return if nearest and id then FarmParticle(nearest, 4, id_bucket, id, true) else true
end, true, { "IgnorePrio" })

Manager.EnabledTasks.prioritytoken = true
return nil
