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
const Tween = require("@s/movement/tween")
const TweenTo = Tween.TweenTo
const GlideTo = Tween.GlideTo
const HoldAt = Tween.HoldAt
const Walk = require("@s/movement/walk")
const Stopped = Walk.Stopped

const MenuTask = require("@s/tasks/main/2.menus")
const DoDialog = MenuTask.DoDialog
const Dialog = MenuTask.Dialog
const Telemetry = require("@s/utils/token_telemetry")

const CAVE_RANGE = 500
const CAVE_RANGE_SQ = CAVE_RANGE * CAVE_RANGE
const LAIR_MIN_Y = 10000
const GUMMY_TOUCH_WINDOW = 1.75
const JUMP_POS = Vector3.new(-2, 0, 8)

const params = RaycastParams.new()
params.FilterDescendantsInstances = { workspace.Cave }
params.FilterType = Enum.RaycastFilterType.Include

local GummyLeave: () -> boolean
local MoveToGlueDispenser: (Vector3) -> boolean

const function is_lair_destination(waypoint: Vector3, name: string?): boolean
	return waypoint.Y > LAIR_MIN_Y
		or name == "Glue Dispenser"
		or name == "Gummy Mask"
		or name == "Gummyballer"
		or name == "Gummy Boots"
		or name == "Gummy Bear"
end

const function is_gummy_touch_fresh(now: number?): boolean
	const ts = Items.GummyBee
	if type(ts) ~= "number" then
		return false
	end
	return ((now or os.clock()) - ts) < GUMMY_TOUCH_WINDOW
end

const function get_gummy_statue_target(claimer: Instance, platform: BasePart): Vector3
	local best_pos: Vector3? = nil
	local best_y = platform.Position.Y
	if type(claimer.GetDescendants) == "function" then
		for _, desc in claimer:GetDescendants() do
			if desc ~= platform and desc:IsA("BasePart") and desc.Position.Y > best_y + 1.5 then
				best_y = desc.Position.Y
				best_pos = desc.Position
			end
		end
	end
	if best_pos then
		return best_pos
	end
	if claimer:IsA("Model") and type(claimer.GetBoundingBox) == "function" then
		const ok, cf, size = pcall(claimer.GetBoundingBox, claimer)
		if ok and cf and size then
			return cf.Position + Vector3.new(0, size.Y * 0.35, 0)
		end
	end
	return platform.Position + Vector3.new(0, 7, 0)
end

const function Move(waypoint: Vector3, name: string?, waypoints: { Types.Waypoint }?, skip_cave_exit: boolean?): boolean
	if not skip_cave_exit and is_lair_destination(waypoint, name) then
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

