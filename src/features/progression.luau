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
	TargetSlots: number?,
	Materials: { [string]: number }?,
}

-- Default Blue Hive progression milestones
const DEFAULT_BLUE_ROUTE: { ProgStep } = {
	{ Name = "Porcelain Dipper", Shop = "Mountaintop", Category = "Collector", Honey = 150_000_000 },
	{ Name = "Porcelain Port-O-Hive", Shop = "Mountaintop", Category = "Accessory", Honey = 250_000_000 },
	{ Name = "Honeycomb Belt", Shop = "AceShop", Category = "Accessory", Honey = 75_000_000, Materials = { Enzymes = 50, Glue = 50, Oil = 25 } },
	{ Name = "Cobalt Guard", Shop = "BlueHQ", Category = "Accessory", Honey = 200_000_000, Materials = { BlueExtract = 100, Stinger = 100, Enzymes = 50, Glitter = 25 } },
	{ Name = "Crimson Guard", Shop = "RedHQ", Category = "Accessory", Honey = 200_000_000, Materials = { RedExtract = 100, Stinger = 100, Oil = 50, Glitter = 25 } },
	{ Name = "Bubble Mask", Shop = "BlueHQ", Category = "Accessory", Honey = 100_000_000, Materials = { Blueberry = 500, BlueExtract = 25, Glitter = 15, Oil = 15 } },
	{ Name = "Petal Wand", Shop = "Petal Shop", Category = "Collector", Honey = 1_500_000_000, Materials = { SpiritPetal = 1, StarJelly = 10, Glitter = 25, Enzymes = 75 } },
	{ Name = "Diamond Mask", Shop = "DiamondMaskShop", Category = "Accessory", Honey = 5_000_000_000, Materials = { BlueExtract = 250, Oil = 150, Glitter = 100, Diamond = 5 } },
	{ Name = "Coconut Canister", Shop = "CoconutShop", Category = "Accessory", Honey = 25_000_000_000, Materials = { TropicalDrink = 150, Coconut = 250, RedExtract = 150, BlueExtract = 150 } },
	{ Name = "Coconut Clogs", Shop = "CoconutShop", Category = "Accessory", Honey = 10_000_000_000, Materials = { Coconut = 150, TropicalDrink = 50, Glue = 100, Oil = 100 } },
	{ Name = "Gummy Boots", Shop = "GummyBearShop", Category = "Accessory", Honey = 100_000_000_000, Materials = { Glue = 999, Glitter = 250, RedExtract = 250, BlueExtract = 250 } },
	{ Name = "Tide Popper", Shop = "BlueHQ", Category = "Collector", Honey = 2_500_000_000_000, Materials = { BlueExtract = 1500, Stinger = 150, TropicalDrink = 150, SwirledWax = 75, SuperSmoothie = 50 } },
}

const EMPTY_TABLE: { [any]: any } = {}
local active_route: { ProgStep } = table.clone(DEFAULT_BLUE_ROUTE)

const function count_hive_slots(cache: any): number
	if type(cache) ~= "table" or type(cache.Honeycomb) ~= "table" then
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
	return n
end

const function has_owned(cache: any, step: ProgStep): boolean
	if type(cache) ~= "table" then
		return false
	end
	const bags = cache.OwnedAccessories or cache.Accessories
	if type(bags) == "table" and bags[step.Name] then
		return true
	end
	const cols = cache.OwnedCollectors or cache.Collectors
	if type(cols) == "table" and cols[step.Name] then
		return true
	end
	return false
end

const function EvaluateNextStep(cache: any): (ProgStep?, { string }, number)
	const slots = count_hive_slots(cache)
	const next_slot = math.min(50, slots + 1)
	const honey = if Player and Player.CoreStats and Player.CoreStats.Honey then Player.CoreStats.Honey.Value else 0
	const eggs = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else EMPTY_TABLE

	for _, step in active_route do
		if has_owned(cache, step) then
			continue
		end
		const missing: { string } = {}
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
		return step, missing, next_slot
	end
	return nil, {}, next_slot
end

const function update_labels(step: ProgStep?, missing: { string }, next_slot: number)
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
		const req_txt = if not step then "All steps owned" elseif #missing == 0 then "Ready to purchase!" else table.concat(missing, ", ")
		upd_reqs(`Requirements: {req_txt}`)
	end
end

const function RefreshLabels(cache: any)
	const step, missing, next_slot = EvaluateNextStep(cache)
	update_labels(step, missing, next_slot)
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
			Materials = if type(entry.Materials) == "table" then entry.Materials else nil,
		})
	end
	active_route = validated
	return true, `Loaded {#validated} progression step(s)`
end

const function ExportRoute(): string
	const ok, encoded = pcall(HttpService.JSONEncode, HttpService, active_route)
	return if ok and type(encoded) == "string" then encoded else "[]"
end

const function ResetRoute()
	active_route = table.clone(DEFAULT_BLUE_ROUTE)
end

const function TryStepProgression(cache: any): boolean
	if StateConfig["prog"] ~= true then
		return false
	end
	const step, missing, next_slot = EvaluateNextStep(cache)
	update_labels(step, missing, next_slot)
	if not step or #missing > 0 then
		return false
	end
	const shop_pos = (Shops :: any)[step.Shop] or Shops.Mountaintop
	if State.Console then
		State.Console.Status(true, `Auto Progression: Buying {step.Name}`)
	end
	if Move(shop_pos, step.Name) then
		task.wait(0.25)
		pcall(Remotes.Event.ItemPackageEvent, "Purchase", {
			Category = step.Category,
			Type = step.Name,
			Amount = 1,
		})
		task.wait(0.8)
		return true
	end
	return false
end

return {
	DefaultBlueRoute = DEFAULT_BLUE_ROUTE,
	EvaluateNextStep = EvaluateNextStep,
	RefreshLabels = RefreshLabels,
	ImportRoute = ImportRoute,
	ExportRoute = ExportRoute,
	ResetRoute = ResetRoute,
	TryStepProgression = TryStepProgression,
}