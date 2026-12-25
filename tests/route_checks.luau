-- Pure graph tests. No character, client, movement task or external service is used.
check("Graph search and nearest-point lookup on synthetic geometry", function()
	local search = load_mod("movement/pathfinding/search", "@s/movement/pathfinding/search")
	local nearest = load_mod("movement/pathfinding/nearest", "@s/movement/pathfinding/nearest")
	local function point(x, z)
		local v = Vector3.new(x, 0, z)
		getmetatable(v).__sub = function(a, b)
			local dx, dz = a.X - b.X, a.Z - b.Z
			return { X = dx, Y = 0, Z = dz, Magnitude = math.sqrt(dx*dx + dz*dz),
				Dot = function(_, other) return dx*other.X + dz*other.Z end }
		end
		return v
	end
	local points = { point(0,0), point(5,0), point(0,8), point(10,0), point(15,0) }
	local links = { { [2] = "direct", [3] = "detour" }, { [4] = "" }, { [4] = "" }, {}, {} }
	local function route(from, to, blocked)
		return search(points, links, from, to, points[from], points[to], nil, blocked)
	end
	local path = route(1, 4)
	assert(path and path[1].Position == points[2] and path[#path].Position == points[4])
	assert(route(1, 4, { Nodes = { [2] = true } })[1].Label == "detour")
	assert(route(1, 4, { Edges = { [1] = { [2] = true } } })[1].Label == "detour")
	assert(not route(1, 4, { Nodes = { [2] = true, [3] = true } }))
	assert(not route(1, 4, { Nodes = { [1] = true } }))
	assert(not route(1, 4, { Nodes = { [4] = true } }))
	assert(not route(4, 1) and not route(1, 5))
	assert(#route(2, 2) == 1)
	local lookup = nearest(points)
	assert(lookup(point(4, 0)) == 2)
	assert(lookup(point(4, 0), nil, nil, { [2] = true }) == 1)
	assert(not lookup(point(200, 0), 5))
	assert(not nearest({})(points[1]))
end)
