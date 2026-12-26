-- Pure graph & WalkSpeed-dependent kinematics / WalkTo tests.
local function make_vec3(x, y, z)
	local mag = math.sqrt(x * x + y * y + z * z)
	local unit = if mag > 0 then { X = x / mag, Y = y / mag, Z = z / mag } else { X = 0, Y = 0, Z = 0 }
	return setmetatable({ X = x, Y = y, Z = z, Magnitude = mag, Unit = unit }, {
		__add = function(a, b) return make_vec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
		__sub = function(a, b) return make_vec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
		__mul = function(a, b)
			if type(a) == "number" then return make_vec3(a * b.X, a * b.Y, a * b.Z) end
			return make_vec3(a.X * b, a.Y * b, a.Z * b)
		end,
		__index = {
			Dot = function(self, other)
				return self.X * other.X + self.Y * other.Y + self.Z * other.Z
			end,
		},
	})
end

local kinematics = load_mod("movement/pathfinding/kinematics", "@s/movement/pathfinding/kinematics")
local cannon_costs = load_mod("movement/pathfinding/paths/cannon_costs", "@s/movement/pathfinding/paths/cannon_costs")
local search = load_mod("movement/pathfinding/search", "@s/movement/pathfinding/search")
local nearest = load_mod("movement/pathfinding/nearest", "@s/movement/pathfinding/nearest")

