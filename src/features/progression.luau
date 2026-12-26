const Config = require("@s/core/config")
const StateConfig = Config.Values
const GetUpdateEvent = Config.GetUpdateEvent
const State = require("@s/state")
const Remotes = require("@s/remotes")
const Services = require("@s/services")
const HttpService = Services.HttpService
const Player = Services.LocalPlayer
const Shops = require("@s/movement/shops")
const Move = require("@s/movement").Move
const FormatNum = require("@s/utils/format").FormatNum

export type ProgStep = {
	Name: string,
	Shop: string,
	Category: string,
	Honey: number,
	Amount: number?,
	TargetSlots: number?,
	Materials: { [string]: number }?,
}

-- Default Blue Hive progression milestones (Categories & Shops verified against live BSS ItemPackages + shops.luau)
const DEFAULT_BLUE_ROUTE: { ProgStep } = {
	{ Name = "Porcelain Dipper", Shop = "Mountaintop", Category = "Collector", Honey = 150_000_000 },
	{ Name = "Porcelain Port-O-Hive", Shop = "Mountaintop", Category = "Accessory", Honey = 250_000_000 },
	{ Name = "Honeycomb Belt", Shop = "BadgeBearersGuild", Category = "Accessory", Honey = 75_000_000, Materials = { Enzymes = 50, Glue = 50, Oil = 25 } },
	{ Name = "Cobalt Guard", Shop = "BlueHQ", Category = "Accessory", Honey = 200_000_000, Materials = { BlueExtract = 100, Stinger = 100, Enzymes = 50, Glitter = 25 } },
	{ Name = "Crimson Guard", Shop = "RedHQ", Category = "Accessory", Honey = 200_000_000, Materials = { RedExtract = 100, Stinger = 100, Oil = 50, Glitter = 25 } },
	{ Name = "Bubble Mask", Shop = "BlueHQ", Category = "Accessory", Honey = 100_000_000, Materials = { Blueberry = 500, BlueExtract = 25, Glitter = 15, Oil = 15 } },
	{ Name = "Petal Wand", Shop = "Petal Shop", Category = "Collector", Honey = 1_500_000_000, Materials = { SpiritPetal = 1, StarJelly = 10, Glitter = 25, Enzymes = 75 } },
	{ Name = "Diamond Mask", Shop = "DiamondMaskShop", Category = "Accessory", Honey = 5_000_000_000, Materials = { BlueExtract = 250, Oil = 150, Glitter = 100, Diamond = 5 } },
	{ Name = "Coconut Canister", Shop = "CoconutShop", Category = "Accessory", Honey = 25_000_000_000, Materials = { TropicalDrink = 150, Coconut = 250, RedExtract = 150, BlueExtract = 150, RefreshingVial = 2 } },
	{ Name = "Coconut Clogs", Shop = "CoconutShop", Category = "Accessory", Honey = 10_000_000_000, Materials = { Coconut = 150, TropicalDrink = 50, Glue = 100, Oil = 100 } },
	{ Name = "Gummy Boots", Shop = "GummyBearShop", Category = "Accessory", Honey = 100_000_000_000, Materials = { Glue = 999, Glitter = 250, RedExtract = 250, BlueExtract = 250 } },
	{ Name = "Tide Popper", Shop = "BlueHQ", Category = "Collector", Honey = 2_500_000_000_000, Materials = { BlueExtract = 1500, Stinger = 150, TropicalDrink = 150, SwirledWax = 75, SuperSmoothie = 50 } },
}

const SHOP_ALIASES: { [string]: string } = {
	AceShop = "BadgeBearersGuild",
	["Ace Shop"] = "BadgeBearersGuild",
	MountainTop = "Mountaintop",
	["Mountain Top"] = "Mountaintop",
	["Blue HQ"] = "BlueHQ",
	["Red HQ"] = "RedHQ",
}

const EQUIPPABLE_CATEGORIES: { [string]: boolean } = {
	Accessory = true,
	Backpack = true,
	Collector = true,
	Parachute = true,
}

const RETRY_BACKOFF = 60
const EMPTY_TABLE: { [any]: any } = {}
local active_route: { ProgStep } = table.clone(DEFAULT_BLUE_ROUTE)
local failed_until: { [string]: number } = {}

const function get_item_packages(): any
	const rs = Services.ReplicatedStorage
	if not rs then
		return nil
	end
	const obj = if type(rs.FindFirstChild) == "function"
		then rs:FindFirstChild("ItemPackages")
		else (rs :: any).ItemPackages
	if not obj then
		return nil
	end
	if type(obj) == "table" and type(obj.PlayerHas) == "function" then
		return obj
	end
	const ok, mod = pcall(require, obj)
	return if ok and type(mod) == "table" then mod else nil
end

const function make_pack(step: ProgStep): { [string]: any }
	const pack: { [string]: any } = {
		Category = step.Category,
		Type = step.Name,
	}
	if step.Category == "Eggs" or step.Category == "HiveSlot" then
		pack.Amount = step.Amount or 1
	end
	return pack
end

