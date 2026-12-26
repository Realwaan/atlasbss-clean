const Types = require("@s/types")
const Items = require("@s/listeners/state").Items

const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Services = require("@s/services")
const RunService = Services.RunService
const Heartbeat = RunService.Heartbeat
const PreRender = RunService.PreRender
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const Remotes = require("@s/remotes")
const Shops = require("@s/movement/shops")

const Pathfind = require("@s/movement/pathfinding").Pathfind
const Kinematics = require("@s/movement/pathfinding/kinematics")
const TweenTo = require("@s/movement/tween").TweenTo
const Walk = require("@s/movement/walk")
const Stopped = Walk.Stopped

const MenuTask = require("@s/tasks/main/2.menus")
const DoDialog = MenuTask.DoDialog
const Dialog = MenuTask.Dialog

const CAVE_RANGE = 500
const CAVE_RANGE_SQ = CAVE_RANGE * CAVE_RANGE
const JUMP_POS = Vector3.new(-2, 0, 8)

const params = RaycastParams.new()
params.FilterDescendantsInstances = { workspace.Cave }
params.FilterType = Enum.RaycastFilterType.Include

local GummyLeave: () -> boolean
local MoveToGlueDispenser: (Vector3) -> boolean

--todo pathfinding to glue dispenser > use cannon
--todo if glider is active, disable it
--todo use glider for movement

const function Move(waypoint: Vector3, name: string?, waypoints: { Types.Waypoint }?, skip_cave_exit: boolean?): boolean
	if name == "Glue Dispenser" or name == "Gummy Mask" or name == "Gummyballer" then
		return MoveToGlueDispenser(waypoint)
	end

	if not skip_cave_exit and (State.Root.Position - waypoint).Magnitude > 9 and not GummyLeave() then
		return false
	end

	const root = State.Root
	if (root.Position - waypoint).Magnitude > 9 then
		if StateConfig["tween_enabled"] == true then
			if not TweenTo(waypoint, StateConfig["tween_speed"]) then
				return false
			end
		else
			if not Pathfind(waypoint, name, waypoints) then
				return false
			end

			WaitWhile(function()
				return root.AssemblyLinearVelocity.Magnitude > 0.1
			end, 2)

			if (root.Position - waypoint).Magnitude > 9 then
				return false
			end
		end
	end
	return true
end

--todo update glue dispenser
MoveToGlueDispenser = function(waypoint: Vector3): boolean
	const character = State.Character
	const humanoid = State.Humanoid
	const root = State.Root

	if (root.Position - waypoint).Magnitude > CAVE_RANGE then
		const claimer = workspace.Toys:FindFirstChild("Gummy Bee Claimer")
		const platform = if claimer then claimer:FindFirstChild("Platform") else nil

		if
			not platform
			or not platform:IsA("BasePart")
			or not Move(platform.Position + JUMP_POS, "Gummy Bee Claimer", nil, true)
		then
			return false
		end

		const now = workspace:GetServerTimeNow()
		const last = Remotes.Cache().PlayerActiveTimes.Gumdrops
		local cooldown = if type(last) == "number" then math.clamp(2 - (now - last), 0, 2) else 0

		while cooldown > 0 and not Stopped(humanoid) do
			cooldown -= Heartbeat:Wait()
		end

		if not Walk.WaitUntilLanded(character, humanoid) then
			return false
		end

		Walk.Jump()
		const end_time = os.clock() + 4

		while not Items.GummyBee and os.clock() < end_time and Heartbeat:Wait() do
			if Stopped(humanoid) then
				return false
			end
		end

		Remotes.Event.PlayerActivesCommand({
			Name = "Gumdrops",
		})

		const wx, wy, wz = waypoint.X, waypoint.Y, waypoint.Z
		if
			not WaitWhile(function()
				if Stopped(humanoid) then
					return false
				end
				const p = root.Position
				const dx, dy, dz = p.X - wx, p.Y - wy, p.Z - wz
				return dx * dx + dy * dy + dz * dz > CAVE_RANGE_SQ
			end, 4) or Stopped(humanoid)
		then
			return false
		end

		if not Walk.WaitUntilLanded(character, humanoid) then
			return false
		end
	end

	return Walk.WalkTo(humanoid, root, waypoint, 8, true)
end

