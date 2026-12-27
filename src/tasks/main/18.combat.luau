const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Player = Services.LocalPlayer
const Items = require("@s/listeners/state").Items
const Field = require("@s/movement/field")
const Move = require("@s/movement").Move
const Tween = require("@s/movement/tween")
const Walk = require("@s/movement/walk")
const WalkTo = Walk.WalkTo
const BossLoot = require("@s/features/boss_loot")
const CombatKite = require("@s/features/combat_kite")

type BugEntry = {
	read ConfigKey: string,
	read Label: string,
	read Spawner: string,
	read Field: string,
}

-- Verified verbatim against BSS workspace.MonsterSpawners (23 spawners)
const BUG_RUN_LIST: { BugEntry } = {
	{ ConfigKey = "ladybug", Label = "Ladybug", Spawner = "Ladybug Bush", Field = "Clover Field" },
	{ ConfigKey = "ladybug", Label = "Ladybug", Spawner = "Ladybug Bush 2", Field = "Strawberry Field" },
	{ ConfigKey = "ladybug", Label = "Ladybug", Spawner = "Ladybug Bush 3", Field = "Strawberry Field" },
	{ ConfigKey = "ladybug", Label = "Ladybug", Spawner = "MushroomBush", Field = "Mushroom Field" },

	{ ConfigKey = "beetle", Label = "Rhino Beetle", Spawner = "Rhino Bush", Field = "Clover Field" },
	{ ConfigKey = "beetle", Label = "Rhino Beetle", Spawner = "Rhino Cave 1", Field = "Blue Flower Field" },
	{ ConfigKey = "beetle", Label = "Rhino Beetle", Spawner = "Rhino Cave 2", Field = "Bamboo Field" },
	{ ConfigKey = "beetle", Label = "Rhino Beetle", Spawner = "Rhino Cave 3", Field = "Bamboo Field" },
	{ ConfigKey = "beetle", Label = "Rhino Beetle", Spawner = "PineappleBeetle", Field = "Pineapple Patch" },

	{ ConfigKey = "spider", Label = "Spider", Spawner = "Spider Cave", Field = "Spider Field" },

	{ ConfigKey = "mantis", Label = "Mantis", Spawner = "ForestMantis1", Field = "Pine Tree Forest" },
	{ ConfigKey = "mantis", Label = "Mantis", Spawner = "ForestMantis2", Field = "Pine Tree Forest" },
	{ ConfigKey = "mantis", Label = "Mantis", Spawner = "PineappleMantis1", Field = "Pineapple Patch" },

	{ ConfigKey = "scorpion", Label = "Scorpion", Spawner = "RoseBush", Field = "Rose Field" },
	{ ConfigKey = "scorpion", Label = "Scorpion", Spawner = "RoseBush2", Field = "Rose Field" },

	{ ConfigKey = "werewolf", Label = "Werewolf", Spawner = "WerewolfCave", Field = "Cactus Field" },
}

const COMBAT_KEYS = {
	"ladybug",
	"beetle",
	"spider",
	"mantis",
	"scorpion",
	"werewolf",
	"tunnel_bear",
	"king_beetle",
	"crab",
	"snail",
	"mondo",
	"snowbear",
	"roboparty",
	"roboparty_spawn",
}

-- Verified White Tunnel corridor from navmesh [2993] (284,6,-46) -> [2994] (403,6,-37) -> east wall ~507
const TUNNEL_ENTRY = Vector3.new(284, 6, -46)
const TUNNEL_MIN_X = 288
const TUNNEL_MAX_X = 498
const TUNNEL_MIN_Z = -50
const TUNNEL_MAX_Z = -34
const TUNNEL_KITE_DIST = 34 -- BSS Tunnel Bear AttackRadius=15, WalkSpeed=6, AttackPower=1000
const TUNNEL_DANGER_DIST = 26
const TUNNEL_SLIP_WALL_MARGIN = 12
const TUNNEL_WALL_OFFSET_Z = 7.5
const TUNNEL_PROBE_X = 485

const TUNNEL_BOUNDS: BossLoot.LootBounds = {
	MinX = TUNNEL_MIN_X,
	MaxX = TUNNEL_MAX_X,
	MinZ = TUNNEL_MIN_Z,
	MaxZ = TUNNEL_MAX_Z,
	MinY = 0,
	MaxY = 14,
}

-- Verified King Beetle Lair floor from navmesh nodes 199..278 (X=121..238, Z=149..240, Y=2; flat, zero obstacles)
const KING_BEETLE_ARENA = Vector3.new(180, 4, 194)
const KING_BEETLE_SAFE_MIN_X = 134
const KING_BEETLE_SAFE_MAX_X = 225
const KING_BEETLE_SAFE_MIN_Z = 162
const KING_BEETLE_SAFE_MAX_Z = 227
const KING_BEETLE_BOUNDS: BossLoot.LootBounds = {
	MinX = 124,
	MaxX = 235,
	MinZ = 151,
	MaxZ = 237,
	MinY = 0,
	MaxY = 12,
}
-- Counter-clockwise diamond inside cave floor: 15-21 studs from every wall, >=23.5 studs from center
-- (BSS King Beetle AttackRadius=17, TargetingDistance=28, AimingPeriod=2.4s, LungePower=60)
const KING_BEETLE_DIAMOND: { Vector3 } = {
	Vector3.new(180, 4, 164), -- North
	Vector3.new(142, 4, 194), -- West
	Vector3.new(180, 4, 224), -- South
	Vector3.new(218, 4, 194), -- East
}
const KING_BEETLE_AVOID_SQ = 18 * 18
const KING_BEETLE_DANGER_DIST = 24
const KING_BEETLE_REV_HYSTERESIS_SQ = 64
const KING_BEETLE_REV_COOLDOWN = 1.0
const BOSS_MAX_TWEEN_SPEED = 36 -- capped evasion speed so bees stay locked & boss proximity is reactive
const BOSS_MIN_TWEEN_SPEED = 16
const UP_3 = Vector3.new(0, 3, 0)
const BUFF_WL_KEYS: { read [string]: string } = {
	stingers = "stingers_wl",
	starsaw = "starsaw_wl",
}

local last_stinger = 0
local last_starsaw = 0
local last_oil = 0
local mondo_was_alive = false
local mondo_loot_until = 0
local mondo_tagged_hour = -1
local mondo_yaw: number? = nil
local snowbear_was_alive = false
local snowbear_last_pos: Vector3? = nil
local snowbear_yaw: number? = nil
local roboparty_was_alive = false
local roboparty_last_pos: Vector3? = nil
local crab_retry_after = 0
local snail_session_start: number? = nil
local snail_retry_after = 0

