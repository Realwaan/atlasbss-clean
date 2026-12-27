const Manager = require("@s/core/manager")
const State = require("@s/state")

const StateConfig = require("@s/core/config").State
const GetBuffInfo = require("@s/remotes").GetBuffInfo

const Items = require("@s/listeners/state").Items
const Collected = Items.PreciseCollected
const Group = Items.PreciseGroup
const Bucket = Items.Precise

const CheckRange = require("@s/tasks/farm/check_range")
const FindField = require("@s/movement/field").Find
const Hit = require("@s/utils/hit")

const Services = require("@s/services")
const CoreStats = Services.LocalPlayer.CoreStats
const Capacity = CoreStats.Capacity
const Pollen = CoreStats.Pollen

Manager.Add("preciseavoid", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.preciseavoid = nil
		Manager.EnabledTasks.precisemaintain = nil
		Manager.EnabledTasks.precise = nil
		return true
	end

	-- stylua: ignore start
	const field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	context.Precise = nil
	const convert = StateConfig.convert_precise_stand and Capacity.Value > 0
		and Pollen.Value / Capacity.Value * 100 >= StateConfig.convert_precise_stand_at

	if not StateConfig.precise and not convert then
		return true
	end

	const started, combo = GetBuffInfo("Precision")

	-- Collect all 3 targets during scorching
	local scorching_collect_all = if StateConfig.scorching then GetBuffInfo("Scorching Star Aura") else nil

	-- Collect mark if <3 during scorching
	if scorching_collect_all then
		local count = 0
		for mark_id in Items.PreciseMark do
			const mark = Items.Mark[mark_id]
			if mark and FindField(mark.Position) == field then count += 1 end
		end

		if count < 3 then
			scorching_collect_all = false
		end
	end

	const now_srv = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()
	-- Collect mark if not scorching and combo 10 and <30s since precision started
	const collectmark = started
		and not scorching_collect_all
		and StateConfig.precise_mark
		and combo == 10
		and now_srv - started < 30

	const speed = State.Humanoid.WalkSpeed
	const start_pos = State.Root.Position

	local id, nearest_action
	local nearest, nearestd

	-- Classify every group before evaluating paths. A later red disk can block an earlier purple target.
	const groups = {}
	const now = os.clock()
	if collectmark then
		for i, target in Bucket do
			const key = Group[i]
			if key == nil or target.Field ~= field or target.End <= now then continue end
			const group = groups[key] or { Count = 0, Touched = false }
			groups[key] = group
			group.Count += 1
			if not target.Mark and target.Touched then group.Touched = true end
		end
	end

	const candidates = {}
	for i, instance in Bucket do
		if instance.Touched or instance.Field ~= field or Collected[i] or instance.End <= now then continue end
		const group = groups[Group[i]]
		if not collectmark or (group and group.Touched) then
			candidates[i] = "Collect"
		elseif group and group.Count == 3 and instance.Mark then
			candidates[i] = "Purple"
		else
			const avoid = context.Avoid or {}
			context.Avoid = avoid
			avoid[instance.Position] = 8
		end
	end

	for i, action in candidates do
		const instance = Bucket[i]
		if instance then
			const pos = instance.Position
			const dx = pos.X - start_pos.X
			const dz = pos.Z - start_pos.Z
			const distance = dx * dx + dz * dz

			if speed <= 0 or instance.End - now - 0.5 < math.sqrt(distance) / speed then
				continue
			end

			if
				nearestd and distance >= nearestd
				or context.XFlame and not CheckRange(pos, context.Origin, context.Range)
				or context.Avoid and Hit(context.Avoid, start_pos, pos)
			then
				continue
			end

			id = i
			nearest = pos
			nearestd = distance
			nearest_action = action
		end
	end

	if id and nearest_action and nearest then
		context.Precise = {
			ID = id,
			Action = nearest_action,
			Pos = nearest,
		}
	end

	return true
end, true, { "Loot" })
return nil