check("Graph search and nearest-point lookup on synthetic geometry", function()
	local function point(x, z) return make_vec3(x, 0, z) end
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

check("WalkSpeed-dependent A* routes by minimum time (walk vs cannon) and prunes infeasible JumpLinks", function()
	-- 1 -> 2 (direct 250-stud walk) vs 1 -> 3 (20-stud walk to Red Cannon) -> 2 (5.5s cannon launch)
	local pts = {
		make_vec3(0, 0, 0),    -- 1: start
		make_vec3(250, 0, 0),  -- 2: goal
		make_vec3(0, 0, 20),   -- 3: cannon pad
	}
	local links = {
		[1] = { [2] = "", [3] = "" },
		[2] = {},
		[3] = { [2] = "Rose Field" },
	}
	local cannons = { [3] = { [2] = "Rose Field" } }
	local costs = { ["Rose Field"] = 4.75 }
	assert(cannon_costs.Costs["Rose Field"] > 4.0 and cannon_costs.Costs["Pine Tree Forest"] > 6.0)

	-- Slow WalkSpeed (24): direct walk = 10.4s vs cannon = 0.83s + 4.75s = 5.58s -> uses Red Cannon
	local slow_path = search(pts, links, 1, 2, pts[1], pts[2], cannons, nil, {
		WalkSpeed = 24,
		CannonCosts = costs,
	})
	assert(slow_path and #slow_path == 3 and slow_path[2].Label == "Rose Field", "Slow WalkSpeed should choose Red Cannon")

	-- Fast WalkSpeed (80): direct walk = 3.125s vs cannon = 0.25s + 4.75s = 5.0s -> walks direct!
	local fast_path = search(pts, links, 1, 2, pts[1], pts[2], cannons, nil, {
		WalkSpeed = 80,
		CannonCosts = costs,
	})
	assert(fast_path and #fast_path == 2 and fast_path[1].Label == "", "Fast WalkSpeed should walk direct instead of cannon")

	-- Ballistic JumpLink pruning: wide shortcut 1->3 (dh=32, dy=8) vs ground ramp detour 1->2->3 (~96 studs)
	local jpts = {
		make_vec3(0, 0, 0),
		make_vec3(16, 4, 45),
		make_vec3(32, 8, 0),
	}
	local jlinks = {
		[1] = { [3] = "Jump1", [2] = "" },
		[2] = { [3] = "" },
		[3] = {},
	}
	local opt_jumps = { [1] = { [3] = "Jump1" } }
	assert(not kinematics.CanClearJumpLink(jpts[1], jpts[3], 24, 55, 196.2), "Slow ws should not clear 32-stud uphill Jump1")
	assert(kinematics.CanClearJumpLink(jpts[1], jpts[3], 70, 70, 196.2), "Fast ws should clear 32-stud Jump1")

	local p_slow_j = search(jpts, jlinks, 1, 3, jpts[1], jpts[3], nil, nil, {
		WalkSpeed = 24, JumpVelocity = 55, Gravity = 196.2, JumpLinks = opt_jumps,
	})
	assert(p_slow_j and #p_slow_j == 3 and p_slow_j[1].Position == jpts[2], "Slow ws must prune infeasible JumpLink and detour")

	local p_fast_j = search(jpts, jlinks, 1, 3, jpts[1], jpts[3], nil, nil, {
		WalkSpeed = 70, JumpVelocity = 70, Gravity = 196.2, JumpLinks = opt_jumps,
	})
	assert(p_fast_j and #p_fast_j == 2 and p_fast_j[1].Label == "Jump1", "Fast ws should take feasible JumpLink")
end)

check("Kinematics arrival radius, overshoot plane, jump settle ramp, and collinear smoothing", function()
	-- ArrivalRadius: precision / sharp turn hold base; straight high-speed scales up
	assert(kinematics.ArrivalRadius(4, 80, 1.0, true) == 4, "Precision must keep base radius")
	assert(kinematics.ArrivalRadius(4, 80, 0.0, false) == 4, "90-deg corner must keep base radius")
	assert(kinematics.ArrivalRadius(4, 28, 1.0, false) == 4, "Base speed keeps base radius")
	assert(kinematics.ArrivalRadius(4, 80, 1.0, false) > 6.5, "Fast straight passthrough must expand radius")

	-- HasOvershot: past target plane within lateral bound triggers, off-axis does not
	local s, t = make_vec3(0, 0, 0), make_vec3(20, 0, 0)
	assert(not kinematics.HasOvershot(s, t, make_vec3(18, 0, 0), 6))
	assert(kinematics.HasOvershot(s, t, make_vec3(21, 0, 1.5), 6))
	assert(not kinematics.HasOvershot(s, t, make_vec3(21, 0, 10), 6))

	-- JumpSettleDelay smooth ramp
	assert(kinematics.JumpSettleDelay(40, 40, true) == 0)
	assert(kinematics.JumpSettleDelay(70, 70, false) == 0)
	local d60 = kinematics.JumpSettleDelay(60, 60, true)
	local d85 = kinematics.JumpSettleDelay(85, 85, true)
	assert(d60 > 0.03 and d85 > d60 and d85 <= 0.12)

	-- SmoothCollinear: collapses 5 straight nodes up to cap, preserves corner & labeled jump
	local corridor = {
		{ Position = make_vec3(0, 0, 0), Label = "" },
		{ Position = make_vec3(13, 0, 0), Label = "" },
		{ Position = make_vec3(26, 0, 0), Label = "" },
		{ Position = make_vec3(39, 0, 0), Label = "" },
		{ Position = make_vec3(52, 0, 0), Label = "" },
		{ Position = make_vec3(52, 0, 13), Label = "" },
		{ Position = make_vec3(65, 6, 13), Label = "Jump1" },
		{ Position = make_vec3(78, 6, 13), Label = "" },
	}
	local smoothed = kinematics.SmoothCollinear(corridor, 40)
	assert(#smoothed < #corridor, "Collinear straight nodes should collapse")
	local has_corner, has_jump = false, false
	for _, wp in ipairs(smoothed) do
		if wp.Position.X == 52 and wp.Position.Z == 0 then has_corner = true end
		if wp.Label == "Jump1" then has_jump = true end
	end
	assert(has_corner and has_jump, "Smoothing must preserve corner and labeled jump nodes")
	assert(smoothed[#smoothed].Position == corridor[#corridor].Position, "Smoothing must keep destination")

	-- Raycast obstacle callback prevents merging
	local blocked_smooth = kinematics.SmoothCollinear(corridor, 60, function() return false end)
	assert(#blocked_smooth == #corridor, "Blocked LOS callback must prevent merging")
end)

check("WalkTo scales timeout for low WalkSpeed, skips overshot passthroughs, and hops once on wall-slide", function()
	local saved_vec3 = Vector3
	local saved_svc = MODS["@s/services"]
	local saved_hum = MockState.Humanoid
	local saved_char = MockState.Character
	local saved_ctx = MockState.Context
	local saved_enum = Enum

	local saved_cancel = MockState.Context.Cancelled
	local saved_cancel2 = MockState.Context.Cancelled2
	MockState.Context.Cancelled = nil
	MockState.Context.Cancelled2 = nil

	Vector3 = { new = make_vec3 }
	Enum = { HumanoidStateType = { Freefall = 1, Landed = 2, Running = 3 } }

	local step_fn = nil
	MODS["@s/services"] = {
		UserInputService = { JumpRequest = {} },
		RunService = {
			Heartbeat = { Wait = function() return 0.05 end },
			PreRender = { Wait = function() if step_fn then step_fn(0.05) end return 0.05 end },
		},
	}
	local walk_mod = load_mod("movement/walk", "@s/movement/walk_real")

	-- Case 1: Low WalkSpeed (16) walking 128 studs (takes 8.0s > old 6s hardcoded timeout)
	local pos1 = make_vec3(0, 0, 0)
	local root1 = { Position = pos1 }
	local hum1 = {
		Health = 100, WalkSpeed = 16, Jump = false,
		GetState = function() return Enum.HumanoidStateType.Running end,
		Move = function(_, dir)
			pos1 = make_vec3(pos1.X + dir.X * 16 * 0.05, 0, pos1.Z + dir.Z * 16 * 0.05)
			root1.Position = pos1
		end,
	}
	MockState.Humanoid = hum1
	MockState.Character = { FindFirstChild = function() return nil end }
	step_fn = nil
	local ok1 = walk_mod.WalkTo(hum1, root1, make_vec3(128, 0, 0), 4)
	assert(ok1 == true, "Slow WalkSpeed 8s edge should succeed without hitting old 6s cutoff")

	-- Case 2: Wall-slide (moves laterally, zero progress toward target) -> hops once, then exits false cleanly
	local pos2 = make_vec3(0, 0, 0)
	local root2 = { Position = pos2 }
	local jump_count = 0
	local hum2 = {
		Health = 100, WalkSpeed = 50, Jump = false,
		GetState = function() return Enum.HumanoidStateType.Running end,
		Move = function()
			-- Simulate sliding laterally along Z wall without reducing X distance to (50,0,0)
			pos2 = make_vec3(0, 0, pos2.Z + 0.5)
			root2.Position = pos2
		end,
	}
	MockState.Humanoid = hum2
	step_fn = function()
		if hum2.Jump then
			jump_count += 1
			hum2.Jump = false
		end
	end
	local ok2 = walk_mod.WalkTo(hum2, root2, make_vec3(50, 0, 0), 4, false, nil, 0)
	assert(ok2 == false, "Wall-slide with zero forward progress must abort")
	assert(jump_count == 1, "Wall-slide should attempt exactly 1 unstuck hop, got " .. tostring(jump_count))

	-- Case 3: High WalkSpeed straight passthrough overshoots target plane -> completes immediately without U-turn
	local pos3 = make_vec3(0, 0, 0)
	local root3 = { Position = pos3 }
	local moves3 = 0
	local hum3 = {
		Health = 100, WalkSpeed = 90, Jump = false,
		GetState = function() return Enum.HumanoidStateType.Running end,
		Move = function()
			moves3 += 1
			pos3 = make_vec3(22, 0, 1) -- Jumps past (20, 0, 0) in one large frame step
			root3.Position = pos3
		end,
	}
	MockState.Humanoid = hum3
	step_fn = nil
	local ok3 = walk_mod.WalkTo(hum3, root3, make_vec3(20, 0, 0), 4, false, make_vec3(40, 0, 0), 0, false, false)
	assert(ok3 == true and moves3 == 1, "Overshot straight passthrough should advance immediately on next check")

	Vector3 = saved_vec3
	MODS["@s/services"] = saved_svc
	MockState.Humanoid = saved_hum
	MockState.Character = saved_char
	MockState.Context = saved_ctx
	MockState.Context.Cancelled = saved_cancel
	MockState.Context.Cancelled2 = saved_cancel2
	Enum = saved_enum
end)

check("v1.12.1: Multi-cannon admissible optimality, mandatory jump soft penalty, avoid-mesh hysteresis, Puffshroom cache", function()
	-- 1. Multi-cannon chain (1 -> 2 portal1 -> 3 -> 4 cannon2 -> 5 goal) beats direct 1000-stud walk
	local mpts = {
		make_vec3(0, 0, 0),      -- 1: start
		make_vec3(10, 0, 0),     -- 2: portal1 pad
		make_vec3(400, 0, 0),    -- 3: portal1 land
		make_vec3(410, 0, 0),    -- 4: cannon2 pad
		make_vec3(1000, 0, 0),   -- 5: goal
	}
	local mlinks = {
		[1] = { [2] = "", [5] = "" },
		[2] = { [3] = "BluePortal" },
		[3] = { [4] = "", [5] = "" },
		[4] = { [5] = "Pine Tree Forest" },
		[5] = {},
	}
	local mcannons = {
		[2] = { [3] = "BluePortal" },
		[4] = { [5] = "Pine Tree Forest" },
	}
	local mcosts = { BluePortal = 2.2, ["Pine Tree Forest"] = 5.0 }
	local mpath = search(mpts, mlinks, 1, 5, mpts[1], mpts[5], mcannons, nil, {
		WalkSpeed = 30, CannonCosts = mcosts,
	})
	assert(mpath and #mpath == 5 and mpath[2].Label == "BluePortal" and mpath[4].Label == "Pine Tree Forest",
		"Multi-cannon Bellman-Ford heuristic must preserve exact 2-cannon optimal route")

	-- 2. Mandatory jump soft penalty: low ws prefers slightly longer ground ramp, yet still uses bridge when sole route
	local bpts = {
		make_vec3(0, 0, 0),    -- 1
		make_vec3(35, 16, 0),  -- 2 (infeasible jump at ws=24, jp=60)
		make_vec3(20, 8, 25),  -- 3 (walkable ramp midpoint)
	}
	local blinks_both = { [1] = { [2] = "Jump1", [3] = "" }, [2] = {}, [3] = { [2] = "" } }
	local blinks_only = { [1] = { [2] = "Jump1" }, [2] = {} }
	local p_ramp = search(bpts, blinks_both, 1, 2, bpts[1], bpts[2], nil, nil, { WalkSpeed = 24, JumpVelocity = 60 })
	assert(p_ramp and #p_ramp == 3 and p_ramp[1].Position == bpts[3], "Low ws should prefer ramp over penalized mandatory jump")
	local p_bridge = search(bpts, blinks_only, 1, 2, bpts[1], bpts[2], nil, nil, { WalkSpeed = 24, JumpVelocity = 60 })
	assert(p_bridge and #p_bridge == 2 and p_bridge[1].Label == "Jump1", "Penalized mandatory jump must never disconnect graph")

	-- 3. Avoid-mesh hysteresis (mesh_cache.luau + mesh.luau)
	local saved_v3 = Vector3
	Vector3 = { new = make_vec3 }
	load_mod("movement/pathfinding/mesh", "@s/movement/pathfinding/mesh")
	local get_mesh = load_mod("movement/pathfinding/mesh_cache", "@s/movement/pathfinding/mesh_cache")
	local fpos, fsize = make_vec3(0, 4, 0), make_vec3(24, 4, 24)
	local mob = { Position = make_vec3(3, 4, 3) }
	local avoid = { [mob] = 6 }
	local m1 = get_mesh(fpos, fsize, avoid)
	mob.Position = make_vec3(3.8, 4, 3.4) -- 0.89 studs (< 1.5 hysteresis)
	local m2 = get_mesh(fpos, fsize, avoid)
	assert(m1 == m2, "Small mob drift (<1.5 studs) must reuse cached avoid mesh")
	mob.Position = make_vec3(6.5, 4, 3.4) -- > 1.5 studs
	local m3 = get_mesh(fpos, fsize, avoid)
	assert(m3 ~= m1, "Large mob movement (>1.5 studs) must invalidate and rebuild avoid mesh")
	Vector3 = saved_v3

	-- 4. Puffshroom single-pass model cache (reads live TextLabel.Text without rescanning GetDescendants)
	local puff_mod = MODS["@s/tasks/main/14.puffshrooms"] or load_mod("tasks/main/14.puffshrooms", "@s/tasks/main/14.puffshrooms")
	local desc_calls = 0
	local timer_lbl = { Text = "Lvl 7 02:30", IsA = function(_, c) return c == "TextLabel" end }
	local stem = { Position = make_vec3(0, 0, 0), IsA = function(_, c) return c == "BasePart" end }
	local fake_puff = {
		Name = "Epic Puffshroom",
		FindFirstChild = function(_, n) if n == "Puffball Stem" then return stem end return nil end,
		IsA = function(_, c) return c == "Model" end,
		GetDescendants = function() desc_calls += 1; return { stem, timer_lbl } end,
	}
	local pi1 = puff_mod.ParsePuffModel(fake_puff)
	assert(pi1 and pi1.Level == 7 and pi1.TimeLeft == 150 and desc_calls == 1, "First parse should scan descendants once")
	timer_lbl.Text = "Lvl 7 02:15"
	local pi2 = puff_mod.ParsePuffModel(fake_puff)
	assert(pi2 and pi2.TimeLeft == 135 and desc_calls == 1, "Second parse within TTL must read live label text with 0 extra GetDescendants")
end)

check("v1.13.0: SoA KD-tree nearest parity across duplicates, coplanar grid, blocked mask, limit=0, and raycast", function()
	-- 1. Single point & limit=0 edge cases
	local single = nearest({ [42] = make_vec3(3, 4, 5) })
	assert(single(make_vec3(3, 4, 5)) == 42, "Single-point KD-tree should return exact point")
	assert(single(make_vec3(3, 4, 5), 0) == nil, "limit=0 must return nil")
	assert(single(make_vec3(3, 4, 5), nil, nil, { [42] = true }) == nil, "Blocked single point must return nil")

	-- 2. All-duplicate coordinates (12 identical points, sx==sy==sz==0 leaf path)
	local dup_pts = {}
	for i = 1, 12 do
		dup_pts[100 + i] = make_vec3(7, 8, 9)
	end
	local dup_lookup = nearest(dup_pts)
	local dup_blocked = {}
	for i = 1, 11 do dup_blocked[100 + i] = true end
	assert(dup_lookup(make_vec3(7, 8, 9), nil, nil, dup_blocked) == 112, "Duplicate-point leaf must find last unblocked point")

	-- 3. Coplanar 2D grid (25 points, Y=10) parity vs brute force across queries, limits, and blocked nodes
	local grid = {}
	local gid = 0
	for gx = 0, 4 do
		for gz = 0, 4 do
			gid += 1
			grid[gid] = make_vec3(gx * 10, 10, gz * 10)
		end
	end
	local grid_lookup = nearest(grid)
	local blocked_set = { [13] = true, [7] = true, [19] = true }
	local probes = {
		make_vec3(20, 10, 20),
		make_vec3(14, 10, 26),
		make_vec3(-5, 10, 42),
		make_vec3(33, 15, 8),
		make_vec3(21, 10, 19),
	}
	for _, q in ipairs(probes) do
		local got = grid_lookup(q, 25, nil, blocked_set)
		local brute_id, brute_sq = nil, 25 * 25
		for id, p in pairs(grid) do
			if not blocked_set[id] then
				local dx, dy, dz = p.X - q.X, p.Y - q.Y, p.Z - q.Z
				local dsq = dx * dx + dy * dy + dz * dz
				if dsq < brute_sq then
					brute_sq = dsq
					brute_id = id
				end
			end
		end
		if brute_id == nil then
			assert(got == nil, "KD-tree returned point outside limit")
		else
			assert(got ~= nil, "KD-tree missed point within limit")
			local gp = grid[got]
			local gdx, gdy, gdz = gp.X - q.X, gp.Y - q.Y, gp.Z - q.Z
			local got_sq = gdx * gdx + gdy * gdy + gdz * gdz
			assert(math.abs(got_sq - brute_sq) < 1e-9, "KD-tree distance mismatch vs brute force")
		end
	end

	-- 4. Raycast params rejection triggers backtracking to next-closest visible point (and constructs lazy Vector3 delta)
	local saved_v3 = Vector3
	local saved_raycast = workspace.Raycast
	Vector3 = { new = make_vec3 }
	local ray_calls = 0
	workspace.Raycast = function(_, origin, delta, _params)
		ray_calls += 1
		-- Block rays toward point #13 (20, 10, 20) from origin (20, 10, 20.5)
		local tx, tz = origin.X + delta.X, origin.Z + delta.Z
		if math.abs(tx - 20) < 0.1 and math.abs(tz - 20) < 0.1 then
			return { Instance = true }
		end
		return nil
	end
	local vis_id = grid_lookup(make_vec3(20, 10, 20.5), 30, {})
	Vector3 = saved_v3
	workspace.Raycast = saved_raycast
	assert(vis_id == 14 and ray_calls >= 2, "Raycast-blocked closest node must backtrack to next visible neighbor (got " .. tostring(vis_id) .. ")")
end)
