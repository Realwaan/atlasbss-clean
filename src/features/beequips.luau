const StateConfig = require("@s/core/config").Values
const State = require("@s/state")
const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Shops = require("@s/movement/shops")
const Move = require("@s/movement").Move

-- Verified against ReplicatedStorage/WaxTypes.luau
const WAX_ODDS = {
	Soft = { Upgrades = 1, SuccessRate = 1.0, DestroyOnFail = false },
	Hard = { Upgrades = 2, SuccessRate = 0.6, DestroyOnFail = false },
	Caustic = { Upgrades = 4, SuccessRate = 0.25, DestroyOnFail = true },
	Swirled = { Upgrades = 0, SuccessRate = 1.0, RerollStats = true },
}

const function ComputeRealPotential(quality: number?): number
	const q = if type(quality) == "number" then math.clamp(quality, 0, 1) else 0.5
	return math.floor((q * 5) * 100 + 0.5) / 100
end

const function PredictWaxSummary(waxes_used: number, max_waxes: number?): string
	const remaining = math.max(0, (max_waxes or 5) - waxes_used)
	if remaining <= 0 then
		return "0 waxes left (Swirled reroll only)"
	end
	const soft_gain = remaining * WAX_ODDS.Soft.Upgrades
	const hard_exp = math.floor(remaining * WAX_ODDS.Hard.Upgrades * WAX_ODDS.Hard.SuccessRate * 10 + 0.5) / 10
	const caustic_survive = math.floor((WAX_ODDS.Caustic.SuccessRate ^ remaining) * 1000 + 0.5) / 10
	return `{remaining} left | Soft +{soft_gain} | Hard E[+{hard_exp}] | Caustic x{remaining} survive {caustic_survive}%`
end

const BEEQUIP_BUCKETS = { "Storage", "Inbox" }

const function has_any_true(tbl: any): boolean
	if type(tbl) ~= "table" then
		return false
	end
	for _, v in tbl do
		if v == true then
			return true
		end
	end
	return false
end

const function get_cycling_shop_cache(): { [string]: any }?
	const rs = Services.ReplicatedStorage
	const tools = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("ShopTools") else nil
	const mod = if tools then tools:FindFirstChild("CyclingShopTools") else nil
	if mod then
		const ok, m = pcall(require, mod)
		if ok and type(m) == "table" and type(m.GetCache) == "function" then
			const cok, cache = pcall(m.GetCache)
			if cok and type(cache) == "table" then
				return cache
			end
		end
	end
	return nil
end

const function TryBuyDapperBeequips(): boolean
	if StateConfig["dapper"] ~= true then
		return false
	end
	const buy_map = StateConfig["beequips_to_buy"]
	if not has_any_true(buy_map) then
		return false
	end

	const max_slot = if type(StateConfig["dapper_slots"]) == "number" then StateConfig["dapper_slots"] else 5
	const offers = get_cycling_shop_cache()
	if not offers then
		pcall(Remotes.Event.CyclingShopEvent)
		return false
	end

	for slot_idx = 1, max_slot do
		const bundle_id = `Dapper Bundle {slot_idx}`
		const info = offers[bundle_id]
		if type(info) ~= "table" then
			continue
		end
		if type(info.CycleCount) == "number" and type(info.CycleLimit) == "number" and info.CycleCount >= info.CycleLimit then
			continue
		end
		const pack1 = if type(info.Packs) == "table" then info.Packs[1] else nil
		const bq_name = (if type(pack1) == "table" then pack1.Type else nil)
			or info.DisplayName
			or info.Name
			or info.Type
			or bundle_id
		if type(bq_name) == "string" and buy_map[bq_name] == true then
			if State.Console then
				State.Console.Status(true, `Dapper Shop: Buying {bq_name}`)
			end
			if Move(Shops.DapperBeequipShop, "Dapper Bear Shop") then
				task.wait(0.25)
				pcall(Remotes.Event.ItemPackageEvent, "Purchase", {
					Category = "Bundle",
					Type = bundle_id,
					Amount = 1,
				})
				task.wait(0.6)
				return true
			end
		end
	end
	return false
end

const function get_beequip_types_module(): any
	const rs = Services.ReplicatedStorage
	const bqs = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("Beequips") else nil
	const mod = if bqs and type(bqs.FindFirstChild) == "function" then bqs:FindFirstChild("BeequipTypes") else nil
	if mod then
		const ok, m = pcall(require, mod)
		if ok and type(m) == "table" then
			return m
		end
	end
	return nil
end

