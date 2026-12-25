const Config = require("@s/core/config")
const StateConfig = Config.Values
const State = require("@s/state")
const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Player = Services.LocalPlayer
const Shops = require("@s/movement/shops")
const Move = require("@s/movement").Move
const Bees = require("@s/utils/constants/bees")

const RARITY_LABEL_MAP: { [string]: string } = {
	["Any Common"] = "Common",
	["Any Rare"] = "Rare",
	["Any Epic"] = "Epic",
	["Any Legendary"] = "Legendary",
	["Any Mythic"] = "Mythic",
}

const function GetSelectedSlot(): (number, number)
	const col = if type(StateConfig["hive_slot_col"]) == "number" then math.clamp(math.floor(StateConfig["hive_slot_col"]), 1, 5) else 1
	const row = if type(StateConfig["hive_slot_row"]) == "number" then math.clamp(math.floor(StateConfig["hive_slot_row"]), 1, 10) else 1
	return col, row
end

const function GetCell(cache: any, col: number, row: number): any
	if type(cache) ~= "table" or type(cache.Honeycomb) ~= "table" then
		return nil
	end
	const col_tbl = cache.Honeycomb[col] or cache.Honeycomb[tostring(col)]
	if type(col_tbl) ~= "table" then
		return nil
	end
	return col_tbl[row] or col_tbl[tostring(row)]
end

const function MatchesRJTarget(cell: any): boolean
	if type(cell) ~= "table" or type(cell.EL) ~= "string" then
		return false
	end
	if StateConfig["hive_rj_stop_gifted"] == true and (cell.G == true or cell.Gifted == true) then
		return true
	end
	const wanted_bees = StateConfig["hive_rj_bee_types"]
	if type(wanted_bees) == "table" and wanted_bees[cell.EL] == true then
		return true
	end
	const wanted_rarities = StateConfig["hive_rj_rarity"]
	if type(wanted_rarities) == "table" then
		const r = Bees.RarityByName[cell.EL]
		for label, on in wanted_rarities do
			if on == true and RARITY_LABEL_MAP[label] == r then
				return true
			end
		end
	end
	return false
end

const function MatchesMutationTarget(cell: any): boolean
	if type(cell) ~= "table" or type(cell.Mut) ~= "table" then
		return false
	end
	const mut_type = cell.Mut[1]
	const mut_val = cell.Mut[2]
	if type(mut_type) ~= "string" then
		return false
	end
	const allowed = StateConfig["hive_mutations_types"]
	if type(allowed) == "table" and next(allowed) and allowed[mut_type] ~= true then
		return false
	end
	const min_pct = if type(StateConfig["hive_mutations_min_val"]) == "number" then StateConfig["hive_mutations_min_val"] else 0
	return type(mut_val) ~= "number" or mut_val >= min_pct
end

const function buy_shop_item(shop_pos: Vector3, item_type: string, amount: number, buy_all: boolean): boolean
	if not Move(shop_pos, `Buy {item_type}`) then
		return false
	end
	task.wait(0.25)
	if buy_all then
		pcall(Remotes.Event.ItemPackageEvent, "Purchase", {
			Category = "Eggs",
			Type = item_type,
			Amount = math.max(1, math.floor(amount)),
		})
	else
		const chunk = if item_type == "Basic" then 1 else math.min(amount, 10)
		local left = math.max(1, math.floor(amount))
		while left > 0 and State.Active do
			const n = math.min(chunk, left)
			pcall(Remotes.Event.ItemPackageEvent, "Purchase", {
				Category = "Eggs",
				Type = item_type,
				Amount = n,
			})
			left -= n
			task.wait(0.15)
		end
	end
	return true
end

const function move_to_hive(): boolean
	const spawn_pos = if Player and Player.SpawnPos and Player.SpawnPos.Value
		then Player.SpawnPos.Value.Position
		else nil
	if not spawn_pos then
		return false
	end
	return Move(spawn_pos, "Hive")