GummyLeave = function(): boolean
	if (State.Root.Position - Shops.GummyBearShop).Magnitude >= CAVE_RANGE then
		return true
	end

	if table.find(Remotes.Cache().Accessories, "Gummy Mask") then
		const npc = workspace.NPCs["Gummy Bear"]
		if not Move(npc.Platform.Position, "Gummy Bear", nil, true) then
			return false
		end

		-- stylua: ignore start
		Remotes.Button("NPCs", nil, Player, npc)
		const visible = WaitWhile(function() return not Dialog.Visible end, 4)
		-- stylua: ignore end

		if not visible then
			return false
		end

		const root = State.Root
		const ok = DoDialog()

		if not ok then
			return false
		end

		const ppos = npc.Platform.Position
		const px, py, pz = ppos.X, ppos.Y, ppos.Z
		if
			not WaitWhile(function()
				const p = root.Position
				const dx, dy, dz = p.X - px, p.Y - py, p.Z - pz
				return dx * dx + dy * dy + dz * dz < CAVE_RANGE_SQ
			end, 4)
		then
			return false
		end
	else
		State.Humanoid.Health = 0
		Player.CharacterAdded:Wait()
		task.wait(1)
	end

	return not Context.Cancelled
end

const CLOUD_BOOSTS = {
	"Cloud Boost",
	"Cloud Boost+",
}

const function FarmParticle<K, V>(
	target: Vector3 | BasePart,
	range: number,
	bucket: ({ [K]: V? } | Types.TokenBucket)?,
	id: K?,
	remove: boolean?,
	collect: boolean?,
	moving: boolean?,
	cloud: boolean?
): boolean
	const root = State.Root
	const humanoid = State.Humanoid

	const range_sq = range * range
	const start = os.clock()
	const static_pos = if moving then nil else target :: any
	const static_x = if static_pos then static_pos.X else 0
	const static_y = if static_pos then static_pos.Y else 0
	const static_z = if static_pos then static_pos.Z else 0

	local walking = nil
	local win_dt = 0
	local win_start_dist: number? = nil
	local player_pos = root.Position

	while true do
		if Context.Cancelled or Context.Cancelled2 or bucket and id and not bucket[id] then
			return false
		end

		local tx, ty, tz
		if moving then
			const pos = (target :: any).Position
			tx, ty, tz = pos.X, pos.Y, pos.Z
		else
			tx, ty, tz = static_x, static_y, static_z
		end

		const dx = tx - player_pos.X
		const dz = tz - player_pos.Z
		const distance = dx * dx + dz * dz

		if distance < range_sq then
			if cloud then
				const now = os.time()
				for _, v in CLOUD_BOOSTS do
					const started = Remotes.GetBuffInfo(v)
					if started and now - started < 1 then
						cloud = nil
						break
					end
				end

				if not (walking and distance > 9) then
					walking = nil
					win_dt = 0
					win_start_dist = nil
					Heartbeat:Wait()
					player_pos = root.Position
					continue
				end
			else
				if collect and id then
					Items.PreciseCollected[id] = true
				elseif remove and bucket and id then
					bucket[id] = nil
				end

				return true
			end
		end

		if StateConfig["tween_enabled"] == true and StateConfig["tween_farm"] == true then
			const target_y = if ty > 1 and math.abs(ty - player_pos.Y) <= 10 then ty else player_pos.Y
			if not TweenTo(Vector3.new(tx, target_y, tz), StateConfig["tween_speed"], false, true) then
				return false
			end
			walking = true
			player_pos = root.Position
			continue
		end

		walking = true
		if distance > 0 then
			const inv = 1 / math.sqrt(distance)
			humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
		else
			humanoid:Move(Vector3.zero, false)
		end
		const dt = PreRender:Wait()

		player_pos = root.Position
		if os.clock() - start > 0.2 then
			if win_start_dist == nil then
				local ctx, ctz
				if moving then
					const cur_target = (target :: any).Position
					ctx, ctz = cur_target.X, cur_target.Z
				else
					ctx, ctz = static_x, static_z
				end
				const cdx = ctx - player_pos.X
				const cdz = ctz - player_pos.Z
				win_start_dist = math.sqrt(cdx * cdx + cdz * cdz)
				win_dt = 0
			else
				win_dt += dt
				if win_dt >= 0.35 then
					local ctx, ctz
					if moving then
						const cur_target = (target :: any).Position
						ctx, ctz = cur_target.X, cur_target.Z
					else
						ctx, ctz = static_x, static_z
					end
					const cdx = ctx - player_pos.X
					const cdz = ctz - player_pos.Z
					const cur_dist = math.sqrt(cdx * cdx + cdz * cdz)
					const ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
					const expected = math.max(1.5, ws * 0.12) * win_dt
					if (win_start_dist - cur_dist) < expected then
						return false
					end
					win_start_dist = cur_dist
					win_dt = 0
				end
			end
		else
			win_start_dist = nil
			win_dt = 0
		end
	end
end

return {
	Move = Move,
	TweenTo = TweenTo,
	GummyLeave = GummyLeave,
	FarmParticle = FarmParticle,
}
