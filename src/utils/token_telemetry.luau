export type MoveMode = "WalkSpeed" | "Tween"

export type ModeStats = {
	Spawned: number,
	Attempted: number,
	AttemptedConfirmed: number,
	SweptTouched: number,
	Confirmed: number,
	LateConfirmed: number,
	Unconfirmed: number,
	Destroyed: number,
	Expired: number,
	GhostTouches: number,
	DupEvents: number,
}

type ActiveRecord = {
	Mode: MoveMode,
	Pos: Vector3?,
	End: number?,
	Attempted: boolean,
	Swept: boolean,
	TimedOut: boolean,
	FailCount: number,
	RetryAfter: number,
}

const PICKUP_RADIUS_SQ = 25.0 -- verified BSS Collectibles/init.luau: v53:Dot(v53) < 25
const MAX_SETTLED = 512
const MAX_ACTIVE = 1024

const function new_stats(): ModeStats
	return {
		Spawned = 0,
		Attempted = 0,
		AttemptedConfirmed = 0,
		SweptTouched = 0,
		Confirmed = 0,
		LateConfirmed = 0,
		Unconfirmed = 0,
		Destroyed = 0,
		Expired = 0,
		GhostTouches = 0,
		DupEvents = 0,
	}
end

local stats: { [MoveMode]: ModeStats } = {
	WalkSpeed = new_stats(),
	Tween = new_stats(),
}

local active: { [any]: ActiveRecord } = {}
local active_count = 0

local settled: { [any]: string } = {}
local settled_ring: { any } = {}
local settled_head = 1
local settled_len = 0

local totals_baseline: { [string]: number }? = nil

const function mark_settled(id: any, outcome: string)
	if settled[id] ~= nil then
		return
	end
	if settled_len >= MAX_SETTLED then
		const old_id = settled_ring[settled_head]
		if old_id ~= nil then
			settled[old_id] = nil
		end
	else
		settled_len += 1
	end
	settled_ring[settled_head] = id
	settled[id] = outcome
	settled_head = (settled_head % MAX_SETTLED) + 1
end

const function drop_active(id: any): ActiveRecord?
	const rec = active[id]
	if rec then
		active[id] = nil
		active_count = math.max(0, active_count - 1)
	end
	return rec
end

const function prune_active(now: number)
	if active_count <= MAX_ACTIVE then
		return
	end
	for id, rec in active do
		if rec.End and rec.End <= now then
			active[id] = nil
			active_count = math.max(0, active_count - 1)
			stats[rec.Mode].Expired += 1
			mark_settled(id, "Expired")
		end
		if active_count <= MAX_ACTIVE * 0.75 then
			break
		end
	end
	if active_count > MAX_ACTIVE then
		for id, rec in active do
			if not rec.Attempted then
				active[id] = nil
				active_count = math.max(0, active_count - 1)
			end
			if active_count <= MAX_ACTIVE * 0.85 then
				break
			end
		end
	end
end

const function SegmentDistSq3D(
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	px: number,
	py: number,
	pz: number
): number
	const abx, aby, abz = bx - ax, by - ay, bz - az
	const len_sq = abx * abx + aby * aby + abz * abz
	if len_sq <= 1e-8 then
		const dx, dy, dz = px - ax, py - ay, pz - az
		return dx * dx + dy * dy + dz * dz
	end
	const t = math.clamp(((px - ax) * abx + (py - ay) * aby + (pz - az) * abz) / len_sq, 0, 1)
	const cx, cy, cz = ax + abx * t, ay + aby * t, az + abz * t
	const dx, dy, dz = px - cx, py - cy, pz - cz
	return dx * dx + dy * dy + dz * dz
end

const function ensure_active(id: any, pos: Vector3?, dur: number?, mode: MoveMode): ActiveRecord?
	if id == nil or settled[id] ~= nil then
		return nil
	end
	local rec = active[id]
	if rec then
		if pos and not rec.Pos then
			rec.Pos = pos
		end
		if dur and not rec.End then
			rec.End = os.clock() + dur
		end
		return rec
	end
	const now = os.clock()
	prune_active(now)
	rec = {
		Mode = mode,
		Pos = pos,
		End = if dur then now + dur else nil,
		Attempted = false,
		Swept = false,
		TimedOut = false,
		FailCount = 0,
		RetryAfter = 0,
	}
	active[id] = rec
	active_count += 1
	return rec
