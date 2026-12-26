const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State

const Search = require("@s/movement/pathfinding/search")
const Kinematics = require("@s/movement/pathfinding/kinematics")
const CannonCosts = require("@s/movement/pathfinding/paths/cannon_costs")
const LosFilter = require("@s/movement/pathfinding/los_filter")
const Blocked = require("@s/movement/pathfinding/route_rules")
const FindNodes = require("@s/movement/pathfinding/find_nodes")
const RunCustomPath = require("@s/movement/pathfinding/paths")

const ConfigValues = require("@s/core/config").Values
const TweenTo = require("@s/movement/tween").TweenTo

const Walk = require("@s/movement/walk")
const DistanceSq = Walk.HorizontalDistanceSquared
const Stopped = Walk.Stopped
const InAir = Walk.InAir
const Jump = Walk.Jump
const WalkTo = Walk.WalkTo

const Services = require("@s/services")
const WaitWhile = Services.WaitWhile
const Player = Services.LocalPlayer

export type Waypoint = {
	read Position: Vector3,
	read Label: string,
	read Id: number?,
}

export type Path = { Waypoint }
export type Connections = { [number]: { [number]: string? } }
export type Waypoints = { Vector3 }

const Waypoints: Waypoints = require("@s/movement/pathfinding/mesh_data/waypoints")
const Connections = require("@s/movement/pathfinding/mesh_data/connections") :: Connections
const EdgeRules = require("@s/movement/pathfinding/mesh_data/edge_rules") :: Types.EdgeRules
const NodeRules = require("@s/movement/pathfinding/mesh_data/node_rules") :: Types.NodeRules
const CannonLinks = require("@s/movement/pathfinding/mesh_data/cannonlinks") :: Connections
const JumpLinks = require("@s/movement/pathfinding/mesh_data/jumplinks") :: Connections

local cannon_enabled = false
local jumps_enabled = false

const MAX_REPATHS = 2
const LOS_OFFSET = Vector3.new(0, 2.5, 0)

const function can_merge_los(a: Vector3, b: Vector3): boolean
	if not workspace or type(workspace.Raycast) ~= "function" then
		return true
	end
	const p = LosFilter.GetParams()
	if not p then
		return true
	end
	const ok, hit = pcall(workspace.Raycast, workspace, a + LOS_OFFSET, b - a, p)
	return not ok or hit == nil
end

const function apply_links(links: Connections, enabled: boolean)
	for from, edges in links do
		const neighbors = Connections[from]
		if not neighbors then
			continue
		end

		for to, label in edges do
			neighbors[to] = if enabled then label else nil
		end
	end
end

const function GetPath(
	start: Vector3,
	destination: Vector3,
	cannon: boolean?,
	custom_waypoints: Waypoints?,
	custom_connections: Connections?,
	relaxed_los: boolean?
): Path?
	if not custom_connections then
		const use_cannon = cannon == true
		if cannon_enabled ~= use_cannon then
			cannon_enabled = use_cannon
			apply_links(CannonLinks, use_cannon)
		end

		const use_jumps = StateConfig.jump_shortcuts == true
		if jumps_enabled ~= use_jumps then
			jumps_enabled = use_jumps
			apply_links(JumpLinks, use_jumps)
		end
	end

	const waypoints = custom_waypoints or Waypoints
	const connections = custom_connections or Connections
	const blocked = if not custom_connections then Blocked(EdgeRules, NodeRules) else nil

	-- stylua: ignore start
	const from, to = FindNodes(start, destination, waypoints, blocked and blocked.Nodes, relaxed_los)
	if not from or not to then return nil end
	-- stylua: ignore end

	const cannon_links = if cannon and not custom_connections then CannonLinks else nil
	if not custom_connections then
		const ok_g, raw_g = pcall(function()
			return if workspace then (workspace :: any).Gravity else nil
		end)
		const ws, jump_vel, gravity = Kinematics.ReadHumanoidKinematics(
			State.Humanoid,
			if ok_g then raw_g else nil
		)
		const penalties = if type(Blocked) == "table" and type((Blocked :: any).GetEdgePenalties) == "function"
			then (Blocked :: any).GetEdgePenalties()
			else nil
		const search_opts: Search.SearchOptions = {
			WalkSpeed = ws,
			JumpVelocity = jump_vel,
			Gravity = gravity,
			CannonCosts = if cannon then CannonCosts.Costs else nil,
			JumpLinks = if jumps_enabled then JumpLinks else nil,
			EdgePenalties = penalties,
		}
		return Search(waypoints, connections, from, to, start, destination, cannon_links, blocked, search_opts)
	end
	return Search(waypoints, connections, from, to, start, destination, cannon_links, blocked)
end

