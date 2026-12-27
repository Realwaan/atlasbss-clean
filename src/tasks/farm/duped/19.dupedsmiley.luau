const Manager = require("@s/core/manager")
const State = require("@s/state")

const Items = require("@s/listeners/state").Items
const Bucket = Items.DupedSmiley

const Config = require("@s/core/config")
const ConfigValues = Config.Values
const GlideTo = require("@s/movement/tween").GlideTo
const Smiley = require("@s/utils/constants/smiley")
const BearMorphIcons = require("@s/utils/constants/bear_morph")
const GetBuffInfo = require("@s/remotes").GetBuffInfo

const GetField = require("@s/tasks/farm/get_field")
const CheckRange = require("@s/tasks/farm/check_range")
const Hit = require("@s/utils/hit")

const Services = require("@s/services")
const RunService = Services.RunService
const PreRender = RunService.PreRender
const Heartbeat = RunService.Heartbeat

const DUPED_BUCKETS = { Items.DupedBear, Items.DupedSmiley, Items.DupedTokens }
const MARK_BUCKETS = { Items.Mark }

const MAP = {
	inspire = "Inspire",
	focus = "Focus",
	red = "Red Boost",
	blue = "Blue Boost",
}

Manager.Add("dupedsmiley", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.dupedsmiley = nil
		return true
	end

	-- stylua: ignore start
	const field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	local all_conditions_met = true
	if Config.State.smiley then
		for _, condition in Smiley do
			const value = condition.value
			if not Config.State[`smiley_{value}`] then
				continue
			end

			if value == "morph" then
				for morph in BearMorphIcons do
					if GetBuffInfo(morph) then
						all_conditions_met = false
						break
					end
				end

				if not all_conditions_met then
					break
				end
			elseif value == "love" and not GetBuffInfo("Baby Love") then
				all_conditions_met = false
				break
			elseif value == "scorching" then
				const min = Config.Values.smiley_scorching_min
				if type(min) ~= "number" then
					continue
				end

				local _, combo = GetBuffInfo("Scorching Star Aura")
				if not combo or combo < min then
					all_conditions_met = false
					break
				end
			elseif value == "inspire" or value == "focus" or value == "red" or value == "blue" then
				const min = Config.Values[`smiley_{value}_min`]
				if type(min) ~= "number" then
					continue
				end

				local _, combo = GetBuffInfo(MAP[value])
				if not combo or combo < min then
					all_conditions_met = false
					break
				end
			elseif value == "duped" then
				const min = Config.Values.smiley_duped_min
				if type(min) ~= "number" then
					continue
				end

				local count = 0
				for _, bucket in DUPED_BUCKETS do
					for _ in pairs(bucket) do
						count += 1
					end
				end

				if count < min then
					all_conditions_met = false
					break
				end
			elseif value == "marks" then
				const min = Config.Values.smiley_marks_min
				if type(min) ~= "number" then
					continue
				end

				local count = 0
				for _, bucket in MARK_BUCKETS do
					for _ in bucket do
						count += 1
					end
				end

				if count < min then
					all_conditions_met = false
					break
				end
			end
		end
	end

	const root, humanoid = State.Root, State.Humanoid
	const start_pos = root.Position
	const sx, sz = start_pos.X, start_pos.Z
	const scan_now = os.clock()

	local id
	local nearest, nearestd

	for i, data in Bucket do
		if not all_conditions_met and data.End - scan_now > 6 then
			continue
		end

		const pos = data.Position
		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		const dx = pos.X - sx
		const dz = pos.Z - sz
		const distance = dx * dx + dz * dz

		if
			nearestd and distance >= nearestd
			or context.XFlame and not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		id = i
		nearest = data
		nearestd = distance
	end

	if not nearest then
		return true
	end

	const mdx = nearest.Position.X - sx
	const mdz = nearest.Position.Z - sz
	const mdist_sq = mdx * mdx + mdz * mdz

	if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true then
		if mdist_sq >= 4 and not nearest.ChargeStart then
			const stand_y = if State.FieldPosition then State.FieldPosition.Y + 3.0 else start_pos.Y
			GlideTo(
				Vector3.new(nearest.Position.X, stand_y, nearest.Position.Z),
				ConfigValues["tween_speed"],
				function()
					return context.Cancelled == true
						or context.Cancelled2 == true
						or (id ~= nil and not Bucket[id])
						or nearest.ChargeStart ~= nil
				end,
				nil,
				true
			)
		end
	elseif mdist_sq >= 4 then
		const tx, tz = nearest.Position.X, nearest.Position.Z
		const start = os.clock()
		local last = root.Position
		local stuck = 0
		local arrived_at: number? = nil

		while true do
			if context.Cancelled or context.Cancelled2 then
				return false
			end
			if id and not Bucket[id] then
				return true
			end

			if nearest.ChargeStart then
				humanoid:Move(Vector3.zero, false)
				break
			end

			const cur = root.Position
			const cdx, cdz = tx - cur.X, tz - cur.Z
			const cd_sq = cdx * cdx + cdz * cdz
			if cd_sq <= 9.0 then
				humanoid:Move(Vector3.zero, false)
				const raw_ms = ConfigValues["token_hold_ms"]
				const hold_sec = if type(raw_ms) == "number" and raw_ms == raw_ms
					then math.clamp(raw_ms / 1000, 0.05, 2.0)
					else 0.50
				if not arrived_at then
					arrived_at = os.clock()
				elseif (os.clock() - arrived_at) >= hold_sec then
					break
				end
				PreRender:Wait()
				continue
			end

			arrived_at = nil
			const dist = math.sqrt(cd_sq)
			const ws = math.clamp(humanoid.WalkSpeed, 16, 200)
			local scale = 1.0
			if ws > 65 then
				const brake_d = math.clamp((ws - 55) * 0.1, 3.0, 6.0)
				if dist < brake_d then
					const min_scale = math.clamp(58 / ws, 0.35, 1.0)
					const t = math.clamp((dist - 2.0) / math.max(brake_d - 2.0, 1.0), 0, 1)
					scale = min_scale + (1.0 - min_scale) * t
				end
			end
			const inv = scale / dist
			humanoid:Move(Vector3.new(cdx * inv, 0, cdz * inv), false)
			const dt = PreRender:Wait()

			const cur_after = root.Position
			const ldx, ldy, ldz = cur_after.X - last.X, cur_after.Y - last.Y, cur_after.Z - last.Z
			if os.clock() - start > 0.2 and (ldx * ldx + ldy * ldy + ldz * ldz) < 0.01 then
				stuck += dt
				if stuck > 0.1 then
					return true
				end
			else
				last = cur_after
				stuck = 0
			end
		end
	end

	while
		not context.Cancelled
		and not context.Cancelled2
		and nearest.ChargeStart
		and os.clock() - nearest.ChargeStart < 1
	do
		Heartbeat:Wait()
	end

	return true
end, true, { "Loot" })
return nil
