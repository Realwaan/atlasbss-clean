const Manager = require("@s/core/manager")
const State = require("@s/state")

const Bucket = require("@s/listeners/state").Items.DupedTokens
const Config = require("@s/core/config")
const StateConfig = Config.State
const ConfigValues = Config.Values
const GlideTo = require("@s/movement/tween").GlideTo
const DupedCatalog = require("@s/utils/constants/duped_tokens")

const ICON_TO_NAME: { [string]: string } = {}
for _, entry in DupedCatalog do
	ICON_TO_NAME[entry.Icon] = entry.Name
end

const function is_duped_allowed(icon_id: string?): boolean
	const wl = StateConfig.duped_tokens_wl
	if not icon_id or type(wl) ~= "table" then
		return false
	end
	if wl[icon_id] == true then
		return true
	end
	const name = ICON_TO_NAME[icon_id]
	return name ~= nil and wl[name] == true
end

const GetField = require("@s/tasks/farm/get_field")
const CheckRange = require("@s/tasks/farm/check_range")
const Hit = require("@s/utils/hit")

const Services = require("@s/services")
const RunService = Services.RunService
const PreRender = RunService.PreRender
const Heartbeat = RunService.Heartbeat

Manager.Add("dupedtokens", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.dupedtokens = nil
		return true
	end

	-- stylua: ignore start
	const field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	const root, humanoid = State.Root, State.Humanoid
	const start_pos = root.Position
	const sx, sz = start_pos.X, start_pos.Z

	local id
	local nearest, nearestd

	for i, data in Bucket do
		if not is_duped_allowed(data.IconId) then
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
		local last = start_pos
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