const function Pathfind(waypoint: Vector3, name: string?, waypoints: Path?): boolean
	if ConfigValues["tween_enabled"] == true then
		return TweenTo(waypoint, ConfigValues["tween_speed"])
	end

	const character = State.Character
	const humanoid = State.Humanoid
	const root = State.Root

	const draw_route = if _G.dev and StateConfig.dev_draw_paths
		then require("@s/movement/pathfinding/draw_route")
		else nil

	const max_attempts = if waypoints == nil then MAX_REPATHS else 0
	local last_fail_pos: Vector3? = nil
	local last_fail_dir: Vector3? = nil

	for attempt = 0, max_attempts do
		-- stylua: ignore start
		Walk.WaitUntilLanded(character, humanoid)
		if Stopped(humanoid) then return false end
		-- stylua: ignore end

		if attempt > 0 and DistanceSq(root.Position, waypoint) <= 25 then
			return true
		end

		-- Escalating un-wedge escape (7-stud sidestep -> opposite sidestep + back-out + jump)
		if attempt > 0 and last_fail_pos and DistanceSq(root.Position, last_fail_pos) <= 64 then
			const fdir = last_fail_dir
			local sx = if fdir then -fdir.Z else 1
			local sz = if fdir then fdir.X else 0
			local slen = math.sqrt(sx * sx + sz * sz)
			if slen <= 1e-3 then
				sx, sz, slen = 1, 0, 1
			end
			const side = if attempt % 2 == 1 then 1 else -1
			const nudge_len = if attempt == 1 then 7 else 10
			if attempt >= 2 then
				Jump()
			end
			const bx = if fdir and attempt >= 2 then -(fdir.X / math.max(slen, 1)) * 4 else 0
			const bz = if fdir and attempt >= 2 then -(fdir.Z / math.max(slen, 1)) * 4 else 0
			const nudge = root.Position + Vector3.new((sx / slen) * side * nudge_len + bx, 0, (sz / slen) * side * nudge_len + bz)
			Walk.MoveTowardFor(humanoid, root, nudge, 0.35, 1.5)
			if Stopped(humanoid) then
				return false
			end
		end

		local raw_path = if attempt == 0 and waypoints
			then waypoints
			else GetPath(root.Position, waypoint, StateConfig.cannon)

		-- No-reset recovery: before resetting character on a nil path, retry once with relaxed +4Y LOS
		if not raw_path and attempt == 0 and not waypoints then
			Jump()
			raw_path = GetPath(root.Position, waypoint, StateConfig.cannon, nil, nil, true)
		end

		if not raw_path then
			if attempt == 0 then
				const notify = State.Notify
				if notify then
					notify("No path found", name or "<no name>", { Type = "error" })
				else
					warn("No path found:", name or "<no name>")
				end

				if DistanceSq(root.Position, Player.SpawnPos.Value.Position) > 81 then
					humanoid.Health = 0
					const wait_end = os.clock() + 10
					while State.Active and os.clock() < wait_end and (not State.Humanoid or State.Humanoid.Health <= 0) do
						task.wait(0.25)
					end
				end

				task.wait(1)
			end
			return false
		end

		const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		-- Only smooth on attempt 0; retries walk raw node-by-node so blocked obstacle shortcuts are never re-entered
		const path = if waypoints == nil and attempt == 0
			then Kinematics.SmoothCollinear(raw_path, math.clamp(ws * 0.65, 26, 48), can_merge_los)
			else raw_path

		const overlay = if draw_route then draw_route.Draw(root.Position, path) else nil
		local success = true
		local failed_target: Vector3? = nil
		local prev_node_id: number? = nil

		for i, point in path do
			if Stopped(humanoid) then
				success = false
				break
			end

			const label = point.Label
			const should_jump = label == "Jump" or label == "Jump1"

			if label ~= "" and not should_jump then
				if RunCustomPath(label, point.Position) == false then
					failed_target = point.Position
					if prev_node_id and point.Id and type(Blocked) == "table" and type((Blocked :: any).PenalizeEdge) == "function" then
						(Blocked :: any).PenalizeEdge(prev_node_id, point.Id)
					end
					success = false
					break
				end
			else
				const target = point.Position
				const start_y = root.Position.Y

				if should_jump then
					const ok_v, vel = pcall(function()
						return root.AssemblyLinearVelocity
					end)
					const horiz_vel = if ok_v and vel then math.sqrt(vel.X * vel.X + vel.Z * vel.Z) else 0
					const settle = Kinematics.JumpSettleDelay(humanoid.WalkSpeed, horiz_vel, label == "Jump1")
					if settle > 0 then
						task.wait(settle)
					end

					local distance: number

					WaitWhile(function()
						distance = DistanceSq(root.Position, target)
						return distance > 16 and not Stopped(humanoid) and InAir(character, humanoid)
					end, 4)

					if Stopped(humanoid) then
						success = false
						break
					end

					if distance > 16 or math.abs(start_y - target.Y) > 2 then
						Jump()
					end
				end

				const next_point = path[i + 1]
				const precision = next_point == nil or next_point.Label ~= "" or should_jump
				if not WalkTo(humanoid, root, target, 4, false, next_point and next_point.Position, start_y, false, precision) then
					failed_target = target
					if prev_node_id and point.Id and type(Blocked) == "table" and type((Blocked :: any).PenalizeEdge) == "function" then
						(Blocked :: any).PenalizeEdge(prev_node_id, point.Id)
					end
					success = false
					break
				end
			end
			prev_node_id = point.Id
		end

		if draw_route then
			draw_route.Clear(overlay)
		end

		if success then
			return true
		end
		last_fail_pos = root.Position
		if failed_target then
			last_fail_dir = Vector3.new(failed_target.X - last_fail_pos.X, 0, failed_target.Z - last_fail_pos.Z)
		else
			last_fail_dir = nil
		end
		if Stopped(humanoid) or attempt >= max_attempts then
			if not Stopped(humanoid) then
				task.wait(0.35)
			end
			return false
		end
	end

	return false
end

return {
	GetPath = GetPath,
	Pathfind = Pathfind,
}