const function resolve_shop_pos(shop_name: string?): Vector3
	if type(shop_name) == "string" then
		const direct = (Shops :: any)[shop_name]
		if direct then
			return direct
		end
		const alias = SHOP_ALIASES[shop_name]
		if alias and (Shops :: any)[alias] then
			return (Shops :: any)[alias]
		end
	end
	return Shops.Mountaintop
end

const function count_hive_slots(cache: any): number
	if type(cache) ~= "table" then
		return 25
	end
	if type(cache.UnlockedCells) == "number" and cache.UnlockedCells > 0 then
		return cache.UnlockedCells
	end
	if type(cache.Honeycomb) ~= "table" then
		return 25
	end
	local n = 0
	for _, col in cache.Honeycomb do
		if type(col) == "table" then
			for _ in col do
				n += 1
			end
		end
	end
	return if n > 0 then n else 25
end

const function list_contains(tbl: any, name: string): boolean
	if type(tbl) ~= "table" then
		return false
	end
	if tbl[name] == true then
		return true
	end
	for _, v in ipairs(tbl) do
		if v == name then
			return true
		end
	end
	return false
end

const function has_owned(cache: any, step: ProgStep, ip_override: any?): boolean
	if type(cache) ~= "table" then
		return false
	end
	if step.Category == "HiveSlot" then
		const target_slots = step.TargetSlots or 50
		return count_hive_slots(cache) >= target_slots
	end

	const ip = if ip_override ~= nil then ip_override else get_item_packages()
	const pack = make_pack(step)
	if ip and type(ip.PlayerHas) == "function" then
		const ok, owned = pcall(ip.PlayerHas, pack, cache)
		if ok and owned == true then
			return true
		end
		if step.Category == "Accessory" and step.Name == "Porcelain Port-O-Hive" then
			const ok_b, owned_b = pcall(ip.PlayerHas, { Category = "Backpack", Type = step.Name }, cache)
			if ok_b and owned_b == true then
				return true
			end
		end
	end

	return list_contains(cache.Accessories, step.Name)
		or list_contains(cache.OwnedAccessories, step.Name)
		or list_contains(cache.Backpacks, step.Name)
		or list_contains(cache.Collectors, step.Name)
		or list_contains(cache.OwnedCollectors, step.Name)
end

const function append_cost_missing(cost: any, honey: number, eggs: any, missing: { string }): boolean
	if type(cost) ~= "table" then
		return false
	end
	if type(cost.Category) == "string" then
		if cost.Category == "Honey" and type(cost.Amount) == "number" then
			if honey < cost.Amount then
				table.insert(missing, `Honey: {FormatNum(cost.Amount - honey)}`)
			end
			return true
		elseif cost.Category == "Eggs" and type(cost.Type) == "string" and type(cost.Amount) == "number" then
			const have = eggs[cost.Type] or 0
			if have < cost.Amount then
				table.insert(missing, `{cost.Type}: {have}/{cost.Amount}`)
			end
			return true
		end
		return false
	end

	local parsed_any = false
	for _, entry in ipairs(cost) do
		if append_cost_missing(entry, honey, eggs, missing) then
			parsed_any = true
		end
	end
	return parsed_any
end

const function check_prerequisites(cache: any, step: ProgStep, ip: any): string?
	if not ip then
		return nil
	end
	const pack = make_pack(step)
	if type(ip.CanPurchase) == "function" then
		const ok, can = pcall(ip.CanPurchase, pack, cache)
		if ok and can == false then
			return "Prerequisite unmet"
		end
	end
	if type(ip.CheckRequirements) == "function" then
		const ok, req_ok = pcall(ip.CheckRequirements, pack, cache)
		if ok and req_ok == false then
			return "Requirements unmet"
		end
	end
	if type(ip.PurchaseRequirements) == "function" then
		const ok, req_text = pcall(ip.PurchaseRequirements, pack, cache)
		if ok and type(req_text) == "string" and req_text ~= "" then
			return req_text
		end
	end
	return nil
end

const function EvaluateNextStep(cache: any): (ProgStep?, { string }, number)
	const slots = count_hive_slots(cache)
	const next_slot = math.min(50, slots + 1)
	const honey = if Player and Player.CoreStats and Player.CoreStats.Honey then Player.CoreStats.Honey.Value else 0
	const eggs = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else EMPTY_TABLE
	const ip = get_item_packages()

	for _, step in active_route do
		if has_owned(cache, step, ip) then
			continue
		end

		const missing: { string } = {}
		local used_live_cost = false
		if ip and type(ip.GetCost) == "function" then
			const ok, live_cost = pcall(ip.GetCost, make_pack(step), cache)
			if ok and live_cost ~= nil then
				used_live_cost = append_cost_missing(live_cost, honey, eggs, missing)
			end
		end

		if not used_live_cost then
			if honey < step.Honey then
				table.insert(missing, `Honey: {FormatNum(step.Honey - honey)}`)
			end
			if type(step.Materials) == "table" then
				for mat, need in step.Materials do
					const have = eggs[mat] or 0
					if have < need then
						table.insert(missing, `{mat}: {have}/{need}`)
					end
				end
			end
		end

		const prereq = check_prerequisites(cache, step, ip)
		if prereq then
			table.insert(missing, prereq)
		end

		return step, missing, next_slot
	end
	return nil, {}, next_slot