MoveToGlueDispenser = function(waypoint: Vector3): boolean
	const character = State.Character
	const humanoid = State.Humanoid
	const root = State.Root

	if root.Position.Y < LAIR_MIN_Y and (root.Position - waypoint).Magnitude > CAVE_RANGE then
		const ok_c, cache = pcall(Remotes.Cache)
		const gumdrops = if ok_c and type(cache) == "table" and type(cache.Eggs) == "table"
			then (cache.Eggs.Gumdrops or 0)
			else 1
		if gumdrops <= 0 then
			if State.Console then
				State.Console.Warn("Gummy Lair: No Gumdrops available to enter")
			end
			return false
		end

		const toys = workspace:FindFirstChild("Toys")
		const claimer = if toys then toys:FindFirstChild("Gummy Bee Claimer") else nil
		const platform = if claimer then claimer:FindFirstChild("Platform") else nil

		if not claimer or not platform or not platform:IsA("BasePart") then
			return false
		end

		const approach_pos = platform.Position + JUMP_POS
		if not Move(approach_pos, "Gummy Bee Claimer", nil, true) then
			return false
		end

		-- Wait out Gumdrops 2s cooldown BEFORE jumping so Gumdrops fires immediately inside the 2s touch window
		const now_srv = workspace:GetServerTimeNow()
		const last = if ok_c and type(cache) == "table" and type(cache.PlayerActiveTimes) == "table"
			then cache.PlayerActiveTimes.Gumdrops
			else nil
		local cooldown = if type(last) == "number" then math.clamp(2.1 - (now_srv - last), 0, 2.1) else 0

		while cooldown > 0 and not Stopped(humanoid) do
			cooldown -= Heartbeat:Wait()
		end
		if Stopped(humanoid) then
			return false
		end

		-- Backup GUI Alerts listener in case ReceiveAlert hook missed the alert callback
		local alert_conn: RBXScriptConnection? = nil
		const pgui = if Player and type(Player.FindFirstChild) == "function"
			then Player:FindFirstChild("PlayerGui")
			else (if Player then (Player :: any).PlayerGui else nil)
		const sgui = if pgui and type(pgui.FindFirstChild) == "function" then pgui:FindFirstChild("ScreenGui") else nil
		const alerts_gui = if sgui and type(sgui.FindFirstChild) == "function" then sgui:FindFirstChild("Alerts") else nil
		if alerts_gui and alerts_gui.ChildAdded then
			alert_conn = alerts_gui.ChildAdded:Connect(function(child: Instance)
				if child:IsA("TextLabel") then
					task.defer(function()
						if child.Parent and string.find(child.Text, "The Gummy Bee wants", 1, true) then
							Items.GummyBee = os.clock()
						end
					end)
				end
			end)
		end

		const statue_pos = get_gummy_statue_target(claimer, platform)
		const plat_pos = platform.Position
		Items.GummyBee = nil

		-- Actively jump and walk onto the Gummy Bee statue (up to 4 attempts) until fresh server touch alert fires
		local triggered = false
		for attempt = 1, 4 do
			if Stopped(humanoid) then
				break
			end
			if not Walk.WaitUntilLanded(character, humanoid) then
				break
			end

			const climb_target = if attempt % 2 == 1 then statue_pos else plat_pos + Vector3.new(0, 6, 0)
			if attempt > 1 then
				Walk.WalkTo(humanoid, root, approach_pos, 4, false, nil, nil, false, true)
			end

			Walk.Jump()
			const attempt_end = os.clock() + 1.15
			const cx, cz = climb_target.X, climb_target.Z

			while os.clock() < attempt_end and not Stopped(humanoid) do
				if is_gummy_touch_fresh() then
					triggered = true
					break
				end
				const p = root.Position
				const dx, dz = cx - p.X, cz - p.Z
				const dsq = dx * dx + dz * dz
				if dsq > 1 then
					const inv = 1 / math.sqrt(dsq)
					humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
				else
					humanoid:Move(Vector3.zero, false)
				end
				PreRender:Wait()
			end

			if triggered then
				break
			end
			task.wait(0.15)
		end

		if alert_conn then
			pcall(alert_conn.Disconnect, alert_conn)
		end

		-- Never waste Gumdrops if the Gummy Bee statue did not ask for them within the 2s BSS server window
		if not triggered and not is_gummy_touch_fresh() then
			if State.Console then
				State.Console.Warn("Gummy Lair: Gummy Bee prompt did not trigger — skipped Gumdrops")
			end
			return false
		end

		humanoid:Move(Vector3.zero, false)
		Remotes.Event.PlayerActivesCommand({
			Name = "Gumdrops",
		})
		Items.GummyBee = nil

		const wx, wy, wz = waypoint.X, waypoint.Y, waypoint.Z
		if
			not WaitWhile(function()
				if Stopped(humanoid) then
					return false
				end
				const p = root.Position
				if p.Y > LAIR_MIN_Y then
					return false
				end
				const dx, dy, dz = p.X - wx, p.Y - wy, p.Z - wz
				return dx * dx + dy * dy + dz * dz > CAVE_RANGE_SQ
			end, 4) or Stopped(humanoid)
		then
			return false
		end

		if root.Position.Y < LAIR_MIN_Y and (root.Position - waypoint).Magnitude > CAVE_RANGE then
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
const DEFAULT_TOKEN_HOLD_MS = 500
const MIN_TOKEN_HOLD_SEC = 0.05
const MAX_TOKEN_HOLD_SEC = 2.0
const TOKEN_RETRY_BACKOFF = 0.35
const TWEEN_TOKEN_ARRIVE_XZ_SQ = 4.0 -- 2.0 studs XZ
const TWEEN_TOKEN_ARRIVE_3D_SQ = 16.0 -- < 4.0 studs 3D (strictly inside BSS < 5.0 stud sphere)
const WALK_TOKEN_ARRIVE_XZ_SQ = 9.0 -- 3.0 studs XZ (core chord >=8 studs through BSS 5.0-stud sphere)
const WALK_TOKEN_ARRIVE_3D_SQ = 17.64 -- 4.2 studs 3D (strictly inside BSS < 5.0 stud sphere)
const WALK_HOLD_RECENTER_XZ_SQ = 2.25 -- aim inside 1.5 studs while dwelling

