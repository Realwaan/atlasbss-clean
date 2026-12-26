const Types = require("@s/types")
const Kinematics = require("@s/movement/pathfinding/kinematics")
const LabelOverhead = Kinematics.LabelOverhead

const MANDATORY_JUMP_PENALTY = 4.0

export type SearchOptions = {
	WalkSpeed: number?,
	JumpVelocity: number?,
	Gravity: number?,
	CannonCosts: { [string]: number }?,
	JumpLinks: Types.Connections?,
	EdgePenalties: { [number]: { [number]: number } }?,
}

type CannonPad = {
	serial: number,
	x: number,
	y: number,
	z: number,
	rem: number,
}

type SearchNode = {
	Serial: number,
	Cost: number,
	Heuristic: number,
	Priority: number,
	Index: number,
	Parent: number?,
	Label: string,
}

type SearchNodes = { [number]: SearchNode? }

const function comes_before(a: SearchNode, b: SearchNode): boolean
	return a.Priority < b.Priority or (a.Priority == b.Priority and a.Serial < b.Serial)
end

const function move_up(open_set: { SearchNode }, node: SearchNode)
	local index = node.Index

	while index > 1 do
		const parent_index = math.floor(index / 2)
		const parent = open_set[parent_index]

		if not comes_before(node, parent) then
			break
		end

		open_set[index] = parent
		parent.Index = index
		index = parent_index
	end

	open_set[index] = node
	node.Index = index
end

const function take_next(open_set: { SearchNode }): SearchNode
	const first = open_set[1]
	const last = table.remove(open_set)
	const size = #open_set

	if size > 0 and last then
		local index = 1

		while index * 2 <= size do
			local child = index * 2
			if child < size and comes_before(open_set[child + 1], open_set[child]) then
				child += 1
			end

			-- stylua: ignore start
			const node = open_set[child]
			if not comes_before(node, last) then break end
			-- stylua: ignore end

			open_set[index] = node
			node.Index = index
			index = child
		end

		open_set[index] = last
		last.Index = index
	end

	return first
end