end

const function update_labels(step: ProgStep?, missing: { string }, next_slot: number, extra_note: string?)
	const upd_slot = GetUpdateEvent("prog_next_slot")
	const upd_item = GetUpdateEvent("prog_next_item")
	const upd_reqs = GetUpdateEvent("prog_reqs")
	if upd_slot then
		upd_slot(`Next hive slot: {next_slot}`)
	end
	if upd_item then
		upd_item(`Next item: {if step then step.Name else "Complete!"}`)
	end
	if upd_reqs then
		const req_txt = if extra_note
			then extra_note
			elseif not step then "All steps owned"
			elseif #missing == 0 then "Ready to purchase!"
			else table.concat(missing, ", ")
		upd_reqs(`Requirements: {req_txt}`)
	end
end

const function RefreshLabels(cache: any)
	const step, missing, next_slot = EvaluateNextStep(cache)
	update_labels(step, missing, next_slot)
end

const function ClearBackoff()
	table.clear(failed_until)
end

const function ImportRoute(raw: string): (boolean, string)
	if type(raw) ~= "string" or raw == "" then
		return false, "Empty route JSON"
	end
	const ok, parsed = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(parsed) ~= "table" or #parsed == 0 then
		return false, "Invalid route JSON array"
	end
	const validated: { ProgStep } = {}
	for _, entry in parsed do
		if type(entry) ~= "table" or type(entry.Name) ~= "string" or type(entry.Honey) ~= "number" then
			return false, "Each route step needs string Name and number Honey"
		end
		table.insert(validated, {
			Name = entry.Name,
			Shop = if type(entry.Shop) == "string" then entry.Shop else "Mountaintop",
			Category = if type(entry.Category) == "string" then entry.Category else "Accessory",
			Honey = entry.Honey,
			Amount = if type(entry.Amount) == "number" then entry.Amount else nil,
			TargetSlots = if type(entry.TargetSlots) == "number" then entry.TargetSlots else nil,
			Materials = if type(entry.Materials) == "table" then entry.Materials else nil,
		})
	end
	active_route = validated
	ClearBackoff()
	return true, `Loaded {#validated} progression step(s)`
end

const function ExportRoute(): string
	const ok, encoded = pcall(HttpService.JSONEncode, HttpService, active_route)
	return if ok and type(encoded) == "string" then encoded else "[]"
end

const function ResetRoute()
	active_route = table.clone(DEFAULT_BLUE_ROUTE)
	ClearBackoff()
end

const function TryStepProgression(cache: any): boolean
	if StateConfig["prog"] ~= true then
		return false
	end
	const step, missing, next_slot = EvaluateNextStep(cache)
	if not step or #missing > 0 then
		update_labels(step, missing, next_slot)
		return false
	end

	const now = os.clock()
	const retry_at = failed_until[step.Name]
	if retry_at and retry_at > now then
		update_labels(step, missing, next_slot, `Purchase backoff ({math.ceil(retry_at - now)}s)`)
		return false
	end

	update_labels(step, missing, next_slot)
	const shop_pos = resolve_shop_pos(step.Shop)
	if State.Console then
		State.Console.Status(true, `Auto Progression: Buying {step.Name}`)
	end
	if not Move(shop_pos, step.Name) then
		failed_until[step.Name] = os.clock() + 15
		return false
	end

	task.wait(0.25)
	const pack = make_pack(step)
	const ok_buy, buy_res = pcall(Remotes.Event.ItemPackageEvent, "Purchase", pack)
	task.wait(0.6)

	const ok_ref, refreshed = pcall(Remotes.Cache)
	const post_cache = if ok_ref and type(refreshed) == "table" then refreshed else cache
	const confirmed = (ok_buy and buy_res == true) or has_owned(post_cache, step)

	if confirmed then
		failed_until[step.Name] = nil
		if EQUIPPABLE_CATEGORIES[step.Category] then
			pcall(Remotes.Event.ItemPackageEvent, "Equip", pack)
			task.wait(0.25)
		end
		if State.Console then
			State.Console.Log(`Auto Progression: Purchased {step.Name}`)
		end
		RefreshLabels(post_cache)
		return true
	end

	failed_until[step.Name] = os.clock() + RETRY_BACKOFF
	if State.Console then
		State.Console.Warn(`Auto Progression: Purchase rejected for {step.Name}; backing off {RETRY_BACKOFF}s`)
	end
	update_labels(step, missing, next_slot, `Purchase rejected (retry in {RETRY_BACKOFF}s)`)
	return false
end

return {
	DefaultBlueRoute = DEFAULT_BLUE_ROUTE,
	HasOwned = has_owned,
	ResolveShopPos = resolve_shop_pos,
	EvaluateNextStep = EvaluateNextStep,
	RefreshLabels = RefreshLabels,
	ClearBackoff = ClearBackoff,
	ImportRoute = ImportRoute,
	ExportRoute = ExportRoute,
	ResetRoute = ResetRoute,
	TryStepProgression = TryStepProgression,
}
