const Types = require("@s/types")
const BuildNearestIndex = require("@s/movement/pathfinding/nearest")
const LosFilter = require("@s/movement/pathfinding/los_filter")

const Waypoints: Types.Waypoints = require("@s/movement/pathfinding/mesh_data/waypoints")
local nearest_index: typeof(BuildNearestIndex(Waypoints))?

const START_LIMIT = 100
const START_LIMIT_SQ = START_LIMIT * START_LIMIT

const function FindNodes(
	start: Vector3,
	destination: Vector3?,
	points: Types.Waypoints,
	blocked_nodes: Types.BlockedNodes?,
	relaxed_los: boolean?
): (number?, number?)
	const params = if relaxed_los then nil else LosFilter.GetParams()
	const query_start = if relaxed_los then start + Vector3.new(0, 4, 0) else start
	if points == Waypoints then
		const nearest = nearest_index or BuildNearestIndex(Waypoints)
		nearest_index = nearest

		const from = nearest(query_start, START_LIMIT, params, blocked_nodes)
		return from, if from and destination then nearest(destination, nil, nil, blocked_nodes) else nil
	end

	local start_serial: number?
	local start_best = START_LIMIT_SQ

	local goal_serial: number?
	local goal_best = math.huge

	const sx, sy, sz = start.X, start.Y, start.Z
	const has_dest = destination ~= nil
	const gx = if destination then destination.X else 0
	const gy = if destination then destination.Y else 0
	const gz = if destination then destination.Z else 0

	for serial, position in points do
		if blocked_nodes and blocked_nodes[serial] then
			continue
		end

		const px, py, pz = position.X, position.Y, position.Z
		const dx, dy, dz = px - sx, py - sy, pz - sz
		const start_dist = dx * dx + dy * dy + dz * dz

		if start_dist < start_best and not workspace:Raycast(start, Vector3.new(dx, dy, dz), params) then
			start_serial = serial
			start_best = start_dist
		end

		if has_dest then
			const gdx, gdy, gdz = gx - px, gy - py, gz - pz
			const goal_dist = gdx * gdx + gdy * gdy + gdz * gdz

			if goal_dist < goal_best then
				goal_serial = serial
				goal_best = goal_dist
			end
		end
	end

	return start_serial, goal_serial
end

return FindNodes
