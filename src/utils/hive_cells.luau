-- Shared accessor for Bee Swarm Simulator cache.Honeycomb cells.
-- Verified against ReplicatedStorage/HoneycombFileTools.luau & BeeStats/init.luau:
--   Columns/rows: cache.Honeycomb["x" .. col]["y" .. row]
--   Fields: Type (bee name), Lvl (number), Bond (number), Traits ({ "Gifted", "Radioactive", ... }), Mutas ({ [mutName] = val })

-- Exact cumulative total bond required per level (1..25) from BSS BeeStats/init.luau:5
const LEVEL_BOND_REQS: { number } = {
	0,
	10,
	50,
	250,
	1000,
	5000,
	20000,
	80000,
	350000,
	800000,
	2000000,
	4000000,
	8000000,
	15000000,
	30000000,
	150000000,
	600000000,
	2500000000,
	10000000000,
	25000000000,
	500000000000,
	5000000000000,
	100000000000000,
	1000000000000000,
	1e16,
}

const COL_X_KEYS: { [number]: string } = {}
const COL_STR_KEYS: { [number]: string } = {}
const X_KEY_TO_NUM: { [string]: number } = {}
for i = 1, 10 do
	const s = tostring(i)
	const xk = "x" .. s
	COL_X_KEYS[i] = xk
	COL_STR_KEYS[i] = s
	X_KEY_TO_NUM[xk] = i
	X_KEY_TO_NUM[s] = i
end

const ROW_Y_KEYS: { [number]: string } = {}
const ROW_STR_KEYS: { [number]: string } = {}
const Y_KEY_TO_NUM: { [string]: number } = {}
for i = 1, 25 do
	const s = tostring(i)
	const yk = "y" .. s
	ROW_Y_KEYS[i] = yk
	ROW_STR_KEYS[i] = s
	Y_KEY_TO_NUM[yk] = i
	Y_KEY_TO_NUM[s] = i
end

const X_PATTERN = "^x(%d+)$"
const Y_PATTERN = "^y(%d+)$"

const function parse_coord_key(raw: any, prefix: string): number?
	if type(raw) == "number" then
		return raw
	end
	if type(raw) == "string" then
		const fast = if prefix == "x" then X_KEY_TO_NUM[raw] elseif prefix == "y" then Y_KEY_TO_NUM[raw] else nil
		if fast then
			return fast
		end
		const direct = tonumber(raw)
		if direct then
			return direct
		end
		const pattern = if prefix == "x" then X_PATTERN elseif prefix == "y" then Y_PATTERN else `^{prefix}(%d+)$`
		const stripped = raw:match(pattern)
		if stripped then
			return tonumber(stripped)
		end
	end
	return nil
end

const function GetCell(cache: any, col: number, row: number): any
	if type(cache) ~= "table" or type(cache.Honeycomb) ~= "table" then
		return nil
	end
	const hc = cache.Honeycomb
	const col_tbl = hc[COL_X_KEYS[col] or `x{col}`] or hc[col] or hc[COL_STR_KEYS[col] or tostring(col)]
	if type(col_tbl) ~= "table" then
		return nil
	end
	return col_tbl[ROW_Y_KEYS[row] or `y{row}`] or col_tbl[row] or col_tbl[ROW_STR_KEYS[row] or tostring(row)]
end

const function ForEachCell(cache: any, fn: (number, number, any) -> boolean?): boolean
	if type(cache) ~= "table" or type(cache.Honeycomb) ~= "table" then
		return false
	end
	for col_key, col_tbl in cache.Honeycomb do
		const col = parse_coord_key(col_key, "x")
		if not col or type(col_tbl) ~= "table" then
			continue
		end
		for row_key, cell in col_tbl do
			const row = parse_coord_key(row_key, "y")
			if row and type(cell) == "table" then
				if fn(col, row, cell) == true then
					return true
				end
			end
		end
	end
	return false
end

const function GetBeeType(cell: any): string?
	if type(cell) ~= "table" then
		return nil
	end
	if type(cell.Type) == "string" and cell.Type ~= "" then
		return cell.Type
	end
	if type(cell.EL) == "string" and cell.EL ~= "" then
		return cell.EL
	end
	return nil
end

const function HasTrait(cell: any, trait: string): boolean
	if type(cell) ~= "table" then
		return false
	end
	if type(cell.Traits) == "table" and table.find(cell.Traits, trait) ~= nil then
		return true
	end
	if trait == "Gifted" then
		return cell.G == true or cell.Gifted == true
	elseif trait == "Radioactive" then
		return cell.Rad == true or cell.Radioactive == true
	end
	return false
end

const function GetMutations(cell: any): { [string]: number }?
	if type(cell) ~= "table" then
		return nil
	end
	if type(cell.Mutas) == "table" and next(cell.Mutas) ~= nil then
		return cell.Mutas
	end
	if type(cell.Mut) == "table" and type(cell.Mut[1]) == "string" and type(cell.Mut[2]) == "number" then
		return { [cell.Mut[1]] = cell.Mut[2] }
	end
	return nil
end

const function BondNeededForLevel(cell: any, target_lvl: number): number
	if type(cell) ~= "table" then
		return 0
	end
	const cur_lvl = if type(cell.Lvl) == "number" then math.clamp(math.floor(cell.Lvl), 1, #LEVEL_BOND_REQS) else 1
	const goal_lvl = math.clamp(math.floor(target_lvl), 1, #LEVEL_BOND_REQS)
	if cur_lvl >= goal_lvl then
		return 0
	end
	const cur_bond = if type(cell.Bond) == "number" then cell.Bond else (LEVEL_BOND_REQS[cur_lvl] or 0)
	const goal_bond = LEVEL_BOND_REQS[goal_lvl] or 0
	return math.max(0, goal_bond - cur_bond)
end

return {
	LevelBondReqs = LEVEL_BOND_REQS,
	GetCell = GetCell,
	ForEachCell = ForEachCell,
	GetBeeType = GetBeeType,
	HasTrait = HasTrait,
	GetMutations = GetMutations,
	BondNeededForLevel = BondNeededForLevel,
}