const function get_token_hold_sec(): number
	const raw = StateConfig["token_hold_ms"]
	if type(raw) == "number" and raw == raw then
		return math.clamp(raw / 1000, MIN_TOKEN_HOLD_SEC, MAX_TOKEN_HOLD_SEC)
	end
	local ping = 0
	if Player and type((Player :: any).GetNetworkPing) == "function" then
		const ok, val = pcall((Player :: any).GetNetworkPing, Player)
		if ok and type(val) == "number" and val == val and val >= 0 then
			ping = val
		end
	end
	return math.clamp(math.max(DEFAULT_TOKEN_HOLD_MS / 1000, ping * 0.5 + 0.15), MIN_TOKEN_HOLD_SEC, MAX_TOKEN_HOLD_SEC)
end

const function walk_move_scaled(humanoid: Humanoid, dx: number, dz: number, dist_sq: number, ws: number): number
	if dist_sq <= 1e-4 then
		humanoid:Move(Vector3.zero, false)
		return 0
	end
	const dist = math.sqrt(dist_sq)
	-- Preserve full approach speed, then trim sooner at high WalkSpeed.
	local scale = 1.0
	if ws > 65 then
		const brake_d = math.clamp(ws * 0.048, 3.0, 7.5)
		if dist < brake_d then
			const min_scale = math.clamp(55 / ws, 0.35, 1.0)
			const t = math.clamp((dist - 2.0) / math.max(brake_d - 2.0, 1.0), 0, 1)
			scale = min_scale + (1.0 - min_scale) * t
		end
	end
	const inv = scale / dist
	humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
	return scale
end

const function resolve_tween_y(ty: number, player_y: number, has_bucket: boolean, is_cloud: boolean?): number
	const field_pos = State.FieldPosition
	if field_pos then
		const stand_y = field_pos.Y + 3.0
		if math.abs(stand_y - player_y) <= 12 and (is_cloud or not has_bucket or ty == 0 or math.abs(ty - stand_y) <= 10) then
			if has_bucket and not is_cloud and ty ~= 0 then
				if ty > stand_y + 2 then return ty + 1 end
				if ty < stand_y - 2 then
					-- Avoid sinking through the field for small dips, follow deeper slopes.
					return math.min(ty + 3, math.max(stand_y - 1, ty + 1.5))
				end
			end
			return stand_y
		end
	end
	return player_y
end

const function token_height(ty: number, player_y: number): number
	const y = resolve_tween_y(ty, player_y, true, false)
	return if math.abs(y - ty) > 3 then ty + 1.5 else y
end

const function brake_horizontal(root: BasePart)
	const v = root.AssemblyLinearVelocity
	if v and (v.X ~= 0 or v.Z ~= 0) then
		root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
	end