const BATTLE_BUFF_NAMES: { read [string]: boolean } = {
	["Focus"] = true,
	["Baby Love"] = true,
	["Melody"] = true,
	["Precision"] = true,
}

const function find_battle_token(
	player_pos: Vector3,
	boss_pos: Vector3?,
	field_name: string?,
	bounds: BossLoot.LootBounds?
): Vector3?
	if boss_pos then
		const bdx, bdz = player_pos.X - boss_pos.X, player_pos.Z - boss_pos.Z
		if (bdx * bdx + bdz * bdz) < (24 * 24) then
			return nil
		end
	end
	const field_buckets = Items.Field
	const bucket = if field_name and field_buckets then field_buckets[field_name] else nil
	if not bucket then
		return nil
	end
	local best_pos: Vector3? = nil
	local best_d_sq = 20 * 20
	const function consider(pos: Vector3)
		if bounds and (pos.X < bounds.MinX or pos.X > bounds.MaxX or pos.Z < bounds.MinZ or pos.Z > bounds.MaxZ) then
			return
		end
		if bounds and bounds.MinY and bounds.MaxY and (pos.Y < bounds.MinY or pos.Y > bounds.MaxY) then
			return
		end
		if boss_pos then
			const dx, dz = pos.X - boss_pos.X, pos.Z - boss_pos.Z
			if (dx * dx + dz * dz) < (20 * 20) then
				return
			end
		end
		const pdx, pdz = pos.X - player_pos.X, pos.Z - player_pos.Z
		const d_sq = pdx * pdx + pdz * pdz
		if d_sq < best_d_sq then
			best_d_sq = d_sq
			best_pos = pos
		end
	end
	if type(bucket.TokenLink) == "table" then
		for _, pos in bucket.TokenLink do
			consider(pos)
		end
	end
	if type(bucket.BuffToken) == "table" then
		for _, data in bucket.BuffToken do
			if data and data.Pos and BATTLE_BUFF_NAMES[data.Name] then
				consider(data.Pos)
			end
		end
	end
	return best_pos
end

const function compute_coconut_crab_step(
	player_pos: Vector3,
	center: Vector3,
	angle: number,
	boss_pos: Vector3?,
	coconuts: any,
	bounds: CombatKite.FieldBounds?,
	pull_center: boolean?
): Vector3
	return CombatKite.ComputeKiteStep(
		player_pos,
		center,
		bounds,
		CombatKite.GetMobSpec("Coconut Crab"),
		angle,
		boss_pos,
		coconuts,
		pull_center
	)
end

const function find_field_mob(name_substr: string, field_center: Vector3): (Instance?, Vector3?)
	local best: Instance? = nil
	local best_pos: Vector3? = nil
	local best_d_sq = math.huge
	const function check_mob(m: Instance)
		if not m or not m.Parent or not string.find(m.Name, name_substr, 1, true) then
			return
		end
		const target = m:FindFirstChild("Target")
		if target and target:IsA("ObjectValue") and target.Value ~= nil and target.Value ~= Player then
			return
		end
		const root = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")
		if not root or not root:IsA("BasePart") then
			return
		end
		const p = root.Position
		const dx, dz = p.X - field_center.X, p.Z - field_center.Z
		const d_sq = dx * dx + dz * dz
		if d_sq < best_d_sq then
			best_d_sq = d_sq
			best = m
			best_pos = p
		end
	end
	if type(Items.Mob) == "table" then
		for m in Items.Mob do
			check_mob(m)
		end
	end
	if not best then
		const monsters = if workspace then workspace:FindFirstChild("Monsters") else nil
		if monsters then
			for _, m in monsters:GetChildren() do
				check_mob(m)
			end
		end
	end
	return best, best_pos
end

const function is_inside_bounds(pos: Vector3, bounds: CombatKite.FieldBounds): boolean
	return pos.X >= bounds.MinX and pos.X <= bounds.MaxX and pos.Z >= bounds.MinZ and pos.Z <= bounds.MaxZ
end

const function find_field_part(field_name: string): BasePart?
	const zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
	const zone = if zones then zones:FindFirstChild(field_name) else nil
	if zone and zone:IsA("BasePart") then
		return zone
	end
	return nil
end

const function pick_nearest_ready_bug(player_pos: Vector3): BugEntry?
	local best: BugEntry? = nil
	local best_d_sq = math.huge
	for _, bug in BUG_RUN_LIST do
		if StateConfig[bug.ConfigKey] ~= true or not Remotes.IsMobReady(bug.Spawner) then
			continue
		end
		const zone = find_field_part(bug.Field)
		if not zone then
			continue
		end
		const dx, dz = zone.Position.X - player_pos.X, zone.Position.Z - player_pos.Z
		const d_sq = dx * dx + dz * dz
		if d_sq < best_d_sq then
			best_d_sq = d_sq
			best = bug
		end
	end
	return best
end

const function can_use_combat_buff(kind: "stingers" | "starsaw", boss_label: string): boolean
	if StateConfig[kind] ~= true then
		return false
	end
	const wl = StateConfig[BUFF_WL_KEYS[kind] or `{kind}_wl`]
	if type(wl) == "table" and next(wl) ~= nil then
		return wl[boss_label] == true
	end
	return true
end

const function ensure_baby_love(): boolean
	if StateConfig["baby_love"] ~= true then
		return true
	end
	if Remotes.GetBuffInfo("Baby Love") then
		return true
	end
	const deadline = os.clock() + 18
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if Remotes.GetBuffInfo("Baby Love") then
			return true
		end
		if StateConfig["baby_love_farm"] == true then
			const fname = State.FieldName
			const bucket = if fname and Items.Field then Items.Field[fname] else nil
			const buff_tokens = if bucket then bucket.BuffToken else nil
			if type(buff_tokens) == "table" then
				for _, data in buff_tokens do
					if data.Name == "Baby Love" and data.Pos then
						WalkTo(State.Humanoid, State.Root, data.Pos, 4)
						break
					end
				end
			end
		end
		task.wait(0.3)
	end
	return true
end

const function any_combat_enabled(): boolean
	for _, k in COMBAT_KEYS do
		if StateConfig[k] == true then
			return true
		end
	end
	return false
end

