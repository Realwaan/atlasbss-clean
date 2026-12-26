-- Clean-room deterministic gather pattern generator inspired by Natro Macro shapes
-- Anchors strictly to State.Sprinkler or field center; clamps inside field bounds (zero vision/OCR)

export type PatternName = "Random" | "CornerXSnake" | "Diamonds" | "Figure8" | "Stationary"

-- Normalized [-1, 1] unit waypoints for each pattern
const UNIT_PATTERNS: { read [string]: { { number } } } = {
	CornerXSnake = {
		{ -0.8, -0.8 },
		{ 0.8, -0.8 },
		{ 0.8, -0.25 },
		{ -0.8, -0.25 },
		{ -0.8, 0.3 },
		{ 0.8, 0.3 },
		{ 0.8, 0.8 },
		{ -0.8, 0.8 },
		{ 0.0, 0.0 }, -- diagonal center sweep
	},
	Diamonds = {
		{ 0.0, -0.85 },
		{ -0.85, 0.0 },
		{ 0.0, 0.85 },
		{ 0.85, 0.0 },
		{ 0.0, -0.45 },
		{ -0.45, 0.0 },
		{ 0.0, 0.45 },
		{ 0.45, 0.0 },
	},
	Figure8 = {
		{ 0.0, 0.0 },
		{ 0.45, -0.55 },
		{ 0.8, -0.1 },
		{ 0.45, 0.55 },
		{ 0.0, 0.0 },
		{ -0.45, -0.55 },
		{ -0.8, -0.1 },
		{ -0.45, 0.55 },
	},
	Stationary = {
		{ 0.0, 0.0 },
	},
}

local indices: { [string]: number } = {}

const function GetNextPoint(
	pattern_name: string?,
	field_pos: Vector3,
	field_size: Vector3,
	anchor: Vector3?
): Vector3?
	if type(pattern_name) ~= "string" then
		return nil
	end
	const pts = UNIT_PATTERNS[pattern_name]
	if not pts or #pts == 0 then
		return nil
	end

	const idx = ((indices[pattern_name] or 0) % #pts) + 1
	indices[pattern_name] = idx
	const uv = pts[idx]

	const half_x = math.max(6, field_size.X * 0.42)
	const half_z = math.max(6, field_size.Z * 0.42)
	const base_x = if anchor then anchor.X else field_pos.X
	const base_z = if anchor then anchor.Z else field_pos.Z

	const tx = math.clamp(base_x + uv[1] * half_x, field_pos.X - half_x, field_pos.X + half_x)
	const tz = math.clamp(base_z + uv[2] * half_z, field_pos.Z - half_z, field_pos.Z + half_z)
	return Vector3.new(tx, field_pos.Y, tz)
end

const function Reset(pattern_name: string?)
	if pattern_name then
		indices[pattern_name] = nil
	else
		table.clear(indices)
	end
end

return {
	UNIT_PATTERNS = UNIT_PATTERNS,
	GetNextPoint = GetNextPoint,
	Reset = Reset,
}