end

const function StepGiftedBasic(cache: any): boolean
	if StateConfig["hive_gifted_basic"] ~= true then
		return false
	end
	const col, row = GetSelectedSlot()
	const cell = GetCell(cache, col, row)
	if cell and cell.EL == "Basic" and (cell.G == true or cell.Gifted == true) then
		Config.Set("hive_gifted_basic", false)
		if State.Notify then
			State.Notify("Hive", `Gifted Basic Bee hatched at ({col}, {row})!`, { Type = "success" })
		end
		return false
	end

	const eggs = if type(cache.Eggs) == "table" then cache.Eggs else {}
	const need_egg = not cell or cell.EL ~= "Basic"
	if need_egg then
		if (eggs.Basic or 0) <= 0 then
			if StateConfig["hive_buy_eggs"] == true then
				const amt = if type(StateConfig["hive_eggs_amount"]) == "number" then StateConfig["hive_eggs_amount"] else 10
				return buy_shop_item(Shops.BasicEggShop, "Basic", amt, StateConfig["hive_buy_all"] == true)
			end
			return false
		end
		if move_to_hive() then
			pcall(Remotes.Event.ConstructHiveCellFromEgg, col, row, "Basic", 1)
			task.wait(0.35)
			return true
		end
	else
		if (eggs.RoyalJelly or 0) <= 0 then
			if StateConfig["hive_buy_rj"] == true then
				const amt = if type(StateConfig["hive_rj_amount"]) == "number" then StateConfig["hive_rj_amount"] else 100
				return buy_shop_item(Shops.RoyalJellyShop, "RoyalJelly", amt, StateConfig["hive_buy_all"] == true)
			end
			return false
		end
		if move_to_hive() then
			pcall(Remotes.Event.ConstructHiveCellFromEgg, col, row, "RoyalJelly", 1)
			task.wait(0.35)
			return true
		end
	end
	return false
end

const function StepAutoRJ(cache: any): boolean
	if StateConfig["hive_rj"] ~= true then
		return false
	end
	const col, row = GetSelectedSlot()
	const cell = GetCell(cache, col, row)
	if cell and MatchesRJTarget(cell) then
		pcall(Remotes.Event.AutoJellyCancel)
		Config.Set("hive_rj", false)
		if State.Notify then
			State.Notify("Hive", `Auto RJ matched {cell.EL} at ({col}, {row})`, { Type = "success" })
		end
		return false
	end

	const eggs = if type(cache.Eggs) == "table" then cache.Eggs else {}
	if (eggs.RoyalJelly or 0) <= 0 then
		if StateConfig["hive_buy_rj"] == true then
			const amt = if type(StateConfig["hive_rj_amount"]) == "number" then StateConfig["hive_rj_amount"] else 100
			return buy_shop_item(Shops.RoyalJellyShop, "RoyalJelly", amt, StateConfig["hive_buy_all"] == true)
		end
		return false
	end
	if move_to_hive() then
		pcall(Remotes.Event.ConstructHiveCellFromEgg, col, row, "RoyalJelly", 1)
		task.wait(0.3)
		return true
	end
	return false
end