const function maybe_use_combat_buffs(boss_label: string)
	const now = os.clock()
	if can_use_combat_buff("stingers", boss_label) and (now - last_stinger) >= 28 then
		if not Remotes.GetBuffInfo("Stinger") then
			last_stinger = now
			pcall(Remotes.Event.PlayerActivesCommand, { Name = "Stinger" })
		end
	end
	if can_use_combat_buff("starsaw", boss_label) and (now - last_starsaw) >= 28 then
		if not Remotes.GetBuffInfo("Star Saw") then
			last_starsaw = now
			pcall(Remotes.Event.PlayerActivesCommand, { Name = "Stinger" })
		end
	end
	if boss_label == "Coconut Crab" and StateConfig["crab_oil"] == true and (now - last_oil) >= 30 then
		if not Remotes.GetBuffInfo("Oil") then
			last_oil = now
			pcall(Remotes.Event.PlayerActivesCommand, { Name = "Oil" })
		end
	end
end

const function point_to_segment_dist_sq(
	px: number,
	pz: number,
	ax: number,
	az: number,
	bx: number,
	bz: number
): number
	const abx = bx - ax
	const abz = bz - az
	const ab_len_sq = abx * abx + abz * abz
	if ab_len_sq <= 1e-6 then
		const dx = px - ax
		const dz = pz - az
		return dx * dx + dz * dz
	end
	const t = math.clamp(((px - ax) * abx + (pz - az) * abz) / ab_len_sq, 0, 1)
	const cx = ax + abx * t
	const cz = az + abz * t
	const dx = px - cx
	const dz = pz - cz
	return dx * dx + dz * dz
end

const function choose_next_diamond_step(
	vertices: { Vector3 },
	cur_idx: number,
	dir: number,
	player_pos: Vector3,
	boss_pos: Vector3?,
	next_rev_ok: number,
	now: number
): (number, number, number)
	const count = #vertices
	const cand_fwd = ((cur_idx - 1 + dir) % count) + 1
	if not boss_pos or now < next_rev_ok then
		return cand_fwd, dir, next_rev_ok
	end

	const cand_rev = ((cur_idx - 1 - dir) % count) + 1
	const fv = vertices[cand_fwd]
	const rv = vertices[cand_rev]
	const px, pz = player_pos.X, player_pos.Z
	const bx, bz = boss_pos.X, boss_pos.Z
	const clr_fwd = point_to_segment_dist_sq(bx, bz, px, pz, fv.X, fv.Z)
	const clr_rev = point_to_segment_dist_sq(bx, bz, px, pz, rv.X, rv.Z)

	if clr_fwd < KING_BEETLE_AVOID_SQ and clr_rev > clr_fwd + KING_BEETLE_REV_HYSTERESIS_SQ then
		return cand_rev, -dir, now + KING_BEETLE_REV_COOLDOWN
	end
	return cand_fwd, dir, next_rev_ok
end

const function find_live_boss(item_key: string, name_substr: string): (Instance?, Vector3?)
	const tracked = (Items :: any)[item_key]
	if tracked and tracked.Parent then
		const root = tracked:FindFirstChild("HumanoidRootPart") or tracked:FindFirstChildWhichIsA("BasePart")
		if root and root:IsA("BasePart") then
			return tracked, root.Position
		end
		return tracked, nil
	end
	const monsters = if workspace then workspace:FindFirstChild("Monsters") else nil
	if monsters then
		for _, m in monsters:GetChildren() do
			if string.find(m.Name, name_substr, 1, true) then
				const target = m:FindFirstChild("Target")
				if target and target:IsA("ObjectValue") and target.Value ~= nil and target.Value ~= Player then
					continue
				end
				const root = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")
				if root and root:IsA("BasePart") then
					return m, root.Position
				end
				return m, nil
			end
		end
	end
	return nil, nil
end

const function circle_fight(
	spawner: string,
	center: Vector3,
	radius: number,
	max_sec: number,
	boss_label: string?,
	item_key: string?
): (boolean, Vector3?)
	const cx, cy, cz = center.X, center.Y, center.Z
	const deadline = os.clock() + max_sec
	local angle = 0
	local saw_boss = false
	local missing_since: number? = nil
	local last_boss_pos: Vector3? = nil

	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Remotes.IsMobReady(spawner) then
			return true, last_boss_pos
		end
		if boss_label and item_key then
			const live, pos = find_live_boss(item_key, boss_label)
			if live then
				saw_boss = true
				missing_since = nil
				if pos then
					last_boss_pos = pos
				end
			elseif saw_boss then
				const now = os.clock()
				if not missing_since then
					missing_since = now
				elseif (now - missing_since) >= 0.5 then
					return true, last_boss_pos
				end
			end
		end
		if boss_label then
			maybe_use_combat_buffs(boss_label)
		end
		angle += 0.9
		const target = Vector3.new(cx + math.cos(angle) * radius, cy, cz + math.sin(angle) * radius)
		WalkTo(State.Humanoid, State.Root, target, 4)
		task.wait(0.25)
	end
	return not Remotes.IsMobReady(spawner), last_boss_pos
end

const function resolve_boss_tween_speed(raw_speed: any): number
	const spd = if type(raw_speed) == "number" then raw_speed else BOSS_MAX_TWEEN_SPEED
	return math.clamp(spd, BOSS_MIN_TWEEN_SPEED, BOSS_MAX_TWEEN_SPEED)
end

const function get_root_yaw(root: BasePart): number?
	return CombatKite.GetRootYaw(root)
end

const BOSS_TURN_RATE = 10.0

const function step_boss_move(
	humanoid: Humanoid,
	root: BasePart,
	target: Vector3,
	dt: number,
	use_tween: boolean,
	spd: number,
	cur_yaw: number?
): number?
	return CombatKite.StepMove(humanoid, root, target, dt, use_tween, spd, cur_yaw, Tween, BOSS_TURN_RATE)
end

const function wait_boss_step(use_tween: boolean): number
	if use_tween and Tween and Tween.WaitVisualStep then
		return math.clamp(Tween.WaitVisualStep(), 1 / 240, 0.08)
	end
	const rs = Services.RunService
	const sig = if rs then (if use_tween then rs.Heartbeat else rs.PreRender) else nil
	if sig then
		const raw_dt = sig:Wait()
		if type(raw_dt) == "number" and raw_dt > 0 then
			return math.clamp(raw_dt, 1 / 240, 0.08)
		end
		return 1 / 60
	end
	task.wait(0.03)
	return 0.03
end

