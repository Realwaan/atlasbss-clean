const Types = require("@s/types")
const Kinematics = require("@s/movement/pathfinding/kinematics")

export type SearchOptions = {
	WalkSpeed: number?,
	JumpVelocity: number?,
	Gravity: number?,
	CannonCosts: { [string]: number }?,
	JumpLinks: Types.Connections?,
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
		}
		if _G.dev then
			point.Id = serial
		end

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
	}

	if _G.dev then
		point.Id = goal
	end

	path[count + 1] = point
	return path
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
	const jump_vel = if options then options.JumpVelocity else nil
	const gravity = if options then options.Gravity else nil
	const cannon_costs = if options then options.CannonCosts else nil
	const jump_links = if options then options.JumpLinks else nil

	const goal = waypoints[goal_serial]
	const has_cannons = cannon_links ~= nil and next(cannon_links) ~= nil
	const discounted_links = if not time_ws
			and has_cannons
			and (destination - start).Magnitude >= 300
		then cannon_links
		else nil
	const use_zero_heuristic = if time_ws then has_cannons else discounted_links ~= nil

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
		const shortcuts = if discounted_links then discounted_links[serial] else nil
		const time_cannons = if time_ws and has_cannons and cannon_links then cannon_links[serial] else nil
		const jump_shortcuts = if time_ws and jump_links then jump_links[serial] else nil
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

			if jump_shortcuts and jump_shortcuts[neighbor] == label then
				if not Kinematics.CanClearJumpLink(position, target, time_ws :: number, jump_vel, gravity) then
					continue
				end
			end

			local edge_cost: number
			if time_ws then
				const is_cannon = time_cannons ~= nil and time_cannons[neighbor] == label
				const c_time = if is_cannon
					then (if cannon_costs and cannon_costs[label] then cannon_costs[label] else 4.5)
					else nil
				edge_cost = Kinematics.EdgeTimeCost(position, target, label, time_ws, c_time)
			elseif shortcuts and shortcuts[neighbor] == label then
				edge_cost = cannon_cost or (start - position).Magnitude * 0.7
				cannon_cost = edge_cost
			else
				edge_cost = (target - position).Magnitude
			end

			const cost = current.Cost + edge_cost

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
				const heuristic = if use_zero_heuristic
					then 0
					elseif time_ws then (target - goal).Magnitude / time_ws
					else (target - goal).Magnitude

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