const function is_permanent_beequip_with(btypes: any, name: string): boolean
	if btypes and type(btypes.Get) == "function" then
		const ok, def = pcall(btypes.Get, name)
		if ok and type(def) == "table" and def.Permanent == true then
			return true
		end
	end
	return false
end

const function TryDeleteBeequips(cache: any): number
	if StateConfig["bq_del"] ~= true then
		return 0
	end
	const del_map = StateConfig["discard_beequips"]
	if not has_any_true(del_map) then
		return 0
	end
	const max_pot = if type(StateConfig["bq_del_max_pot"]) == "number" then StateConfig["bq_del_max_pot"] else 3
	if type(cache) ~= "table" or type(cache.Beequips) ~= "table" then
		return 0
	end

	-- Verified against Beequips/BeequipFile.luau & BeequipInspector/init.luau:268:
	-- Real fields: bq.T (type), bq.Q (quality 0..1), bq.IDs (4-int tuple)
	-- Exact remote payload: BeequipEvent("Discard", { BeequipIDs = bq.IDs })
	local deleted = 0
	local btypes_checked = false
	local btypes: any = nil
	for _, bucket_name in BEEQUIP_BUCKETS do
		const list = cache.Beequips[bucket_name]
		if type(list) ~= "table" then
			continue
		end
		for _, bq in list do
			if type(bq) ~= "table" then
				continue
			end
			const btype = if type(bq.T) == "string" then bq.T elseif type(bq.Type) == "string" then bq.Type else nil
			if btype and del_map[btype] == true then
				const ids = if type(bq.IDs) == "table" then bq.IDs elseif bq.ID ~= nil then { bq.ID } else nil
				if not ids then
					continue
				end
				const quality = if type(bq.Q) == "number" then bq.Q else bq.Quality
				const pot = ComputeRealPotential(quality)
				if pot <= max_pot then
					if not btypes_checked then
						btypes_checked = true
						btypes = get_beequip_types_module()
					end
					if not is_permanent_beequip_with(btypes, btype) then
						const ok = pcall(Remotes.Event.BeequipEvent, "Discard", { BeequipIDs = ids })
						if ok then
							deleted += 1
							task.wait(0.2)
						end
					end
				end
			end
		end
	end
	return deleted
end

local inspector_hooked = false
const function SyncInspectorOverlays()
	const want_pot = StateConfig["bq_real_pot"] == true
	const want_wax = StateConfig["bq_wax_predictor"] == true
	if (not want_pot and not want_wax) or inspector_hooked then
		return
	end
	const rs = Services.ReplicatedStorage
	const gui = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("Gui") else nil
	const bq_menus = if gui then gui:FindFirstChild("BeequipMenus") else nil
	const insp_mod = if bq_menus then bq_menus:FindFirstChild("BeequipInspector") else nil
	if not insp_mod then
		return
	end
	const ok, insp = pcall(require, insp_mod)
	if not ok or type(insp) ~= "table" or type(insp.SetBeequipFile) ~= "function" then
		return
	end

	inspector_hooked = true
	const orig = insp.SetBeequipFile
	insp.SetBeequipFile = function(self: any, file: any)
		const ret = orig(self, file)
		pcall(function()
			if not file or not self or not self.GeneralInfoGuiBox then
				return
			end
			if StateConfig["bq_real_pot"] == true then
				const raw_q = if type(file.GetQuality) == "function" then file:GetQuality() else file.Q
				const q = ComputeRealPotential(raw_q)
				const box_q = self.GeneralInfoGuiBox:FindFirstChild("BoxQuality")
				const lbl = if box_q then box_q:FindFirstChild("TextLabel") else nil
				if lbl and lbl:IsA("TextLabel") then
					const base_txt = lbl.Text:gsub("%s*%(%d+%.%d+%)$", "")
					lbl.Text = `{base_txt} ({string.format("%.2f", q)})`
				end
			end
			if StateConfig["bq_wax_predictor"] == true and State.Console then
				const used = if type(file.W) == "table"
					then #file.W
					elseif type(file.Waxes) == "table" then #file.Waxes
					else 0
				State.Console.Log(`Wax Predictor: {PredictWaxSummary(used, 5)}`)
			end
		end)
		return ret
	end
end

return {
	WaxOdds = WAX_ODDS,
	ComputeRealPotential = ComputeRealPotential,
	PredictWaxSummary = PredictWaxSummary,
	TryBuyDapperBeequips = TryBuyDapperBeequips,
	TryDeleteBeequips = TryDeleteBeequips,
	SyncInspectorOverlays = SyncInspectorOverlays,
}