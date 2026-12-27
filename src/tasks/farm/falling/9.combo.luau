const Manager = require("@s/core/manager")
const State = require("@s/state")

const StateConfig = require("@s/core/config").State
const Bucket = require("@s/listeners/state").Items.ComboCoconut

const GetField = require("@s/tasks/farm/get_field")
const CheckRange = require("@s/tasks/farm/check_range")
const Hit = require("@s/utils/hit")

const GetBuffInfo = require("@s/remotes").GetBuffInfo
const Farm = require("@s/tasks/farm/falling/farm")

Manager.Add("combo", function(context, background: boolean?)
	if not next(Bucket) then
		Manager.EnabledTasks.combo = nil
		return true
	end

	-- stylua: ignore start
	const field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	if StateConfig.combo_amount < 100 then
		const started, combo = GetBuffInfo("Coconut Combo")
		const now_srv = if workspace and type(workspace.GetServerTimeNow) == "function"
			then workspace:GetServerTimeNow()
			else os.time()

		if started and combo and now_srv - started < 10 and combo >= StateConfig.combo_amount then
			return true
		end
	end

	const speed = State.Humanoid.WalkSpeed
	const start_pos = State.Root.Position

	const now = os.clock()
	local nearest: Vector3? = nil
	local best_end = math.huge
	local alt: Vector3? = nil
	local alt_end = math.huge

	for pos, data in Bucket do
		const zone = GetField(pos, data, Bucket, pos)
		if zone ~= field then
			if StateConfig.combo_field and zone and not background and not context.Avoid and not context.IgnoreField
				and not context.Range and not (context :: any).FarmClaimed and speed > 0 and data.End < alt_end then
				const dx, dz = pos.X - start_pos.X, pos.Z - start_pos.Z
				const dist = math.sqrt(dx * dx + dz * dz)
				if dist <= 24 and math.abs(pos.Y - start_pos.Y) <= 5 and now + dist / speed + 0.1 < data.End then
					alt, alt_end = pos, data.End
				end
			end
			continue
		end

		if background then
			if _G.dev then
				print("background combo", pos, data.End - now)
			end
			const dx = pos.X - start_pos.X
			const dz = pos.Z - start_pos.Z
			const distance = dx * dx + dz * dz

			const travel = math.sqrt(distance) / speed
			const arrival = now + travel

			if data.End - arrival > 1 then
				continue
			end
		end

		if not CheckRange(pos, context.Origin, context.Range) or (context.Avoid and Hit(context.Avoid, start_pos, pos)) then
			continue
		end

		if data.End < best_end then
			best_end = data.End
			nearest = pos
		end
	end

	nearest = nearest or alt
	if not nearest then
		return true
	end

	return Farm(context, Bucket, nearest, 64, background)
end, true, { "Loot", "NoWait" })
return nil
