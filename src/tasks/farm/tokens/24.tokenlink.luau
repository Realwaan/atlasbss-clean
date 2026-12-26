const Manager = require("@s/core/manager")
const State = require("@s/state")

const Items = require("@s/listeners/state").Items
const Bucket = Items.Field
const TokensIdMap = Items.TokensIdMap
const Telemetry = require("@s/utils/token_telemetry")
const TokenScorer = require("@s/utils/token_scorer")
const ConfigValues = require("@s/core/config").Values
const FarmParticle = require("@s/movement").FarmParticle

const CheckRange = require("@s/tasks/farm/check_range")
const Hit = require("@s/utils/hit")

Manager.Add("tokenlink", function(context)
	const field_name = State.FieldName
	const field = if field_name then Bucket[field_name] else nil
	const bucket = if field then field.TokenLink else nil

	if not bucket then
		return false
	end

	const root = State.Root
	const start_pos = root.Position
	const speed = if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true
		then (if type(ConfigValues["tween_speed"]) == "number" then ConfigValues["tween_speed"] else 65)
		else (if State.Humanoid then State.Humanoid.WalkSpeed else 28)
	const profile = ConfigValues["token_profile"]

	local id, nearest
	local best_score = -math.huge
	const now = os.clock()

	for i, pos in bucket do
		const entry = TokensIdMap and TokensIdMap[i]
		if entry and entry.End and entry.End <= now then
			TokensIdMap[i] = nil
			bucket[i] = nil
			if entry.Bucket2 then entry.Bucket2[i] = nil end
			Telemetry.RecordExpire(i)
			continue
		end
		if not Telemetry.CanTarget(i, now) then
			continue
		end
		if not context.IgnoreHeight and math.abs(pos.Y - start_pos.Y) > 6 then
			continue
		end

		const dx = pos.X - start_pos.X
		const dz = pos.Z - start_pos.Z
		const raw_dist = dx * dx + dz * dz
		const rem = if entry and entry.End then (entry.End - now) else math.huge
		if not TokenScorer.IsReachable(raw_dist, rem, speed) then
			continue
		end
		if
			context.XFlame and not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		const weight = TokenScorer.GetWeight(profile, "TokenLink", false)
		const cluster = TokenScorer.CountCluster(pos, bucket, i, 12)
		const score = TokenScorer.ScoreCandidate(raw_dist, rem, speed, weight, cluster)
		if score > best_score then
			id = i
			nearest = pos
			best_score = score
		end
	end

	return if nearest and id then FarmParticle(nearest, 4, bucket, id, true) else true
end, true, { "IgnorePrio" })

Manager.EnabledTasks.tokenlink = true
return nil
