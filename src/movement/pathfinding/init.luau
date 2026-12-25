const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State

const Search = require("@s/movement/pathfinding/search")
const Kinematics = require("@s/movement/pathfinding/kinematics")
const CannonCosts = require("@s/movement/pathfinding/paths/cannon_costs")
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
local los_params: RaycastParams? = nil

const MAX_REPATHS = 2
const LOS_OFFSET = Vector3.new(0, 2.5, 0)

const function get_los_params(): RaycastParams?
	if los_params then
		return los_params
	end
	if not workspace or type(workspace.FindFirstChild) ~= "function" then
		return nil
	end
	const filter: { Instance } = {}
	for _, folder_name in { "Map", "Gates", "Leaderboards" } do
		const found = workspace:FindFirstChild(folder_name)
		if found then
			table.insert(filter, found)
		end
	end
	const decos = workspace:FindFirstChild("Decorations")
	if decos and type(decos.GetDescendants) == "function" then
		for _, v in decos:GetDescendants() do
			if v:IsA("Model") then
				table.insert(filter, v)
			end
		end
	end
	const p = RaycastParams.new()
	p.FilterDescendantsInstances = filter
	p.FilterType = Enum.RaycastFilterType.Include
	los_params = p
	return p
end

const function can_merge_los(a: Vector3, b: Vector3): boolean
	if not workspace or type(workspace.Raycast) ~= "function" then
		return true
	end
	const p = get_los_params()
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
	custom_connections: Connections?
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
	const from, to = FindNodes(start, destination, waypoints, blocked and blocked.Nodes)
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
		const search_opts: Search.SearchOptions = {
			WalkSpeed = ws,
			JumpVelocity = jump_vel,
			Gravity = gravity,
			CannonCosts = if cannon then CannonCosts.Costs else nil,
			JumpLinks = if jumps_enabled then JumpLinks else nil,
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

	for attempt = 0, max_attempts do
		-- stylua: ignore start
		Walk.WaitUntilLanded(character, humanoid)
		if Stopped(humanoid) then return false end
		-- stylua: ignore end

		if attempt > 0 and DistanceSq(root.Position, waypoint) <= 25 then
			return true
		end

		const raw_path = if attempt == 0 and waypoints
			then waypoints
			else GetPath(root.Position, waypoint, StateConfig.cannon)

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
		const path = if waypoints == nil
			then Kinematics.SmoothCollinear(raw_path, math.clamp(ws * 0.85, 32, 65), can_merge_los)
			else raw_path

		const overlay = if draw_route then draw_route.Draw(root.Position, path) else nil
		local success = true

		for i, point in path do
			if Stopped(humanoid) then
				success = false
				break
			end

			const label = point.Label
			const should_jump = label == "Jump" or label == "Jump1"

			if label ~= "" and not should_jump then
				if RunCustomPath(label, point.Position) == false then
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
					success = false
					break
				end
			end
		end

		if draw_route then
			draw_route.Clear(overlay)
		end

		if success then
			return true
		end
		if Stopped(humanoid) or attempt >= max_attempts then
			return false
		end
	end

	return false
end

return {
	GetPath = GetPath,
	Pathfind = Pathfind,
}
