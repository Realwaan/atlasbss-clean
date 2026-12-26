const Manager = require("@s/core/manager")
const State = require("@s/state")
const Config = require("@s/core/config")
const StateConfig = Config.State
const ConfigValues = Config.Values

const Items = require("@s/listeners/state").Items
const Bucket = Items.Field
const Movement = require("@s/movement")
const FarmParticle = Movement.FarmParticle
const Tween = require("@s/movement/tween")
const GlideTo = Tween.GlideTo
const HoldAt = Tween.HoldAt

const Services = require("@s/services")
const Heartbeat = Services.RunService.Heartbeat

const CheckRange = require("@s/tasks/farm/check_range")
const Hit = require("@s/utils/hit")

const CATCH_CUSHION = 1.0 -- seconds before landing to arrive and hold
const MIN_INTERCEPT_WINDOW = 1.45 -- begin moving once petal is within final 1.45s of fall
const POST_LAND_GRACE = 0.18 -- wait slightly past Duration for server PetalCollected replication
const CATCH_RADIUS = 2.25
const CATCH_RADIUS_SQ = CATCH_RADIUS * CATCH_RADIUS

Manager.Add("petals", function(context)
	if not (StateConfig.petals or StateConfig.blooms or StateConfig.quest_petals) then
		return true
	end

	const field_name = State.FieldName
	const field = if field_name then Bucket[field_name] else nil
	const bucket = if field then field.Petal else nil

	if not bucket or not next(bucket) then
		return true
	end

	const root = State.Root
	const humanoid = State.Humanoid
	if not root or not humanoid then
		return false
	end

	const start_pos = root.Position
	const sx, sz = start_pos.X, start_pos.Z
	const now = os.clock()
	const use_tween = ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true
	const speed = if use_tween
		then math.clamp(if type(ConfigValues["tween_speed"]) == "number" then ConfigValues["tween_speed"] else 65, 16, 200)
		else math.max(humanoid.WalkSpeed, 16)

	local best_key: any = nil
	local best_pos: Vector3? = nil
	local best_end = math.huge
	local best_dist = math.huge
	local best_id: number? = nil

	for key, entry in pairs(bucket) do
		local pos: Vector3
		local end_time: number
		local petal_id: number? = nil
		if type(entry) == "table" then
			const e: any = entry
			pos = e.Pos
			end_time = e.End
			petal_id = e.ID
		else
			pos = key :: any
			end_time = entry :: number
		end

		if not pos or not end_time or end_time + POST_LAND_GRACE <= now then
			bucket[key] = nil
			if petal_id ~= nil and Items.PetalsIdMap then
				Items.PetalsIdMap[petal_id] = nil
			end
			continue
		end

		if not CheckRange(pos, context.Origin, context.Range) or context.Avoid and Hit(context.Avoid, start_pos, pos) then
			continue
		end

		const dx = pos.X - sx
		const dz = pos.Z - sz
		const dist = math.sqrt(dx * dx + dz * dz)
		const eta = dist / speed
		const remaining = end_time - now

		-- Skip petals already mathematically unreachable before landing
		if eta > remaining + 0.1 then
			continue
		end

		-- Don't freeze under empty sky while petal is still launching 25 studs high; intercept in final descent window
		if remaining > math.max(eta + CATCH_CUSHION, MIN_INTERCEPT_WINDOW) then
			continue
		end

		-- Schedule by soonest landing time (tie-break within 0.2s by closest distance)
		if end_time < best_end - 0.2 or (math.abs(end_time - best_end) <= 0.2 and dist < best_dist) then
			best_key = key
			best_pos = pos
			best_end = end_time
			best_dist = dist
			best_id = petal_id
		end
	end

	if not best_pos or best_key == nil then
		return true
	end

	const stand_y = if State.FieldPosition then State.FieldPosition.Y + 3.0 else start_pos.Y
	const catch_pos = Vector3.new(best_pos.X, stand_y, best_pos.Z)
	const is_done = function(): boolean
		return context.Cancelled == true
			or context.Cancelled2 == true
			or bucket[best_key] == nil
			or (best_id ~= nil and Items.PetalsIdMap ~= nil and Items.PetalsIdMap[best_id] == nil)
	end

	-- 1. Glide flat to landing GoalPos WITHOUT deleting the petal prematurely
	if use_tween then
		if GlideTo then
			GlideTo(catch_pos, speed, is_done, nil, true)
		end
	else
		FarmParticle(best_pos, CATCH_RADIUS, bucket, best_key, false)
	end

	if is_done() then
		return false
	end

	-- 2. Stand & catch at GoalPos until BSS server fires PetalCollected or petal finishes falling
	const hold_time = math.max(0.05, (best_end + POST_LAND_GRACE) - os.clock())
	if use_tween and HoldAt then
		HoldAt(catch_pos, hold_time, is_done, true)
	else
		const deadline = os.clock() + hold_time
		const gx, gz = best_pos.X, best_pos.Z
		while os.clock() < deadline and not is_done() do
			const cur = root.Position
			const cdx, cdz = gx - cur.X, gz - cur.Z
			const cd_sq = cdx * cdx + cdz * cdz
			if cd_sq > CATCH_RADIUS_SQ then
				const inv = 1 / math.sqrt(cd_sq)
				humanoid:Move(Vector3.new(cdx * inv, 0, cdz * inv), false)
			else
				humanoid:Move(Vector3.zero, false)
			end
			Heartbeat:Wait()
		end
		pcall(function()
			humanoid:Move(Vector3.zero, false)
		end)
	end

	-- Clean up only after petal actually landed (or already cleared by PetalCollected)
	if bucket[best_key] ~= nil and os.clock() >= best_end + 0.1 then
		bucket[best_key] = nil
		if best_id ~= nil and Items.PetalsIdMap then
			Items.PetalsIdMap[best_id] = nil
		end
	end

	-- Return false so run_fallback() loops immediately to catch the next landing petal instead of detouring to 34.flower
	return false
end, true, { "Loot" })
return nil