const function compute_king_beetle_step(
	vertices: { Vector3 },
	cur_idx: number,
	dir: number,
	player_pos: Vector3,
	boss_pos: Vector3?,
	next_rev_ok: number,
	now: number
): (Vector3, number, number, number, boolean)
	const count = #vertices
	local target_idx = cur_idx
	const cur_v = vertices[target_idx]
	const vdx = cur_v.X - player_pos.X
	const vdz = cur_v.Z - player_pos.Z
	if (vdx * vdx + vdz * vdz) <= 25 then
		target_idx, dir, next_rev_ok = choose_next_diamond_step(
			vertices,
			target_idx,
			dir,
			player_pos,
			boss_pos,
			next_rev_ok,
			now
		)
	end

	local goal = vertices[target_idx]
	local evading = false
	if boss_pos then
		const bdx = player_pos.X - boss_pos.X
		const bdz = player_pos.Z - boss_pos.Z
		const bdist_sq = bdx * bdx + bdz * bdz
		if bdist_sq < (KING_BEETLE_DANGER_DIST * KING_BEETLE_DANGER_DIST) then
			evading = true
			-- Flip direction along the diamond if the current heading moves toward the beetle
			target_idx, dir, next_rev_ok = choose_next_diamond_step(
				vertices,
				cur_idx,
				dir,
				player_pos,
				boss_pos,
				next_rev_ok,
				now
			)
			const t_goal = vertices[target_idx]
			const bdist = math.sqrt(math.max(bdist_sq, 1e-4))
			const ax, az = bdx / bdist, bdz / bdist
			const gdx, gdz = t_goal.X - player_pos.X, t_goal.Z - player_pos.Z
			const gdist = math.sqrt(math.max(gdx * gdx + gdz * gdz, 1e-4))
			const tx, tz = gdx / gdist, gdz / gdist
			-- Blend strong away-push (75%) with diamond tangent (25%) clamped safely inside cave floor
			const ex = math.clamp(player_pos.X + (ax * 0.75 + tx * 0.25) * 20, KING_BEETLE_SAFE_MIN_X, KING_BEETLE_SAFE_MAX_X)
			const ez = math.clamp(player_pos.Z + (az * 0.75 + tz * 0.25) * 20, KING_BEETLE_SAFE_MIN_Z, KING_BEETLE_SAFE_MAX_Z)
			goal = Vector3.new(ex, cur_v.Y, ez)
		end
	end

	return goal, target_idx, dir, next_rev_ok, evading
end

const function compute_tunnel_bear_step(
	player_pos: Vector3,
	boss_pos: Vector3?,
	slip_dir: number,
	away_dir: number
): (Vector3, number, number, boolean, boolean)
	-- Probe calmly east from west entry (284) ONLY until Tunnel Bear spawns (never walk blind to 507)
	if not boss_pos then
		const center_z = if player_pos.X < 360 then -45 else -40
		return Vector3.new(TUNNEL_PROBE_X, player_pos.Y, center_z), 0, away_dir, false, false
	end

	const px, pz = player_pos.X, player_pos.Z
	const bx, bz = boss_pos.X, boss_pos.Z
	const lane_z = math.clamp(bz, TUNNEL_MIN_Z, TUNNEL_MAX_Z)
	const dx = px - bx
	const dz = pz - bz
	const dist = math.sqrt(dx * dx + dz * dz)

	-- Complete active wall-slip bypass until safely past Tunnel Bear on the open side
	if slip_dir ~= 0 then
		if dx * slip_dir >= 18 then
			return Vector3.new(math.clamp(bx + slip_dir * TUNNEL_KITE_DIST, TUNNEL_MIN_X, TUNNEL_MAX_X), player_pos.Y, lane_z),
				0,
				slip_dir,
				false,
				false
		end
		const edge_z = math.clamp(bz + (if pz >= bz then TUNNEL_WALL_OFFSET_Z else -TUNNEL_WALL_OFFSET_Z), TUNNEL_MIN_Z, TUNNEL_MAX_Z)
		const past_x = math.clamp(bx + slip_dir * 42, TUNNEL_MIN_X, TUNNEL_MAX_X)
		return Vector3.new(past_x, player_pos.Y, edge_z), slip_dir, slip_dir, false, true
	end

	const dir = if dx < -0.5 then -1 elseif dx > 0.5 then 1 else away_dir
	const cornered_west = dir < 0 and (px - TUNNEL_MIN_X) <= TUNNEL_SLIP_WALL_MARGIN
	const cornered_east = dir > 0 and (TUNNEL_MAX_X - px) <= TUNNEL_SLIP_WALL_MARGIN
	if (cornered_west or cornered_east) and dist < (TUNNEL_DANGER_DIST + 4) then
		const new_dir = -dir
		const edge_z = math.clamp(bz + (if pz >= bz then TUNNEL_WALL_OFFSET_Z else -TUNNEL_WALL_OFFSET_Z), TUNNEL_MIN_Z, TUNNEL_MAX_Z)
		const past_x = math.clamp(bx + new_dir * 42, TUNNEL_MIN_X, TUNNEL_MAX_X)
		return Vector3.new(past_x, player_pos.Y, edge_z), new_dir, new_dir, true, true
	end

	-- Maintain safe 34-stud standoff along X (19 studs clear of AttackRadius=15, inside bee DPS range)
	const kite_x = math.clamp(bx + dir * TUNNEL_KITE_DIST, TUNNEL_MIN_X, TUNNEL_MAX_X)
	const evading = dist < TUNNEL_DANGER_DIST
	return Vector3.new(kite_x, player_pos.Y, lane_z), 0, dir, false, evading
end

