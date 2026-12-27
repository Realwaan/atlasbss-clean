const Manager = require("@s/core/manager")
const State = require("@s/state")

const Bucket = require("@s/listeners/state").Items.Flame
const StateConfig = require("@s/core/config").State

const GetField = require("@s/tasks/farm/get_field")
const CheckRange = require("@s/tasks/farm/check_range")
const Hit = require("@s/utils/hit")

const Remotes = require("@s/remotes")
const GetBuffInfo = Remotes.GetBuffInfo
const GetBuffTile = Remotes.GetBuffTile
const FarmParticle = require("@s/movement").FarmParticle

const RANGE = 15
const RANGE_SQ = RANGE * RANGE

Manager.Add("flames", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.flames = nil
		return true
	end

	const field = State.FieldName
	const field_pos = State.FieldPosition
	const field_size = State.FieldSize

	if not field or not field_pos or not field_size then
		return false
	end

	const now_sec = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()
	const flame_tile = if StateConfig.flames then GetBuffTile("Flame Heat") else nil
	const flame_rem = if flame_tile and type(flame_tile.TimerStart) == "number" and type(flame_tile.TimerDur) == "number"
		then (flame_tile.TimerDur - (now_sec - flame_tile.TimerStart))
		else 0
	local _, scorching

	if StateConfig.scorching then
		_, scorching = GetBuffInfo("Scorching Star Aura")
	end

	-- Only skip when Flame Heat is comfortably topped up (or flames off) AND scorching isn't hungry
	const flame_full = not StateConfig.flames or (flame_tile ~= nil and flame_rem > 4)
	if flame_full and (not scorching or StateConfig.scorching_score ~= 0 and scorching >= StateConfig.scorching_score) then
		return true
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

			if count > 0 and (count > best_count or (count == best_count and dist < best_dist)) then
				if context.Avoid and Hit(context.Avoid, State.Root.Position, Vector3.new(x, field_pos.Y + 3, z)) then
					continue
				end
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