end

const function RecordSpawn(id: any, pos: Vector3?, dur: number?, mode: MoveMode)
	if id == nil or settled[id] ~= nil or active[id] ~= nil then
		return
	end
	const rec = ensure_active(id, pos, dur, mode)
	if rec then
		stats[rec.Mode].Spawned += 1
	end
end

const function RecordAttempt(id: any, pos: Vector3?, mode: MoveMode)
	const rec = ensure_active(id, pos, nil, mode)
	if not rec then
		return
	end
	if not rec.Attempted then
		-- Lock mode on first engagement so every later counter updates the same bucket
		if not rec.Swept and not rec.TimedOut then
			rec.Mode = mode
		end
		rec.Attempted = true
		stats[rec.Mode].Attempted += 1
	end
end

const function RecordSweep(
	id: any,
	pos: Vector3?,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	mode: MoveMode
): boolean
	const rec = ensure_active(id, pos, nil, mode)
	if not rec or rec.Swept then
		return false
	end
	const tpos = pos or rec.Pos
	if not tpos then
		return false
	end
	if SegmentDistSq3D(ax, ay, az, bx, by, bz, tpos.X, tpos.Y, tpos.Z) < PICKUP_RADIUS_SQ then
		if not rec.Attempted and not rec.TimedOut then
			rec.Mode = mode
		end
		rec.Swept = true
		stats[rec.Mode].SweptTouched += 1
		return true
	end
	return false
end

const function RecordTimeout(id: any, mode: MoveMode, backoff_sec: number?): number
	const rec = ensure_active(id, nil, nil, mode)
	if not rec then
		return 2
	end
	if not rec.TimedOut then
		rec.TimedOut = true
		stats[rec.Mode].Unconfirmed += 1
	end
	rec.FailCount += 1
	rec.RetryAfter = os.clock() + (backoff_sec or 0.35)
	return rec.FailCount
end

const function CanTarget(id: any, now: number?): boolean
	if id == nil or settled[id] ~= nil then
		return false
	end
	const rec = active[id]
	if rec and rec.RetryAfter > (now or os.clock()) then
		return false
	end
	return true
end

const function RecordCollect(id: any, fallback_mode: MoveMode?): boolean
	if id == nil then
		return false
	end
	if settled[id] ~= nil then
		const m: MoveMode = fallback_mode or "WalkSpeed"
		stats[m].DupEvents += 1
		return false
	end
	const rec = drop_active(id)
	const mode: MoveMode = if rec then rec.Mode else (fallback_mode or "WalkSpeed")
	const b = stats[mode]
	if rec and rec.TimedOut then
		b.Unconfirmed = math.max(0, b.Unconfirmed - 1)
		b.LateConfirmed += 1
	end
	b.Confirmed += 1
	if rec and rec.Attempted then
		b.AttemptedConfirmed += 1
	end
	mark_settled(id, "Collected")
	return true
end

const function RecordDestroy(id: any, fallback_mode: MoveMode?): boolean
	if id == nil then
		return false
	end
	if settled[id] ~= nil then
		const m: MoveMode = fallback_mode or "WalkSpeed"
		stats[m].DupEvents += 1
		return false
	end
	const rec = drop_active(id)
	if rec then
		const b = stats[rec.Mode]
		if rec.TimedOut then
			b.Unconfirmed = math.max(0, b.Unconfirmed - 1)
		end
		b.Destroyed += 1
		if rec.Swept then
			b.GhostTouches += 1
		end
	end
	mark_settled(id, "Destroyed")
	return true
end

const function RecordExpire(id: any): boolean
	if id == nil or settled[id] ~= nil then
		return false
	end
	const rec = drop_active(id)
	if rec then
		const b = stats[rec.Mode]
		if rec.TimedOut then
			b.Unconfirmed = math.max(0, b.Unconfirmed - 1)
		end
		b.Expired += 1
		if rec.Swept then
			b.GhostTouches += 1
		end
	end
	mark_settled(id, "Expired")
	return true
