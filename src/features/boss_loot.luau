const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values
const Services = require("@s/services")
const Tween = require("@s/movement/tween")
const TweenTo = Tween.TweenTo
const HoldAt = Tween.HoldAt
const WalkTo = require("@s/movement/walk").WalkTo

export type LootBounds = {
	read MinX: number,
	read MaxX: number,
	read MinZ: number,
	read MaxZ: number,
	read MinY: number,
	read MaxY: number,
}

const MAX_TOKEN_ATTEMPTS = 2
const CONFIRM_TIMEOUT = 0.32
const QUIET_EXIT_SEC = 2.0
const DEFAULT_MAX_DY = 12

const function in_bounds(pos: Vector3, center: Vector3, radius_sq: number, bounds: LootBounds?): boolean
	if bounds then
		if
			pos.X < bounds.MinX
			or pos.X > bounds.MaxX
			or pos.Z < bounds.MinZ
			or pos.Z > bounds.MaxZ
			or pos.Y < bounds.MinY
			or pos.Y > bounds.MaxY
		then
			return false
		end
	elseif math.abs(pos.Y - center.Y) > DEFAULT_MAX_DY then
		return false
	end

	const dx = pos.X - center.X
	const dz = pos.Z - center.Z
	return (dx * dx + dz * dz) <= radius_sq
end

const function resolve_stand_y(tok_y: number, center_y: number, bounds: LootBounds?): number
	const floor_y = if bounds then bounds.MinY + 2 else (center_y - 3)
	if math.abs(tok_y - center_y) <= 10 then
		return math.min(math.max(tok_y, floor_y + 2.5), tok_y + 2.5)
	end
	return center_y
end

const function wait_for_pickup(is_done: () -> boolean, timeout_sec: number)
	const rs = Services.RunService
	const hb = if rs then rs.Heartbeat else nil
	const deadline = os.clock() + timeout_sec
	while os.clock() < deadline and not is_done() do
		if hb then
			hb:Wait()
		else
			task.wait(0.05)
		end
	end
end

const function Sweep(
	center: Vector3,
	radius: number,
	max_sec: number,
	settle_sec: number?,
	bounds: LootBounds?,
	label: string?
): number
	const collectibles = if workspace then workspace:FindFirstChild("Collectibles") else nil
	if not collectibles or not State.Root or not State.Humanoid then
		return 0
	end

	if label and State.Console then
		State.Console.Status(true, `Collecting {label} Loot`)
	end

	-- Allow server LootCondensed / Line / FieldScatter waves to spawn before sweeping
	const settle_end = os.clock() + (settle_sec or 1.2)
	while os.clock() < settle_end and State.Active and not Context.Cancelled do
		task.wait(0.1)
	end

	const radius_sq = radius * radius
	const deadline = os.clock() + math.max(max_sec, 1)
	const attempts: { [Instance]: number } = {}
	local collected = 0
	local empty_since: number? = nil

	while os.clock() < deadline and State.Active and not Context.Cancelled do
		const root = State.Root
		const humanoid = State.Humanoid
		if not root or not humanoid or humanoid.Health <= 0 then
			break
		end

		const rpos = root.Position
		const rx, rz = rpos.X, rpos.Z
		local best_tok: BasePart? = nil
		local best_pos: Vector3? = nil
		local best_dist_sq = math.huge

		for _, tok in collectibles:GetChildren() do
			if tok:IsA("BasePart") and tok.Transparency < 0.9 then
				if (attempts[tok] or 0) >= MAX_TOKEN_ATTEMPTS then
					continue
				end
				const pos = tok.Position
				if not in_bounds(pos, center, radius_sq, bounds) then
					continue
				end
				const dx = pos.X - rx
				const dz = pos.Z - rz
				const d_sq = dx * dx + dz * dz
				if d_sq < best_dist_sq then
					best_dist_sq = d_sq
					best_tok = tok
					best_pos = pos
				end
			end
		end

		if not best_tok or not best_pos then
			const now = os.clock()
			if not empty_since then
				empty_since = now
			elseif (now - empty_since) >= QUIET_EXIT_SEC then
				break
			end
			task.wait(0.15)
			continue
		end

		empty_since = nil
		const target_tok = best_tok
		const target_pos = best_pos
		attempts[target_tok] = (attempts[target_tok] or 0) + 1

		const target_y = resolve_stand_y(target_pos.Y, center.Y, bounds)
		const goal = Vector3.new(target_pos.X, target_y, target_pos.Z)
		const tok_done = function(): boolean
			return not State.Active
				or Context.Cancelled == true
				or target_tok.Parent == nil
				or target_tok.Transparency >= 0.9
		end

		if StateConfig["tween_enabled"] == true then
			if TweenTo(goal, StateConfig["tween_speed"], false, false, tok_done) then
				HoldAt(goal, CONFIRM_TIMEOUT, tok_done, false, target_pos)
			end
		else
			WalkTo(humanoid, root, goal, 2.5, false, nil, nil, false, true)
			if not tok_done() then
				wait_for_pickup(tok_done, CONFIRM_TIMEOUT)
			end
		end

		if target_tok.Parent == nil or target_tok.Transparency >= 0.9 then
			collected += 1
		end
	end

	return collected
end

return {
	Sweep = Sweep,
	ResolveStandY = resolve_stand_y,
	InBounds = in_bounds,
}
