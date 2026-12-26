export type TokenProfile = "Auto" | "Blue" | "Red" | "White"

const PROFILE_WEIGHTS: { read [string]: { read [string]: number } } = {
	Blue = {
		["TokenLink"] = 1.6,
		["Focus"] = 1.35,
		["Baby Love"] = 1.4,
		["Melody"] = 1.25,
		["Blue Boost"] = 1.45,
		["Red Boost"] = 0.85,
		["Precision"] = 0.9,
		["Flame Fuel"] = 0.7,
		["Dark Heat"] = 0.8,
	},
	Red = {
		["TokenLink"] = 1.6,
		["Focus"] = 1.35,
		["Baby Love"] = 1.4,
		["Melody"] = 1.25,
		["Precision"] = 1.5,
		["Flame Fuel"] = 1.45,
		["Red Boost"] = 1.4,
		["Dark Heat"] = 1.35,
		["Blue Boost"] = 0.85,
	},
	White = {
		["TokenLink"] = 1.6,
		["Focus"] = 1.4,
		["Baby Love"] = 1.45,
		["Melody"] = 1.4,
		["Precision"] = 1.25,
		["Red Boost"] = 1.0,
		["Blue Boost"] = 1.0,
		["Flame Fuel"] = 0.95,
		["Dark Heat"] = 0.95,
	},
	Auto = {
		["TokenLink"] = 1.5,
		["Focus"] = 1.25,
		["Baby Love"] = 1.35,
		["Melody"] = 1.2,
		["Precision"] = 1.2,
		["Flame Fuel"] = 1.15,
		["Red Boost"] = 1.1,
		["Blue Boost"] = 1.1,
		["Dark Heat"] = 1.1,
	},
}

const CLUSTER_RADIUS_SQ = 18 * 18 -- 18 studs neighbor lookahead
const MIN_REACH_SLACK = 0.25

const function GetWeight(profile: string?, token_name: string?, is_priority: boolean?): number
	if is_priority then
		return 1.65
	end
	const prof = if type(profile) == "string" and PROFILE_WEIGHTS[profile] then PROFILE_WEIGHTS[profile] else PROFILE_WEIGHTS.Auto
	if token_name and prof[token_name] then
		return prof[token_name]
	end
	return 1.0
end

const function IsReachable(dist_sq: number, rem_sec: number?, speed: number): boolean
	if rem_sec == nil or rem_sec == math.huge then
		return true
	end
	const spd = math.max(speed, 16)
	const eta = math.sqrt(math.max(dist_sq, 0)) / spd
	return (eta + MIN_REACH_SLACK) <= rem_sec
end

const function ScoreCandidate(
	dist_sq: number,
	rem_sec: number?,
	speed: number,
	weight: number,
	cluster_count: number?
): number
	const spd = math.max(speed, 16)
	const eta = math.sqrt(math.max(dist_sq, 0)) / spd
	local urgency = 1.0
	if rem_sec ~= nil and rem_sec ~= math.huge then
		if rem_sec <= 2.5 then
			urgency = 1.85
		elseif rem_sec <= 4.0 then
			urgency = 1.25
		end
	end
	const cluster_bonus = 1.0 + 0.22 * math.clamp(cluster_count or 0, 0, 4)
	return (weight * urgency * cluster_bonus) / (eta + 0.15)
end

-- Returns effective score cost (lower is better, negative of ScoreCandidate) to slot cleanly into scanners
const function CountCluster(pos: Vector3, bucket: any, self_id: any, max_check: number?): number
	if type(bucket) ~= "table" then
		return 0
	end
	const px, pz = pos.X, pos.Z
	const cap = max_check or 16
	local checked = 0
	local count = 0
	for id, val in bucket do
		if id == self_id then
			continue
		end
		checked += 1
		if checked > cap then
			break
		end
		const op: any = if type(val) == "table" and val.Pos then val.Pos else val
		if op and op.X and op.Z then
			const dx, dz = op.X - px, op.Z - pz
			if (dx * dx + dz * dz) <= CLUSTER_RADIUS_SQ then
				count += 1
			end
		end
	end
	return count
end

return {
	CLUSTER_RADIUS_SQ = CLUSTER_RADIUS_SQ,
	GetWeight = GetWeight,
	IsReachable = IsReachable,
	ScoreCandidate = ScoreCandidate,
	CountCluster = CountCluster,
}
