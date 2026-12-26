const Manager = require("@s/core/manager")
const State = require("@s/state")

const Bucket = require("@s/listeners/state").Items.DupedTokens
const Config = require("@s/core/config")
const StateConfig = Config.State
const ConfigValues = Config.Values
const TweenTo = require("@s/movement/tween").TweenTo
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
			Bucket[i] = nil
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
			const ny = math.max(nearest.Position.Y, stand_y - 0.5)
			TweenTo(
				Vector3.new(nearest.Position.X, math.min(ny, nearest.Position.Y + 2.5), nearest.Position.Z),
				ConfigValues["tween_speed"],
				false,
				true,
				function()
					return context.Cancelled == true
						or context.Cancelled2 == true
						or (id ~= nil and not Bucket[id])
						or nearest.ChargeStart ~= nil
				end
			)
		end
	elseif mdist_sq >= 16 then
		const inv = 1 / math.sqrt(mdist_sq)
		const move_dir = Vector3.new(mdx * inv, 0, mdz * inv)
		const start = os.clock()
		local last = start_pos
		local stuck = 0

		while true do
			if context.Cancelled or context.Cancelled2 or id and not Bucket[id] then
				return true
			end

			if nearest.ChargeStart then
				break
			end

			humanoid:Move(move_dir, false)
			const dt = PreRender:Wait()

			const cur = root.Position
			const ldx, ldy, ldz = cur.X - last.X, cur.Y - last.Y, cur.Z - last.Z
			if os.clock() - start > 0.2 and (ldx * ldx + ldy * ldy + ldz * ldz) < 0.01 then
				stuck += dt
				if stuck > 0.1 then
					return true
				end
			else
				last = cur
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
