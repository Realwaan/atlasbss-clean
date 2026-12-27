const Types = require("@s/types")
const GenerateMesh = require("@s/movement/pathfinding/mesh")

type CachedMesh = {
	FieldPosition: Vector3,
	FieldSize: Vector3,
	Avoid: Types.AvoidMap,
	Positions: { [BasePart]: Vector3? },
	AvoidCount: number,
	Waypoints: Types.Waypoints,
	Connections: Types.Connections,
	PointIds: { number },
}

local cached: CachedMesh?
-- Coarse 3.2-stud hysteresis cuts graph rebuilds ~4x for moving mobs (AvoidR already includes +5..8 margin)
const HYSTERESIS_SQ = 3.2 * 3.2

const function matches(mesh: CachedMesh, field_pos: Vector3, field_size: Vector3, avoid: Types.AvoidMap?): boolean
	if mesh.FieldPosition ~= field_pos or mesh.FieldSize ~= field_size then
		return false
	end

	local count = 0

	if avoid then
		for target, radius in avoid do
			count += 1

			if mesh.Avoid[target] ~= radius then
				return false
			end
			if typeof(target) ~= "Vector3" then
				const old_pos = mesh.Positions[target]
				if not old_pos then
					return false
				end
				const cur_pos = target.Position
				const dx, dy, dz = cur_pos.X - old_pos.X, cur_pos.Y - old_pos.Y, cur_pos.Z - old_pos.Z
				if dx * dx + dy * dy + dz * dz > HYSTERESIS_SQ then
					return false
				end
			end
		end
	end

	return count == mesh.AvoidCount
end

return function(field_pos: Vector3, field_size: Vector3, avoid: Types.AvoidMap?): CachedMesh
	const old = cached
	if old and matches(old, field_pos, field_size, avoid) then
		return old
	end

	const positions: { [BasePart]: Vector3? } = {}
	local count = 0

	if avoid then
		for target in avoid do
			count += 1
			if typeof(target) ~= "Vector3" then
				positions[target] = target.Position
			end
		end
	end

	const waypoints, connections = GenerateMesh(field_pos, field_size, avoid)
	const point_ids = {}

	for id in waypoints do
		table.insert(point_ids, id)
	end

	const mesh: CachedMesh = {
		FieldPosition = field_pos,
		FieldSize = field_size,
		Avoid = if avoid then table.clone(avoid) else {},
		Positions = positions,
		AvoidCount = count,
		Waypoints = waypoints,
		Connections = connections,
		PointIds = point_ids,
	}

	cached = mesh
	return mesh
end