const function StepMutations(cache: any): boolean
	if StateConfig["hive_mutations"] ~= true then
		return false
	end
	const allowed_bees = StateConfig["hive_mutations_bee_types"]
	const eggs = if type(cache.Eggs) == "table" then cache.Eggs else {}
	const feed_type = if StateConfig["hive_feed_type"] == "Royal Jelly" then "RoyalJelly" else "Bitterberry"
	const feed_amt = if type(StateConfig["hive_feed_amount"]) == "number" then math.floor(StateConfig["hive_feed_amount"]) else 50

	if (eggs[feed_type] or 0) <= 0 then
		return false
	end

	-- Target either selected slot or any matching bee type in hive
	const col, row = GetSelectedSlot()
	local target_c: number?, target_r: number?, target_cell: any = col, row, GetCell(cache, col, row)
	if type(allowed_bees) == "table" and next(allowed_bees) and type(cache.Honeycomb) == "table" then
		target_c, target_r, target_cell = nil, nil, nil
		for c_idx, col_tbl in cache.Honeycomb do
			const c = tonumber(c_idx)
			if not c or type(col_tbl) ~= "table" then
				continue
			end
			for r_idx, cell in col_tbl do
				const r = tonumber(r_idx)
				if r and type(cell) == "table" and allowed_bees[cell.EL] == true and not MatchesMutationTarget(cell) then
					target_c, target_r, target_cell = c, r, cell
					break
				end
			end
			if target_c then
				break
			end
		end
	end

	if not target_c or not target_r or not target_cell or MatchesMutationTarget(target_cell) then
		Config.Set("hive_mutations", false)
		return false
	end

	if not move_to_hive() then
		return false
	end
	if StateConfig["hive_neonberry"] == true and (eggs.Neonberry or 0) > 0 and not target_cell.Rad then
		pcall(Remotes.Event.ConstructHiveCellFromEgg, target_c, target_r, "Neonberry", 1)
		task.wait(0.25)
	end
	const qty = math.min(eggs[feed_type] or 0, if feed_type == "RoyalJelly" then 1 else feed_amt)
	pcall(Remotes.Event.ConstructHiveCellFromEgg, target_c, target_r, feed_type, qty)
	task.wait(0.4)
	return true
end

const function StepLevelUpHive(cache: any): boolean
	if StateConfig["hive_lvl_up"] ~= true then
		return false
	end
	if type(cache.Honeycomb) ~= "table" then
		return false
	end

	const target_lvl = if type(StateConfig["hive_target_lvl"]) == "number"
		then math.clamp(math.floor(StateConfig["hive_target_lvl"]), 2, 25)
		else 10

	local best_c: number?, best_r: number?, lowest_lvl = nil, nil, target_lvl
	for c_idx, col_tbl in cache.Honeycomb do
		const c = tonumber(c_idx)
		if not c or type(col_tbl) ~= "table" then
			continue
		end
		for r_idx, cell in col_tbl do
			const r = tonumber(r_idx)
			if r and type(cell) == "table" and type(cell.Lvl) == "number" and cell.Lvl < lowest_lvl then
				lowest_lvl = cell.Lvl
				best_c = c
				best_r = r
			end
		end
	end

	if not best_c or not best_r then
		Config.Set("hive_lvl_up", false)
		if State.Notify then
			State.Notify("Hive", `All bees reached Level {target_lvl}!`, { Type = "success" })
		end
		return false
	end

	const eggs = if type(cache.Eggs) == "table" then cache.Eggs else {}
	const treats = eggs.Treat or 0
	const ok_b, bond_needed = pcall(Remotes.Event.GetBondToLevel, best_c, best_r, "Treat")
	const treats_needed = if ok_b and type(bond_needed) == "number" and bond_needed > 0
		then math.max(1, math.ceil(bond_needed / 10))
		else 100

	if treats < math.min(treats_needed, 100) then
		if StateConfig["hive_buy_treats"] == true then
			return buy_shop_item(Shops.TreatShop, "Treat", treats_needed, StateConfig["hive_lvl_up_buy_all"] == true)
		end
		return false
	end

	if move_to_hive() then
		const feed = math.min(treats, treats_needed)
		pcall(Remotes.Event.ConstructHiveCellFromEgg, best_c, best_r, "Treat", feed)
		task.wait(0.4)
		return true
	end
	return false
end

return {
	GetSelectedSlot = GetSelectedSlot,
	GetCell = GetCell,
	MatchesRJTarget = MatchesRJTarget,
	MatchesMutationTarget = MatchesMutationTarget,
	StepGiftedBasic = StepGiftedBasic,
	StepAutoRJ = StepAutoRJ,
	StepMutations = StepMutations,
	StepLevelUpHive = StepLevelUpHive,
}