const function diamond_fight(
	spawner: string,
	vertices: { Vector3 },
	max_sec: number,
	boss_label: string,
	item_key: string
): (boolean, Vector3?)
	const deadline = os.clock() + max_sec
	local cur_idx = 1
	local dir = 1
	local next_rev_ok = 0
	local saw_boss = false
	local missing_since: number? = nil
	local last_boss_pos: Vector3? = nil
	local cached_boss: Instance? = nil
	local cached_boss_root: BasePart? = nil
	local boss_yaw: number? = if State.Root then get_root_yaw(State.Root) else nil

	-- Start at the vertex closest to where the player entered
	if State.Root then
		const rpos = State.Root.Position
		local best_d_sq = math.huge
		for i, v in vertices do
			const dx, dz = v.X - rpos.X, v.Z - rpos.Z
			const d_sq = dx * dx + dz * dz
			if d_sq < best_d_sq then
				best_d_sq = d_sq
				cur_idx = i
			end
		end
	end

	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Remotes.IsMobReady(spawner) then
			return true, last_boss_pos
		end

		local boss_pos: Vector3? = nil
		if cached_boss and cached_boss.Parent and cached_boss_root and cached_boss_root.Parent then
			boss_pos = cached_boss_root.Position
		else
			const live, pos = find_live_boss(item_key, boss_label)
			cached_boss = live
			if live then
				const br = live:FindFirstChild("HumanoidRootPart") or live:FindFirstChildWhichIsA("BasePart")
				cached_boss_root = if br and br:IsA("BasePart") then br else nil
			else
				cached_boss_root = nil
			end
			boss_pos = pos
		end

		if cached_boss and cached_boss.Parent then
			saw_boss = true
			missing_since = nil
			if boss_pos then
				last_boss_pos = boss_pos
			end
		elseif saw_boss then
			const now = os.clock()
			if not missing_since then
				missing_since = now
			elseif (now - missing_since) >= 0.5 then
				return true, last_boss_pos
			end
		end

		maybe_use_combat_buffs(boss_label)

		const root = State.Root
		const humanoid = State.Humanoid
		if not root or not humanoid or humanoid.Health <= 0 then
			break
		end

		const use_tween = StateConfig["tween_enabled"] == true
		const spd = resolve_boss_tween_speed(StateConfig["tween_speed"])
		const dt = wait_boss_step(use_tween)
		local goal
		goal, cur_idx, dir, next_rev_ok = compute_king_beetle_step(
			vertices,
			cur_idx,
			dir,
			root.Position,
			boss_pos or last_boss_pos,
			next_rev_ok,
			os.clock()
		)
		const b_tok = find_battle_token(root.Position, boss_pos or last_boss_pos, "None", KING_BEETLE_BOUNDS)
		boss_yaw = step_boss_move(humanoid, root, b_tok or goal, dt, use_tween, spd, boss_yaw)
	end

	if State.Humanoid then
		pcall(function()
			State.Humanoid:Move(Vector3.zero, false)
		end)
	end
	return not Remotes.IsMobReady(spawner), last_boss_pos
end

const function run_tunnel_bear(force: boolean?): boolean
	if (not force and StateConfig["tunnel_bear"] ~= true) or not Remotes.IsMobReady("TunnelBear") then
		return false
	end
	if State.Console then
		State.Console.Status(true, "Fighting Tunnel Bear")
	end
	ensure_baby_love()
	-- Drop safely into west entrance (284,6,-46) — NEVER walk blind into Tunnel Bear at 507!
	if not Move(TUNNEL_ENTRY, "Tunnel Bear") then
		return false
	end

	const deadline = os.clock() + 145
	local saw_boss = false
	local missing_since: number? = nil
	local last_boss_pos: Vector3? = nil
	local cached_boss: Instance? = nil
	local cached_boss_root: BasePart? = nil
	local slip_dir = 0
	local away_dir = -1
	local killed = false
	local boss_yaw: number? = if State.Root then get_root_yaw(State.Root) else nil

	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Remotes.IsMobReady("TunnelBear") then
			killed = true
			break
		end

		local boss_pos: Vector3? = nil
		if cached_boss and cached_boss.Parent and cached_boss_root and cached_boss_root.Parent then
			boss_pos = cached_boss_root.Position
		else
			const live, pos = find_live_boss("TunnelBear", "Tunnel Bear")
			cached_boss = live
			if live then
				const br = live:FindFirstChild("HumanoidRootPart") or live:FindFirstChildWhichIsA("BasePart")
				cached_boss_root = if br and br:IsA("BasePart") then br else nil
			else
				cached_boss_root = nil
			end
			boss_pos = pos
		end

		if cached_boss and cached_boss.Parent then
			saw_boss = true
			missing_since = nil
			if boss_pos then
				last_boss_pos = boss_pos
			end
		elseif saw_boss then
			const now = os.clock()
			if not missing_since then
				missing_since = now
			elseif (now - missing_since) >= 0.5 then
				killed = true
				break
			end
		end

		maybe_use_combat_buffs("Tunnel Bear")

		const root = State.Root
		const humanoid = State.Humanoid
		if not root or not humanoid or humanoid.Health <= 0 then
			break
		end

		const use_tween = StateConfig["tween_enabled"] == true
		const spd = resolve_boss_tween_speed(StateConfig["tween_speed"])
		const dt = wait_boss_step(use_tween)
		local goal, should_jump
		goal, slip_dir, away_dir, should_jump = compute_tunnel_bear_step(
			root.Position,
			boss_pos or last_boss_pos,
			slip_dir,
			away_dir
		)
		if should_jump and Walk and Walk.Jump then
			Walk.Jump()
		end
		const tb_tok = if slip_dir == 0 then find_battle_token(root.Position, boss_pos or last_boss_pos, "None", TUNNEL_BOUNDS) else nil
		boss_yaw = step_boss_move(humanoid, root, tb_tok or goal, dt, use_tween, spd, boss_yaw)
	end

	if State.Humanoid then
		pcall(function()
			State.Humanoid:Move(Vector3.zero, false)
		end)
	end
	if killed then
		const fallback_pos = if State.Root then State.Root.Position else TUNNEL_ENTRY
		BossLoot.Sweep(last_boss_pos or fallback_pos, 85, 12, 1.4, nil, "Tunnel Bear")
	end
	return killed
end

const function run_king_beetle(): boolean
	if StateConfig["king_beetle"] ~= true or not Remotes.IsMobReady("King Beetle Cave") then
		return false
	end
	if State.Console then
		State.Console.Status(true, "Fighting King Beetle")
	end
	ensure_baby_love()
	if not Move(KING_BEETLE_DIAMOND[1], "King Beetle") then
		return false
	end
	const killed, last_boss_pos = diamond_fight("King Beetle Cave", KING_BEETLE_DIAMOND, 60, "King Beetle", "KingBeetle")
	if killed then
		-- Natro-style Amulet-first intercept before sweeping cave loot
		if StateConfig["amulet_kb"] == true then
			task.wait(1.5)
		end
		BossLoot.Sweep(last_boss_pos or KING_BEETLE_ARENA, 55, 12, 1.2, KING_BEETLE_BOUNDS, "King Beetle")
	end
	return killed
end

