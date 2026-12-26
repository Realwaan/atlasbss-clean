const Types = require("@s/types")
const Manager = require("@s/core/manager")
const State = require("@s/state")

const Items = require("@s/listeners/state").Items
const Bucket = Items.Field
const TokensIdMap = Items.TokensIdMap
const Telemetry = require("@s/utils/token_telemetry")
const TokenScorer = require("@s/utils/token_scorer")
const StateConfig = require("@s/core/config").State
const ConfigValues = require("@s/core/config").Values

const CheckOverlap = require("@s/tasks/farm/avoid/31.overlap")

const FarmParticle = require("@s/movement").FarmParticle
const Hit = require("@s/utils/hit")

const function scan_prio_bucket(
	bucket: { [number]: Vector3? },
	start_pos: Vector3,
	sx: number,
	sy: number,
	sz: number,
	ignore_height: boolean?,
	has_range: boolean,
	ox: number,
	oz: number,
	range_sq: number,
	avoid: Types.AvoidMap?,
	id_bucket: Types.TokenBucket?,
	id: number?,
	nearest: Vector3?,
	best_score: number,
	now: number,
	speed: number,
	profile: string?
): (Types.TokenBucket?, number?, Vector3?, number)
	for i, pos in bucket do
		const entry = TokensIdMap and TokensIdMap[i]
		if entry and entry.End and entry.End <= now then
			TokensIdMap[i] = nil
			bucket[i] = nil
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
		if not TokenScorer.IsReachable(raw_dist, rem, speed) then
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

		const weight = TokenScorer.GetWeight(profile, nil, true)
		const cluster = TokenScorer.CountCluster(pos, bucket, i, 12)
		const score = TokenScorer.ScoreCandidate(raw_dist, rem, speed, weight, cluster)
		if score > best_score then
			id_bucket = bucket
			id = i
			nearest = pos
			best_score = score
		end
	end
	return id_bucket, id, nearest, best_score
end

const function get_token(
	context: Types.Context,
	field: Types.FieldBucket,
	best_score_in: number?,
	start_pos: Vector3
): (Types.TokenBucket?, number?, Vector3?, number)
	local id_bucket: Types.TokenBucket?
	local id, nearest
	local best_score = best_score_in or -math.huge

	const sx, sy, sz = start_pos.X, start_pos.Y, start_pos.Z
	const ignore_height = context.IgnoreHeight
	const origin = context.Origin
	const range = context.Range
	const has_range = origin ~= nil and range ~= nil
	const ox = if origin then origin.X else 0
	const oz = if origin then origin.Z else 0
	const range_sq = if range then range * range else 0
	const avoid = context.Avoid
	const skip_overlap = context.Loot or avoid ~= nil or (not StateConfig.balloons and not StateConfig.marks)
	const now = os.clock()
	const speed = if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true
		then (if type(ConfigValues["tween_speed"]) == "number" then ConfigValues["tween_speed"] else 65)
		else (if State.Humanoid then State.Humanoid.WalkSpeed else 28)
	const profile = ConfigValues["token_profile"]

	if context.Loot2 or not context.Loot and StateConfig.honey_tokens then
		const bucket = field.TreatToken
		for i, pos in bucket do
			const entry = TokensIdMap and TokensIdMap[i]
			if entry and entry.End and entry.End <= now then
				TokensIdMap[i] = nil
				bucket[i] = nil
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
			if not TokenScorer.IsReachable(raw_dist, rem, speed) then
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

			if skip_overlap or CheckOverlap(pos) then
				const cluster = TokenScorer.CountCluster(pos, bucket, i, 12)
				const score = TokenScorer.ScoreCandidate(raw_dist, rem, speed, 0.95, cluster)
				if score > best_score then
					id_bucket = bucket
					id = i
					nearest = pos
					best_score = score
				end
			end
		end
	end

	const bucket_buff = field.BuffToken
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
		const raw_dist = dx * dx + dz * dz
		const rem = if entry and entry.End then (entry.End - now) else math.huge
		if not TokenScorer.IsReachable(raw_dist, rem, speed) then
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

		if skip_overlap or CheckOverlap(pos) then
			const weight = TokenScorer.GetWeight(profile, data.Name, false)
			const cluster = TokenScorer.CountCluster(pos, bucket_buff, i, 12) + TokenScorer.CountCluster(pos, field.Token, i, 8)
			const score = TokenScorer.ScoreCandidate(raw_dist, rem, speed, weight, cluster)
			if score > best_score then
				id_bucket = bucket_buff
				id = i
				nearest = pos
				best_score = score
			end
		end
	end

	const bucket_token = field.Token
	for i, pos in bucket_token do
		const entry = TokensIdMap and TokensIdMap[i]
		if entry and entry.End and entry.End <= now then
			TokensIdMap[i] = nil
			bucket_token[i] = nil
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
		if not TokenScorer.IsReachable(raw_dist, rem, speed) then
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

		if skip_overlap or CheckOverlap(pos) then
			const cluster = TokenScorer.CountCluster(pos, bucket_token, i, 12)
			const score = TokenScorer.ScoreCandidate(raw_dist, rem, speed, 1.0, cluster)
			if score > best_score then
				id_bucket = bucket_token
				id = i
				nearest = pos
				best_score = score
			end
		end
	end

	if context.IgnorePrio then
		id_bucket, id, nearest, best_score = scan_prio_bucket(
			field.PriorityToken, start_pos, sx, sy, sz, ignore_height, has_range, ox, oz, range_sq, avoid, id_bucket, id, nearest, best_score, now, speed, profile
		)
		id_bucket, id, nearest, best_score = scan_prio_bucket(
			field.PriorityTokenLoot, start_pos, sx, sy, sz, ignore_height, has_range, ox, oz, range_sq, avoid, id_bucket, id, nearest, best_score, now, speed, profile
		)
		id_bucket, id, nearest, best_score = scan_prio_bucket(
			field.TokenLink, start_pos, sx, sy, sz, ignore_height, has_range, ox, oz, range_sq, avoid, id_bucket, id, nearest, best_score, now, speed, profile
		)
	end

	return id_bucket, id, nearest, best_score
end

Manager.Add("token", function(context)
	const root = State.Root
	const start_pos = root.Position

	local id_bucket
	local id, nearest, nearestd

	if context.IgnoreField then
		for _, field in Bucket do
			const id_bucket2, id2, nearest2, nearestd2 = get_token(context, field, nearestd, start_pos)

			if nearest2 then
				id_bucket, id, nearest, nearestd = id_bucket2, id2, nearest2, nearestd2
			end
		end
	else
		const field_name = State.FieldName
		const field = if field_name then Bucket[field_name] else nil

		if not field then
			return false
		end

		id_bucket, id, nearest, nearestd = get_token(context, field, nearestd, start_pos)
	end

	return if nearest and id then FarmParticle(nearest, 4, id_bucket, id, true) else true
end, true)

Manager.EnabledTasks.token = true
return nil