end

const function SyncTotalsBaseline(cache: any)
	if type(cache) ~= "table" or type(cache.Totals) ~= "table" or type(cache.Totals.Collectibles) ~= "table" then
		return
	end
	const snap: { [string]: number } = {}
	for k, v in cache.Totals.Collectibles do
		if type(v) == "number" then
			snap[tostring(k)] = v
		end
	end
	totals_baseline = snap
end

const function GetTotalsDelta(cache: any): number?
	if not totals_baseline then
		return nil
	end
	if type(cache) ~= "table" or type(cache.Totals) ~= "table" or type(cache.Totals.Collectibles) ~= "table" then
		return nil
	end
	local delta = 0
	for k, v in cache.Totals.Collectibles do
		if type(v) == "number" then
			const prev = totals_baseline[tostring(k)] or 0
			if v > prev then
				delta += v - prev
			end
		end
	end
	return delta
end

const function clone_stats(s: ModeStats): ModeStats
	return {
		Spawned = s.Spawned,
		Attempted = s.Attempted,
		AttemptedConfirmed = s.AttemptedConfirmed,
		SweptTouched = s.SweptTouched,
		Confirmed = s.Confirmed,
		LateConfirmed = s.LateConfirmed,
		Unconfirmed = s.Unconfirmed,
		Destroyed = s.Destroyed,
		Expired = s.Expired,
		GhostTouches = s.GhostTouches,
		DupEvents = s.DupEvents,
	}
end

const function GetSnapshot()
	return {
		WalkSpeed = clone_stats(stats.WalkSpeed),
		Tween = clone_stats(stats.Tween),
		FalseReports = 0,
		ActiveTracked = active_count,
	}
end

const function format_mode(label: string, s: ModeStats): string
	const conf_pct = if s.Attempted > 0 then math.floor((s.AttemptedConfirmed / s.Attempted) * 1000 + 0.5) / 10 else 0
	const touch_ghost = if s.SweptTouched > 0 then math.floor((s.GhostTouches / s.SweptTouched) * 1000 + 0.5) / 10 else 0
	const unconf_pct = if s.Attempted > 0 then math.floor((s.Unconfirmed / s.Attempted) * 1000 + 0.5) / 10 else 0
	return `{label} conf={s.AttemptedConfirmed}/{s.Attempted} ({conf_pct}%) tot={s.Confirmed} touch={s.SweptTouched} ghost={s.GhostTouches} ({touch_ghost}%) unconf={s.Unconfirmed} ({unconf_pct}%) late={s.LateConfirmed} exp={s.Expired} dest={s.Destroyed} dup={s.DupEvents}`
end

const function FormatSummary(cache: any?): string
	const delta = if cache then GetTotalsDelta(cache) else nil
	const tail = if delta ~= nil then ` | Totals.Collectibles d=+{delta}` else ""
	return `{format_mode("WS", stats.WalkSpeed)} | {format_mode("TW", stats.Tween)} | false=0%{tail}`
end

const function Reset(cache: any?)
	stats.WalkSpeed = new_stats()
	stats.Tween = new_stats()
	table.clear(active)
	active_count = 0
	table.clear(settled)
	table.clear(settled_ring)
	settled_head = 1
	settled_len = 0
	totals_baseline = nil
	if cache then
		SyncTotalsBaseline(cache)
	end
end

return {
	PICKUP_RADIUS_SQ = PICKUP_RADIUS_SQ,
	SegmentDistSq3D = SegmentDistSq3D,
	RecordSpawn = RecordSpawn,
	RecordAttempt = RecordAttempt,
	RecordSweep = RecordSweep,
	RecordTimeout = RecordTimeout,
	CanTarget = CanTarget,
	RecordCollect = RecordCollect,
	RecordDestroy = RecordDestroy,
	RecordExpire = RecordExpire,
	SyncTotalsBaseline = SyncTotalsBaseline,
	GetTotalsDelta = GetTotalsDelta,
	GetSnapshot = GetSnapshot,
	FormatSummary = FormatSummary,
	Reset = Reset,
}