const function run_coconut_crab(): boolean
	if StateConfig["crab"] ~= true or os.clock() < crab_retry_after or not Remotes.IsMobReady("CoconutCrab") then
		return false
	end
	const zone = find_field_part("Coconut Field")
	if not zone then
		return false
	end
	if State.Console then
		State.Console.Status(true, "Fighting Coconut Crab")
	end
	ensure_baby_love()
	if not Move(zone.Position + Vector3.new(0, 3, 24), "Coconut Crab") then
		return false
	end

	const fight_start = os.clock()
	const deadline = fight_start + 900 -- 15m cap (Natro pattern)
	const bounds = CombatKite.GetFieldBounds(zone, 4)
	local angle = 0
	local saw_boss = false
	local missing_since: number? = nil
	local last_boss_pos: Vector3? = nil
	local killed = false
	local boss_yaw: number? = if State.Root then get_root_yaw(State.Root) else nil

	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Remotes.IsMobReady("CoconutCrab") then
			killed = true
			break
		end
		const live, boss_pos = find_live_boss("CocoCrab", "Coconut Crab")
		if live then
			saw_boss = true
			missing_since = nil
			if boss_pos then
				last_boss_pos = boss_pos
			end
		elseif saw_boss then
			const now = os.clock()
			if not missing_since then
				missing_since = now
			elseif (now - missing_since) >= 0.5 then
				killed = true
				break
			end
		end
		maybe_use_combat_buffs("Coconut Crab")
		const root = State.Root
		const humanoid = State.Humanoid
		if not root or not humanoid or humanoid.Health <= 0 then
			break
		end
		const use_tween = StateConfig["tween_enabled"] == true
		const spd = resolve_boss_tween_speed(StateConfig["tween_speed"])
		const dt = wait_boss_step(use_tween)
		angle += dt * 0.75
		-- Natro 24s cycle: pull gently toward center during last 5s so crab never pins player against walls
		const wave_t = (os.clock() - fight_start) % 24
		const b_tok = find_battle_token(root.Position, boss_pos or last_boss_pos, "Coconut Field", bounds)
		const goal = b_tok or compute_coconut_crab_step(
			root.Position,
			zone.Position + UP_3,
			angle,
			boss_pos or last_boss_pos,
			Items.Coconut,
			bounds,
			wave_t >= 19
		)
		boss_yaw = step_boss_move(humanoid, root, goal, dt, use_tween, spd, boss_yaw)
	end

	if State.Humanoid then
		pcall(function()
			State.Humanoid:Move(Vector3.zero, false)
		end)
	end
	if killed then
		BossLoot.Sweep(zone.Position + UP_3, 65, 14, 1.8, nil, "Coconut Crab")
	elseif State.Active and not Context.Cancelled then
		crab_retry_after = os.clock() + 1800 -- 30m backoff so under-leveled hives don't stall farming
	end
	return killed
end

const function run_mondo_chick(): boolean | string
	if StateConfig["mondo"] ~= true then
		return false
	end
	const now_t = os.date("!*t") :: { hour: number, min: number, sec: number }
	const max_min = if type(StateConfig["mondo_time"]) == "number" then StateConfig["mondo_time"] else 15
	const prep = StateConfig["mondo_prep"] == true
	const prep_sec = if type(StateConfig["mondo_prep_time"]) == "number" then StateConfig["mondo_prep_time"] else 20
	const mode = if type(StateConfig["mondo_mode"]) == "string" then StateConfig["mondo_mode"] else "Kill"

	if mode == "Guid" and not Items.Guiding then
		return false
	end

	const in_window = now_t.min < max_min or (prep and now_t.min == 59 and (60 - now_t.sec) <= prep_sec)
	if not in_window then
		return false
	end

	if mode == "Tag" and mondo_tagged_hour == now_t.hour then
		return false
	end

	local mondo_alive = Items.Mondo ~= nil and Items.Mondo.Parent ~= nil
	local mondo_pos: Vector3? = nil
	if mondo_alive then
		const mr = Items.Mondo:FindFirstChild("HumanoidRootPart") or Items.Mondo:FindFirstChildWhichIsA("BasePart")
		if mr and mr:IsA("BasePart") then
			mondo_pos = mr.Position
		end
	else
		const live, pos = find_live_boss("Mondo", "Mondo Chick")
		if live then
			mondo_alive = true
			mondo_pos = pos
		end
	end
	const zone = find_field_part("Mountain Top Field")
	if mondo_alive then
		mondo_was_alive = true
	elseif mondo_was_alive then
		mondo_was_alive = false
		mondo_yaw = nil
		if StateConfig["mondo_loot"] == true then
			mondo_loot_until = os.clock() + 14
			if zone then
				if State.FieldName ~= "Mountain Top Field" then
					Field.Set("Mountain Top Field", true, true)
				end
				BossLoot.Sweep(zone.Position + UP_3, 65, 14, 1.8, nil, "Mondo Chick")
				return "farm"
			end
		end
	end

	if not mondo_alive and os.clock() < mondo_loot_until and StateConfig["mondo_loot"] == true then
		if State.FieldName ~= "Mountain Top Field" then
			Field.Set("Mountain Top Field", true, true)
		end
		if State.Console then
			State.Console.Status(true, "Collecting Mondo Chick Loot")
		end
		return "farm"
	end

	if not mondo_alive and not (prep and now_t.min == 59) then
		return false
	end

	if not zone then
		return false
	end
	const bounds = CombatKite.GetFieldBounds(zone, 4)
	const mondo_spec = CombatKite.GetMobSpec("Mondo Chick")
	if State.Console then
		State.Console.Status(true, `Mondo Chick ({mode})`)
	end
	if not State.Root or not is_inside_bounds(State.Root.Position, bounds) then
		ensure_baby_love()
		if not Move(zone.Position + Vector3.new(22, 3, 0), "Mountain Top Field") then
			return false
		end
	end
	if State.FieldName ~= "Mountain Top Field" then
		Field.Set("Mountain Top Field", true, true)
	end

	maybe_use_combat_buffs("Mondo Chick")
	if mode == "Buff" then
		task.wait(0.25)
		return true
	end
	if mode == "Tag" and mondo_alive then
		mondo_tagged_hour = now_t.hour
		const tag_end = os.clock() + 25
		local angle = 0
		while os.clock() < tag_end and State.Active and not Context.Cancelled do
			const _, mp = find_live_boss("Mondo", "Mondo Chick")
			const root = State.Root
			const hum = State.Humanoid
			if not root or not hum or hum.Health <= 0 then break end
			const use_tween = StateConfig["tween_enabled"] == true
			const dt = wait_boss_step(use_tween)
			angle += dt * 0.9
			const goal = CombatKite.ComputeKiteStep(root.Position, zone.Position + UP_3, bounds, mondo_spec, angle, mp, nil, false)
			mondo_yaw = step_boss_move(hum, root, goal, dt, use_tween, resolve_boss_tween_speed(StateConfig["tween_speed"]), mondo_yaw)
		end
		return true
	end
	-- Tight 4s reactive loop slice (avoids scheduler Move() churn while staying responsive to Night/Convert)
	if mondo_alive and State.Root and State.Humanoid then
		const slice_end = os.clock() + 4.0
		local angle = os.clock() * 0.9
		while os.clock() < slice_end and State.Active and not Context.Cancelled do
			const live, mp = find_live_boss("Mondo", "Mondo Chick")
			if not live then
				break
			end
			const root = State.Root
			const hum = State.Humanoid
			if not root or not hum or hum.Health <= 0 then break end
			maybe_use_combat_buffs("Mondo Chick")
			const use_tween = StateConfig["tween_enabled"] == true
			const dt = wait_boss_step(use_tween)
			angle += dt * 0.9
			const b_tok = find_battle_token(root.Position, mp or mondo_pos, "Mountain Top Field", bounds)
			const ev_goal = b_tok or CombatKite.ComputeKiteStep(root.Position, zone.Position + UP_3, bounds, mondo_spec, angle, mp or mondo_pos, nil, false)
			mondo_yaw = step_boss_move(hum, root, ev_goal, dt, use_tween, resolve_boss_tween_speed(StateConfig["tween_speed"]), mondo_yaw)
		end
		return true
	end
	task.wait(0.25)
	return "farm"