end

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

	if not root or not humanoid then return false end
	const range_sq = range * range
	const start = os.clock()
	const static_pos = if moving then nil else target :: any
	const static_x = if static_pos then static_pos.X else 0
	const static_y = if static_pos then static_pos.Y else 0
	const static_z = if static_pos then static_pos.Z else 0
	const tokens_id_map = Items.TokensIdMap
	const max_glide_hops = if moving then 6 else 3

	local walking = nil
	local win_dt = 0
	local win_start_dist: number? = nil
	local glide_hops = 0
	local last_move_scale = 1.0
	local attempt_logged = false
	const function timeout(mode: Telemetry.MoveMode)
		if Context.Cancelled or Context.Cancelled2 or State.Root ~= root or State.Humanoid ~= humanoid
			or humanoid.Health <= 0 or not bucket or not id or not bucket[id] or not tokens_id_map or not (tokens_id_map :: any)[id] then
			return
		end
		if Telemetry.RecordTimeout(id, mode, TOKEN_RETRY_BACKOFF) >= 2 then
			bucket[id] = nil
		end
	end
	local player_pos = root.Position
	local prev_pos = player_pos

	while true do
		if Context.Cancelled or Context.Cancelled2 or State.Root ~= root or State.Humanoid ~= humanoid
			or humanoid.Health <= 0 or bucket and id and not bucket[id] then
			return false
		end
		if bucket and id and tokens_id_map then
			const entry = (tokens_id_map :: any)[id]
			if entry and entry.End and entry.End <= os.clock() then
				(tokens_id_map :: any)[id] = nil
				const b_any: any = bucket
				b_any[id] = nil
				if entry.Bucket1 then
					entry.Bucket1[id] = nil
				end
				if entry.Bucket2 then
					entry.Bucket2[id] = nil
				end
				Telemetry.RecordExpire(id)
				return false
			end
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

		const use_tween = StateConfig["tween_enabled"] == true and StateConfig["tween_farm"] == true
		const is_tracked_token = remove == true
			and bucket ~= nil
			and id ~= nil
			and tokens_id_map ~= nil
			and (tokens_id_map :: any)[id] ~= nil
		const telemetry_mode: Telemetry.MoveMode = if use_tween then "Tween" else "WalkSpeed"
		if is_tracked_token then
			const tok_pos = Vector3.new(tx, ty, tz)
			if not attempt_logged then
				attempt_logged = true
				Telemetry.RecordAttempt(id, tok_pos, telemetry_mode)
			end
			Telemetry.RecordSweep(id, tok_pos, prev_pos.X, prev_pos.Y, prev_pos.Z, player_pos.X, player_pos.Y, player_pos.Z, telemetry_mode)
			prev_pos = player_pos
		end

		if use_tween and is_tracked_token then
			const target_y = token_height(ty, player_pos.Y)
			const dy_tok = ty - player_pos.Y
			const dy_goal = math.abs(target_y - player_pos.Y)

			if
				distance <= TWEEN_TOKEN_ARRIVE_XZ_SQ
				and dy_goal <= 1.5
				and (distance + dy_tok * dy_tok) < TWEEN_TOKEN_ARRIVE_3D_SQ
			then
				const hold_pos = Vector3.new(tx, target_y, tz)
				const is_collected = function(): boolean
					return Context.Cancelled == true
						or Context.Cancelled2 == true
						or (bucket :: any)[id] == nil
						or (tokens_id_map :: any)[id] == nil
				end

				if HoldAt then
					const function contact_target(): Vector3
						return if moving then (target :: any).Position else target :: Vector3
					end
					HoldAt(hold_pos, get_token_hold_sec(), is_collected, true, nil, contact_target)
				else
					Heartbeat:Wait()
				end

				const end_pos = root.Position
				Telemetry.RecordSweep(id, Vector3.new(tx, ty, tz), prev_pos.X, prev_pos.Y, prev_pos.Z, end_pos.X, end_pos.Y, end_pos.Z, "Tween")
				if StateConfig["tween_enabled"] and StateConfig["tween_farm"] then timeout("Tween") end
				-- Return false just like walking when BSS server collects a token so run_fallback()
				-- immediately chains to the next token instead of detouring to 34.flower
				return false
			end
		elseif not use_tween and is_tracked_token then
			const dy_tok = ty - player_pos.Y
			const inside_3d = (distance + dy_tok * dy_tok) < WALK_TOKEN_ARRIVE_3D_SQ
			if distance <= WALK_TOKEN_ARRIVE_XZ_SQ and inside_3d then
				const dwell = get_token_hold_sec()
				const deadline = os.clock() + dwell + 0.5
				local contact = 0
				local cur_p = player_pos
				while contact < dwell and os.clock() < deadline do
					if Context.Cancelled or Context.Cancelled2 or State.Root ~= root or State.Humanoid ~= humanoid
						or humanoid.Health <= 0 or not (bucket :: any)[id] or not (tokens_id_map :: any)[id]
					then
						return false
					end
					const pos = if moving then (target :: any).Position else target :: Vector3
					const cx, cy, cz = pos.X - cur_p.X, pos.Y - cur_p.Y, pos.Z - cur_p.Z
					const cd_sq = cx * cx + cz * cz
					-- Stop horizontal slide without fighting jumps or gravity. Steer gently back to center.
					const velocity = root.AssemblyLinearVelocity
					if cd_sq <= WALK_HOLD_RECENTER_XZ_SQ or (velocity and velocity.X ^ 2 + velocity.Z ^ 2 > 144) then
						brake_horizontal(root)
					end
					if cd_sq > WALK_HOLD_RECENTER_XZ_SQ then
						const ws = math.max(1, Kinematics.ClampSpeed(humanoid.WalkSpeed))
						const scale = math.min(1 / math.sqrt(cd_sq), 12 / ws)
						humanoid:Move(Vector3.new(cx * scale, 0, cz * scale), false)
					else
						humanoid:Move(Vector3.zero, false)
					end
					const dt = PreRender:Wait()
					const next_p = root.Position
					Telemetry.RecordSweep(id, pos, cur_p.X, cur_p.Y, cur_p.Z, next_p.X, next_p.Y, next_p.Z, "WalkSpeed")
					const nx, ny, nz = next_p.X - pos.X, next_p.Y - pos.Y, next_p.Z - pos.Z
					if cd_sq <= WALK_TOKEN_ARRIVE_XZ_SQ and cd_sq + cy * cy < WALK_TOKEN_ARRIVE_3D_SQ
						and nx * nx + nz * nz <= WALK_TOKEN_ARRIVE_XZ_SQ
						and nx * nx + ny * ny + nz * nz < WALK_TOKEN_ARRIVE_3D_SQ then
						contact += math.clamp(dt, 0, 0.1)
					else
						contact = 0
					end
					cur_p = next_p
				end
				timeout("WalkSpeed")
				return false
			end
		elseif distance < range_sq then
			if cloud then
				const now = if workspace and type(workspace.GetServerTimeNow) == "function"
					then workspace:GetServerTimeNow()
					else os.time()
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
				if use_tween and remove and bucket and id then
					Heartbeat:Wait()
				end
				if collect and id then
					Items.PreciseCollected[id] = true
				elseif remove and bucket and id then
					bucket[id] = nil
				end

				return true
			end
		end

		if use_tween then
			glide_hops += 1
			if glide_hops > max_glide_hops then
				if is_tracked_token then
					timeout("Tween")
				elseif remove and bucket and id then
					const b_any: any = bucket
					b_any[id] = nil
				end
				return false
			end

			const target_y = if is_tracked_token then token_height(ty, player_pos.Y) else resolve_tween_y(ty, player_pos.Y, bucket ~= nil, cloud)
			const should_abort = if bucket ~= nil and id ~= nil
				then function(): boolean
					if not (bucket :: any)[id] then
						return true
					end
					if is_tracked_token and (tokens_id_map :: any)[id] == nil then
						return true
					end
					return false
				end
				else nil
			const dyn_target = if moving
				then function(): Vector3?
					const p = (target :: any).Position
					return if is_tracked_token then Vector3.new(p.X, token_height(p.Y, root.Position.Y), p.Z) else p
				end
				else nil

			const goal = Vector3.new(tx, target_y, tz)
			const ok = if GlideTo
				then GlideTo(goal, StateConfig["tween_speed"], should_abort, dyn_target, not is_tracked_token)
				else TweenTo(goal, StateConfig["tween_speed"], false, true, should_abort)
			if is_tracked_token then
				const end_pos = root.Position
				Telemetry.RecordSweep(id, Vector3.new(tx, ty, tz), prev_pos.X, prev_pos.Y, prev_pos.Z, end_pos.X, end_pos.Y, end_pos.Z, "Tween")
			end
			if not ok then
				if is_tracked_token and StateConfig["tween_enabled"] and StateConfig["tween_farm"] then timeout("Tween") end
				return false
			end
			walking = true
			prev_pos = player_pos
			player_pos = root.Position
			continue
		end

		walking = true
		const cur_ws = Kinematics.ClampSpeed(humanoid.WalkSpeed)
		if is_tracked_token or (not cloud and range <= 4.5) then
			last_move_scale = walk_move_scaled(humanoid, dx, dz, distance, cur_ws)
		elseif distance > 1e-4 then
			const inv = 1 / math.sqrt(distance)
			humanoid:Move(Vector3.new(dx * inv, 0, dz * inv), false)
			last_move_scale = 1.0
		else
			humanoid:Move(Vector3.zero, false)
			last_move_scale = 0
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
					const expected = math.max(1.0, ws * math.max(last_move_scale, 0.2) * 0.12) * win_dt
					if (win_start_dist - cur_dist) < expected then
						if is_tracked_token then timeout("WalkSpeed") end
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
	IsLairDestination = is_lair_destination,
	IsGummyTouchFresh = is_gummy_touch_fresh,
	GetGummyStatueTarget = get_gummy_statue_target,
	ResolveTweenY = resolve_tween_y,
}