const function build_path(
	nodes: SearchNodes,
	waypoints: Types.Waypoints,
	goal: number,
	destination: Vector3
): Types.Path
	const path: Types.Path = {}
	local serial = goal
	local node = nodes[serial]

	while node do
		-- stylua: ignore start
		const parent = node.Parent
		if not parent then break end
		-- stylua: ignore end

		const point = {
			Position = waypoints[serial],
			Label = node.Label,
			Id = serial,
		}

		serial = parent
		node = nodes[serial]
		path[#path + 1] = point
	end

	const count = #path
	for i = 1, math.floor(count / 2) do
		const j = count - i + 1
		path[i], path[j] = path[j], path[i]
	end

	const point = {
		Position = destination,
		Label = "",
		Id = goal,
	}

	path[count + 1] = point
	return path
end

const function build_cannon_pads(
	waypoints: Types.Waypoints,
	cannon_links: Types.Connections,
	cannon_costs: { [string]: number }?,
	blocked_edges: Types.BlockedEdges?,
	blocked_nodes: Types.BlockedNodes?,
	gx: number,
	gy: number,
	gz: number,
	inv_ws: number
): { CannonPad }?
	const pads: { CannonPad } = {}
	const pad_edges: { { { to_p: Vector3, cost: number } } } = {}

	for from, edges in cannon_links do
		if blocked_nodes and blocked_nodes[from] then
			continue
		end
		const sp = waypoints[from]
		if not sp then
			continue
		end
		const blocked_row = if blocked_edges then blocked_edges[from] else nil
		local best = math.huge
		const elist: { { to_p: Vector3, cost: number } } = {}

		for to, label in edges do
			if (blocked_nodes and blocked_nodes[to]) or (blocked_row and blocked_row[to]) then
				continue
			end
			const tp = waypoints[to]
			if not tp then
				continue
			end
			const c_time = if cannon_costs and cannon_costs[label] then cannon_costs[label] else 4.5
			const dx, dy, dz = tp.X - gx, tp.Y - gy, tp.Z - gz
			const rem = c_time + math.sqrt(dx * dx + dy * dy + dz * dz) * inv_ws
			if rem < best then
				best = rem
			end
			elist[#elist + 1] = { to_p = tp, cost = c_time }
		end

		if best < math.huge then
			const idx = #pads + 1
			pads[idx] = { serial = from, x = sp.X, y = sp.Y, z = sp.Z, rem = best }
			pad_edges[idx] = elist
		end
	end

	const pad_count = #pads
	if pad_count == 0 then
		return nil
	end

	-- Bellman-Ford relaxation over cannon/portal pads preserves admissibility for multi-cannon chains.
	for _ = 1, math.min(pad_count, 4) do
		local changed = false
		for i = 1, pad_count do
			const pad = pads[i]
			const elist = pad_edges[i]
			for e = 1, #elist do
				const edge = elist[e]
				const tp = edge.to_p
				const tpx, tpy, tpz = tp.X, tp.Y, tp.Z
				const c_time = edge.cost
				for j = 1, pad_count do
					const other = pads[j]
					if c_time + other.rem < pad.rem then
						const dx, dy, dz = tpx - other.x, tpy - other.y, tpz - other.z
						const cand = c_time + math.sqrt(dx * dx + dy * dy + dz * dz) * inv_ws + other.rem
						if cand < pad.rem - 1e-6 then
							pad.rem = cand
							changed = true
						end
					end
				end
			end
		end
		if not changed then
			break
		end
	end

	return pads
end

return function(
	waypoints: Types.Waypoints,
	connections: Types.Connections,
	start_serial: number,
	goal_serial: number,
	start: Vector3,
	destination: Vector3,
	cannon_links: Types.Connections?,
	blocked: Types.Blocked?,
	options: SearchOptions?
): Types.Path?
	const blocked_edges = if blocked then blocked.Edges else nil
	const blocked_nodes = if blocked then blocked.Nodes else nil

	if blocked_nodes and (blocked_nodes[start_serial] or blocked_nodes[goal_serial]) then
		return nil
	end

	const time_ws: number? = if options and type(options.WalkSpeed) == "number"
		then Kinematics.ClampSpeed(options.WalkSpeed)
		else nil
	const inv_ws = if time_ws then 1 / time_ws else 0
	const jump_vel = if options then options.JumpVelocity else nil
	const gravity = if options then options.Gravity else nil
	const cannon_costs = if options then options.CannonCosts else nil
	const jump_links = if options then options.JumpLinks else nil
	const edge_penalties = if options then options.EdgePenalties else nil

	const goal = waypoints[goal_serial]
	const gx, gy, gz = goal.X, goal.Y, goal.Z
	const has_cannons = cannon_links ~= nil and next(cannon_links) ~= nil
	const discounted_links = if not time_ws
			and has_cannons
			and (destination - start).Magnitude >= 300
		then cannon_links
		else nil
	const cannon_pads = if time_ws and has_cannons and cannon_links
		then build_cannon_pads(waypoints, cannon_links, cannon_costs, blocked_edges, blocked_nodes, gx, gy, gz, inv_ws)
		else nil
	const pad_count = if cannon_pads then #cannon_pads else 0

	const first: SearchNode = {
		Serial = start_serial,
		Cost = 0,
		Heuristic = 0,
		Priority = 0,
		Index = 1,
		Label = "",
	}

	const open_set = { first }
	const nodes: SearchNodes = { [start_serial] = first }

	while #open_set > 0 do
		const current = take_next(open_set)
		const serial = current.Serial

		if serial == goal_serial then
			return build_path(nodes, waypoints, serial, destination)
		end

		current.Index = 0
		const neighbors = connections[serial]
		const blocked_neighbors = if blocked_edges then blocked_edges[serial] else nil

		if not neighbors then
			continue
		end

		const position = waypoints[serial]
		const px, py, pz = position.X, position.Y, position.Z
		const shortcuts = if discounted_links then discounted_links[serial] else nil
		const time_cannons = if time_ws and has_cannons and cannon_links then cannon_links[serial] else nil
		const jump_shortcuts = if time_ws and jump_links then jump_links[serial] else nil
		const pen_row = if edge_penalties then edge_penalties[serial] else nil
		local cannon_cost: number?

		for neighbor, label in neighbors do
			if (blocked_neighbors and blocked_neighbors[neighbor]) or (blocked_nodes and blocked_nodes[neighbor]) then
				continue
			end

			const known = nodes[neighbor]
			const target = waypoints[neighbor]

			if (known and known.Index == 0) or not target then
				continue
			end

			const is_opt_jump = jump_shortcuts ~= nil and jump_shortcuts[neighbor] == label
			if is_opt_jump then
				if not Kinematics.CanClearJumpLink(position, target, time_ws :: number, jump_vel, gravity) then
					continue
				end
			end

			const tx, ty, tz = target.X, target.Y, target.Z
			local edge_cost: number
			if time_ws then
				const is_cannon = time_cannons ~= nil and time_cannons[neighbor] == label
				if is_cannon then
					edge_cost = if cannon_costs and cannon_costs[label] then cannon_costs[label] else 4.5
				else
					const dx, dy, dz = tx - px, ty - py, tz - pz
					edge_cost = math.sqrt(dx * dx + dy * dy + dz * dz) * inv_ws + (LabelOverhead[label] or 0)
					if
						not is_opt_jump
						and (label == "Jump" or label == "Jump1")
						and not Kinematics.CanClearJumpLink(position, target, time_ws, jump_vel, gravity)
					then
						edge_cost += MANDATORY_JUMP_PENALTY
					end
				end
			elseif shortcuts and shortcuts[neighbor] == label then
				edge_cost = cannon_cost or (start - position).Magnitude * 0.7
				cannon_cost = edge_cost
			else
				const dx, dy, dz = tx - px, ty - py, tz - pz
				edge_cost = math.sqrt(dx * dx + dy * dy + dz * dz)
			end

			const edge_pen = if pen_row then pen_row[neighbor] else nil
			const cost = current.Cost + edge_cost + (edge_pen or 0)

			if known then
				if cost >= known.Cost then
					continue
				end

				known.Cost = cost
				known.Priority = cost + known.Heuristic
				known.Parent = serial
				known.Label = label
				move_up(open_set, known)
			else
				local heuristic: number
				if time_ws then
					const hdx, hdy, hdz = tx - gx, ty - gy, tz - gz
					local best_h = math.sqrt(hdx * hdx + hdy * hdy + hdz * hdz) * inv_ws
					if cannon_pads then
						for p = 1, pad_count do
							const pad = cannon_pads[p]
							if pad.rem < best_h then
								const sdx, sdy, sdz = tx - pad.x, ty - pad.y, tz - pad.z
								const cand = math.sqrt(sdx * sdx + sdy * sdy + sdz * sdz) * inv_ws + pad.rem
								if cand < best_h then
									best_h = cand
								end
							end
						end
					end
					heuristic = best_h
				elseif discounted_links then
					heuristic = 0
				else
					const hdx, hdy, hdz = tx - gx, ty - gy, tz - gz
					heuristic = math.sqrt(hdx * hdx + hdy * hdy + hdz * hdz)
				end

				const node: SearchNode = {
					Serial = neighbor,
					Cost = cost,
					Heuristic = heuristic,
					Priority = cost + heuristic,
					Index = #open_set + 1,
					Parent = serial,
					Label = label,
				}

				nodes[neighbor] = node
				move_up(open_set, node)
			end
		end
	end

	return nil
end