end

const function run_snowbear(): boolean
	if StateConfig["snowbear"] ~= true or not Remotes.IsBeesmas then
		return false
	end
	const zone = find_field_part("Spider Field")
	if not zone then
		return false
	end
	local active_bear: Instance? = nil
	if type(Items.Snowbear) == "table" then
		for m in Items.Snowbear do
			if m and m.Parent then
				active_bear = m
				break
			end
		end
	end
	if not active_bear then
		snowbear_yaw = nil
		if snowbear_was_alive then
			snowbear_was_alive = false
			BossLoot.Sweep(snowbear_last_pos or (zone.Position + UP_3), 55, 10, 1.2, nil, "Snowbear")
			snowbear_last_pos = nil
		end
		const toys = if workspace then workspace:FindFirstChild("Toys") else nil
		const toy = if toys then toys:FindFirstChild("Snowbear") else nil
		const platform = if toy then toy:FindFirstChild("Platform") else nil
		if toy and platform and platform:IsA("BasePart") then
			const ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, toy)
			if ok_t and color ~= "Red" and disabled ~= true and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true)) then
				if Move(platform.Position + Vector3.new(0, 3, 0), "Snowbear") then
					task.wait(0.25)
					pcall(Remotes.Button, "Toys", false, Player, toy)
					task.wait(0.8)
					return true
				end
			end
		end
		return false
	end

	snowbear_was_alive = true
	const bounds = CombatKite.GetFieldBounds(zone, 4)
	const sb_spec = CombatKite.GetMobSpec("Snowbear")
	if State.Console then
		State.Console.Status(true, "Fighting Snowbear")
	end
	if not State.Root or not is_inside_bounds(State.Root.Position, bounds) then
		if not Move(zone.Position + Vector3.new(0, 3, 18), "Spider Field (Snowbear)") then
			return false
		end
	end
	const slice_end = os.clock() + 4.0
	local angle = os.clock() * 1.1
	while os.clock() < slice_end and active_bear.Parent and State.Active and not Context.Cancelled do
		maybe_use_combat_buffs("Snowbear")
		const root = State.Root
		const hum = State.Humanoid
		if not root or not hum or hum.Health <= 0 then break end
		const br = active_bear:FindFirstChild("HumanoidRootPart") or active_bear:FindFirstChildWhichIsA("BasePart")
		const center = if br and br:IsA("BasePart") then br.Position else zone.Position
		snowbear_last_pos = center
		const use_tween = StateConfig["tween_enabled"] == true
		const dt = wait_boss_step(use_tween)
		angle += dt * 1.1
		const b_tok = find_battle_token(root.Position, center, "Spider Field", bounds)
		const goal = b_tok or CombatKite.ComputeKiteStep(root.Position, zone.Position + UP_3, bounds, sb_spec, angle, center, nil, false)
		snowbear_yaw = step_boss_move(hum, root, goal, dt, use_tween, resolve_boss_tween_speed(StateConfig["tween_speed"]), snowbear_yaw)
	end
	return true
end

const PARTY_BUCKETS = {
	{ Name = "Party Cogmower", Key = "PartyCog" },
	{ Name = "Party Cogturret", Key = "PartyCogTurret" },
	{ Name = "Party Mechsquito", Key = "PartyMech" },
	{ Name = "Party Mega Mechsquito", Key = "PartyMegaMech" },
}

const function run_robo_party(): boolean
	if StateConfig["roboparty"] ~= true and StateConfig["roboparty_spawn"] ~= true then
		return false
	end
	if not Remotes.IsBeesmas then
		return false
	end

	if StateConfig["roboparty_spawn"] == true then
		const toys = if workspace then workspace:FindFirstChild("Toys") else nil
		const cake = if toys then toys:FindFirstChild("Robo Party Cake") else nil
		const platform = if cake then cake:FindFirstChild("Platform") else nil
		if cake and platform and platform:IsA("BasePart") then
			const ok_t, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, cake)
			if ok_t and color ~= "Red" and disabled ~= true and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true)) then
				if Move(platform.Position + Vector3.new(0, 3, 0), "Robo Party Cake") then
					task.wait(0.25)
					pcall(Remotes.Button, "Toys", false, Player, cake)
					task.wait(0.8)
					return true
				end
			end
		end
	end

	if StateConfig["roboparty"] ~= true then
		return false
	end
	const bl = StateConfig["roboparty_mobs_bl"]
	for _, spec in PARTY_BUCKETS do
		if type(bl) == "table" and bl[spec.Name] == true then
			continue
		end
		const bucket = (Items :: any)[spec.Key]
		if type(bucket) == "table" then
			for _, ent in bucket do
				const pos = if type(ent) == "table" and ent.Model and ent.Model.PrimaryPart
					then ent.Model.PrimaryPart.Position
					elseif type(ent) == "table" and ent.Position then ent.Position
					else nil
				if pos then
					roboparty_was_alive = true
					roboparty_last_pos = pos
					if State.Console then
						State.Console.Status(true, `Robo Party: {spec.Name}`)
					end
					const party_spec = CombatKite.GetMobSpec("Party")
					if not State.Root or (State.Root.Position - pos).Magnitude > 26 then
						Move(pos + Vector3.new(0, 3, party_spec.SafeStandoff), spec.Name)
					end
					maybe_use_combat_buffs("Robo Party")
					const slice_end = os.clock() + 1.5
					local angle = os.clock() * 1.2
					local pyaw: number? = if State.Root then get_root_yaw(State.Root) else nil
					while os.clock() < slice_end and State.Active and not Context.Cancelled do
						const root = State.Root
						const hum = State.Humanoid
						if not root or not hum or hum.Health <= 0 then break end
						const use_tween = StateConfig["tween_enabled"] == true
						const dt = wait_boss_step(use_tween)
						angle += dt * 1.2
						const goal = CombatKite.ComputeKiteStep(root.Position, pos + UP_3, nil, party_spec, angle, pos, nil, false)
						pyaw = step_boss_move(hum, root, goal, dt, use_tween, resolve_boss_tween_speed(StateConfig["tween_speed"]), pyaw)
					end
					return true
				end
			end
		end
	end
	if roboparty_was_alive then
		roboparty_was_alive = false
		BossLoot.Sweep(roboparty_last_pos or (if State.Root then State.Root.Position else Vector3.zero), 45, 6, 0.9, nil, "Robo Party")
		roboparty_last_pos = nil
		return true
	end
	return false
