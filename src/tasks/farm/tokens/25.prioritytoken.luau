const Manager = require("@s/core/manager")
const State = require("@s/state")

const FarmParticle = require("@s/movement").FarmParticle
const Hit = require("@s/utils/hit")

const Items = require("@s/listeners/state").Items
const Bucket = Items.Field
const TokensIdMap = Items.TokensIdMap
const Telemetry = require("@s/utils/token_telemetry")
const TokenScorer = require("@s/utils/token_scorer")
const ConfigValues = require("@s/core/config").Values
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
	const speed = if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true
		then (if type(ConfigValues["tween_speed"]) == "number" then ConfigValues["tween_speed"] else 65)
		else (if State.Humanoid then State.Humanoid.WalkSpeed else 28)
	const profile = ConfigValues["token_profile"]

	local id_bucket
	local id, nearest
	local best_score = -math.huge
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
		if not TokenScorer.IsReachable(raw_dist, rem, speed) then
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

		const weight = TokenScorer.GetWeight(profile, nil, true)
		const cluster = TokenScorer.CountCluster(pos, bucket_loot, i, 12)
		const score = TokenScorer.ScoreCandidate(raw_dist, rem, speed, weight, cluster)
		if score > best_score then
			id_bucket = bucket_loot
			id = i
			nearest = pos
			best_score = score
		end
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

			const weight = TokenScorer.GetWeight(profile, nil, true)
			const cluster = TokenScorer.CountCluster(pos, bucket_token, i, 12)
			const score = TokenScorer.ScoreCandidate(raw_dist, rem, speed, weight, cluster)
			if score > best_score then
				id_bucket = bucket_token
				id = i
				nearest = pos
				best_score = score
			end
		end

		const bucket_buff = bucket.BuffToken
		if next(bucket_buff) ~= nil then
			const now_sec = if workspace and type(workspace.GetServerTimeNow) == "function"
			then workspace:GetServerTimeNow()
			else os.time()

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

				const tile = GetBuffTile(data.Name)
				const has_dur = tile ~= nil and type(tile.TimerDur) == "number" and type(tile.TimerStart) == "number"
				const time_left = if has_dur then (tile.TimerDur - (now_sec - tile.TimerStart)) else 0
				const time_left_p = if has_dur and tile.TimerDur > 0 then math.clamp(time_left / tile.TimerDur, 0, 1) else 0

				if time_left > 4 then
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

				-- Order-independent buff urgency boost (avoids arbitrary pairs() loop suppression)
				const weight = TokenScorer.GetWeight(profile, data.Name, false) * (1.0 + (1.0 - time_left_p) * 0.6)
				const score = TokenScorer.ScoreCandidate(raw_dist, rem, speed, weight, 0)
				if score > best_score then
					id_bucket = bucket_buff
					id = i
					nearest = pos
					best_score = score
				end
			end
		end
	end

	return if nearest and id then FarmParticle(nearest, 4, id_bucket, id, true) else true
end, true, { "IgnorePrio" })

Manager.EnabledTasks.prioritytoken = true
return nil