end

const function run_bug_run(): boolean
	const start_pos = if State.Root then State.Root.Position else Vector3.zero
	const bug = pick_nearest_ready_bug(start_pos)
	if not bug then
		return false
	end
	const zone = find_field_part(bug.Field)
	if not zone then
		return false
	end

	if State.Console then
		State.Console.Status(true, `Killing {bug.Label} ({bug.Field})`)
	end
	if not Move(zone.Position + UP_3, bug.Field) then
		return false
	end

	const bounds = CombatKite.GetFieldBounds(zone, 4)
	const spec = CombatKite.GetMobSpec(bug.Label)
	const deadline = os.clock() + 18
	local angle = 0
	local killed = false
	local boss_yaw: number? = if State.Root then get_root_yaw(State.Root) else nil
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Remotes.IsMobReady(bug.Spawner) then
			killed = true
			break
		end
		maybe_use_combat_buffs(bug.Label)
		const root = State.Root
		const hum = State.Humanoid
		if not root or not hum or hum.Health <= 0 then
			break
		end
		const _, mob_pos = find_field_mob(bug.Label, zone.Position)
		const use_tween = StateConfig["tween_enabled"] == true
		const dt = wait_boss_step(use_tween)
		angle += dt * 1.25
		const b_tok = find_battle_token(root.Position, mob_pos, bug.Field, bounds)
		const goal = b_tok or CombatKite.ComputeKiteStep(root.Position, zone.Position + UP_3, bounds, spec, angle, mob_pos, nil, false)
		boss_yaw = step_boss_move(hum, root, goal, dt, use_tween, resolve_boss_tween_speed(StateConfig["tween_speed"]), boss_yaw)
	end
	if State.Humanoid then
		pcall(function()
			State.Humanoid:Move(Vector3.zero, false)
		end)
	end
	if killed then
		BossLoot.Sweep(zone.Position + UP_3, 40, 6, 0.8, bounds, bug.Label)
	end
	return true
end

Manager.Add("combat", function()
	if not any_combat_enabled() then
		Manager.EnabledTasks.combat = nil
		return true
	end

	const mondo_res = run_mondo_chick()
	if mondo_res then
		return mondo_res
	end
	if run_snowbear() then
		return true
	end
	if run_robo_party() then
		return true
	end
	if run_tunnel_bear() then
		return true
	end
	if run_king_beetle() then
		return true
	end
	if run_coconut_crab() then
		return true
	end
	if run_bug_run() then
		return true
	end

	-- Stump Snail AFK training with optional Natro-style max session timer (30m backoff)
	if StateConfig["snail"] == true and os.clock() >= snail_retry_after and Remotes.IsMobReady("StumpSnail") then
		const max_mins = if type(StateConfig["snail_max_mins"]) == "number" then StateConfig["snail_max_mins"] else 0
		if max_mins > 0 then
			const now = os.clock()
			if not snail_session_start then
				snail_session_start = now
			elseif (now - snail_session_start) >= max_mins * 60 then
				snail_session_start = nil
				snail_retry_after = now + 1800
				if State.Console then
					State.Console.Status(true, `Stump Snail session cap ({max_mins}m) reached — pausing 30m`)
				end
				return true
			end
		else
			snail_session_start = nil
		end
		if State.FieldName ~= "Stump Field" then
			Field.Set("Stump Field", true, true)
		end
		maybe_use_combat_buffs("Stump Snail")
		if State.Console then
			State.Console.Status(true, "Training Stump Snail")
		end
		return "farm"
	end
	snail_session_start = nil

	return true
end)

if any_combat_enabled() then
	Manager.EnabledTasks.combat = true
end

return {
	BugRunList = BUG_RUN_LIST,
	AnyCombatEnabled = any_combat_enabled,
	CanUseCombatBuff = can_use_combat_buff,
	KingBeetleArena = KING_BEETLE_ARENA,
	KingBeetleBounds = KING_BEETLE_BOUNDS,
	KingBeetleDiamond = KING_BEETLE_DIAMOND,
	TunnelBounds = TUNNEL_BOUNDS,
	TunnelEntry = TUNNEL_ENTRY,
	BossMaxTweenSpeed = BOSS_MAX_TWEEN_SPEED,
	ResolveBossTweenSpeed = resolve_boss_tween_speed,
	PointToSegmentDistSq = point_to_segment_dist_sq,
	ChooseNextDiamondStep = choose_next_diamond_step,
	ComputeKingBeetleStep = compute_king_beetle_step,
	ComputeTunnelBearStep = compute_tunnel_bear_step,
	ComputeCoconutCrabStep = compute_coconut_crab_step,
	FindFieldMob = find_field_mob,
	FindBattleToken = find_battle_token,
	PickNearestReadyBug = pick_nearest_ready_bug,
	RunKingBeetle = run_king_beetle,
	RunTunnelBear = run_tunnel_bear,
	RunCoconutCrab = run_coconut_crab,
	RunMondoChick = run_mondo_chick,
}
