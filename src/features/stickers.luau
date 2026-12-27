const StateConfig = require("@s/core/config").Values
const State = require("@s/state")
const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Move = require("@s/movement").Move

const CONDENSER_MIN_SEC = 43200 -- 12 hours verified in LocalNectarCondenser/init.luau
const PRINTER_COOLDOWN = 3600

const EGG_DISPLAY_TO_KEY: { [string]: string } = {
	["Basic Egg"] = "Basic",
	["Silver Egg"] = "Silver",
	["Gold Egg"] = "Gold",
	["Diamond Egg"] = "Diamond",
	["Mythic Egg"] = "Mythic",
	["Star Egg"] = "Star",
	["Gifted Silver Egg"] = "GiftedSilver",
	["Gifted Gold Egg"] = "GiftedGold",
	["Gifted Diamond Egg"] = "GiftedDiamond",
	["Gifted Mythic Egg"] = "GiftedMythic",
}

const NECTAR_BUFF_NAMES: { [string]: string } = {
	Comforting = "Comforting Nectar",
	Motivating = "Motivating Nectar",
	Satisfying = "Satisfying Nectar",
	Refreshing = "Refreshing Nectar",
	Invigorating = "Invigorating Nectar",
}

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

const function get_child(parent: any, name: string): any
	if not parent then
		return nil
	end
	if type(parent.FindFirstChild) == "function" then
		return parent:FindFirstChild(name)
	elseif type(parent) == "table" then
		return parent[name]
	end
	return nil
end

const function get_sticker_stack_module(): any
	const inst = get_child(Services.ReplicatedStorage, "StickerStack")
	if not inst then
		return nil
	end
	const ok, mod = pcall(require, inst)
	return if ok and type(mod) == "table" then mod else nil
end

const function get_sticker_file_module(): any
	const dir = get_child(Services.ReplicatedStorage, "Stickers")
	const inst = get_child(dir, "StickerFile")
	if not inst then
		return nil
	end
	const ok, mod = pcall(require, inst)
	return if ok and type(mod) == "table" then mod else nil
end

const function is_safe_discard_sticker(name: string): boolean
	const def = if type(Remotes.StickerTypes) == "table" then (Remotes.StickerTypes :: any)[name] else nil
	if type(def) == "table" then
		if def.CosmeticType ~= "Sticker" or def.Test or def.System then
			return false
		end
	end
	if string.find(name, "Star Sign", 1, true) or string.find(name, "Voucher", 1, true) then
		return false
	end
	return true
end

const function get_cosmetic_type(wrapped: any): string
	if type(wrapped) == "table" and type(wrapped.GetCosmeticType) == "function" then
		const ok_c, ctype = pcall(wrapped.GetCosmeticType, wrapped)
		return if ok_c and type(ctype) == "string" then ctype else "Sticker"
	end
	return "Sticker"
end

const function resolve_sticker_name(raw_entry: any, sf_mod: any?): (any?, string?)
	if type(raw_entry) ~= "table" then
		return nil, nil
	end
	-- Real BSS StickerFile already wrapped (e.g. from StickerStack.GetDonatableStickerFiles)
	if type(raw_entry.GetTypeName) == "function" then
		const ok_n, name = pcall(raw_entry.GetTypeName, raw_entry)
		return raw_entry, if ok_n and type(name) == "string" then name else nil
	end
	-- Bit-packed NumBitsArray entry from cache.Stickers.Book -> wrap with Stickers.StickerFile.FromData
	if type(raw_entry[1]) == "number" then
		const mod = sf_mod or get_sticker_file_module()
		if mod and type(mod.FromData) == "function" then
			const ok_w, wrapped = pcall(mod.FromData, raw_entry)
			if ok_w and type(wrapped) == "table" and type(wrapped.GetTypeName) == "function" then
				const ok_n, name = pcall(wrapped.GetTypeName, wrapped)
				return wrapped, if ok_n and type(name) == "string" then name else nil
			end
		end
	end
	-- Plain table fallback (tests / simplified fixtures)
	const name = raw_entry.Type or raw_entry.Name or (if type(raw_entry[1]) == "string" then raw_entry[1] else nil)
	return raw_entry, if type(name) == "string" then name else nil
end

const function resolve_sticker_file(raw_entry: any): (any?, string?, string?)
	const wrapped, name = resolve_sticker_name(raw_entry, nil)
	if not wrapped then
		return nil, nil, nil
	end
	return wrapped, name, get_cosmetic_type(wrapped)
end

const function find_stackable_sticker(cache: any, allowed_map: any, stack_mod_override: any?): (any?, string?)
	if not has_any_true(allowed_map) then
		return nil, nil
	end
	-- Primary: real BSS StickerStack.GetDonatableStickerFiles(cache)
	const stack_mod = stack_mod_override or get_sticker_stack_module()
	if stack_mod and type(stack_mod.GetDonatableStickerFiles) == "function" then
		const ok, files = pcall(stack_mod.GetDonatableStickerFiles, cache)
		if ok and type(files) == "table" then
			local sf_mod: any = nil
			local sf_checked = false
			for _, sf in ipairs(files) do
				if not sf_checked and type(sf) == "table" and type(sf.GetTypeName) ~= "function" and type(sf[1]) == "number" then
					sf_checked = true
					sf_mod = get_sticker_file_module()
				end
				const wrapped, name = resolve_sticker_name(sf, sf_mod)
				if wrapped and name and allowed_map[name] == true and get_cosmetic_type(wrapped) == "Sticker" then
					return wrapped, name
				end
			end
			return nil, nil
		end
	end
	-- Fallback: cache.Stickers.Book
	if type(cache) == "table" and type(cache.Stickers) == "table" and type(cache.Stickers.Book) == "table" then
		local sf_mod: any = nil
		local sf_checked = false
		for _, entry in cache.Stickers.Book do
			if not sf_checked and type(entry) == "table" and type(entry.GetTypeName) ~= "function" and type(entry[1]) == "number" then
				sf_checked = true
				sf_mod = get_sticker_file_module()
			end
			const wrapped, name = resolve_sticker_name(entry, sf_mod)
			if wrapped and name and allowed_map[name] == true and get_cosmetic_type(wrapped) == "Sticker" then
				return wrapped, name
			end
		end
	end
	return nil, nil
end

const function is_stack_off_cooldown(cache: any, stack_mod_override: any?): boolean
	const stack_mod = stack_mod_override or get_sticker_stack_module()
	if stack_mod and type(stack_mod.IsOffCooldown) == "function" then
		const ok, ready = pcall(stack_mod.IsOffCooldown, cache)
		if ok and type(ready) == "boolean" then
			return ready
		end
	end
	return not Remotes.GetBuffInfo("Sticker Stack")
end

const function TryStickerStack(cache: any, force: boolean?): boolean
	if not force and StateConfig["stacker"] ~= true then
		return false
	end
	const allowed_map = StateConfig["stacker_stickers"]
	const has_sticker_cfg = has_any_true(allowed_map)
	const tickets = if type(cache) == "table" and type(cache.Eggs) == "table" then (cache.Eggs.Ticket or 0) else 0
	const can_use_tickets = StateConfig["stacker_tickets"] == true and tickets >= 25
	if not has_sticker_cfg and not can_use_tickets then
		return false
	end

	const stack_mod = get_sticker_stack_module()
	if not is_stack_off_cooldown(cache, stack_mod) then
		return false
	end

	local arg: any = nil
	local label = "Sticker"
	if has_sticker_cfg then
		const sticker_file, sticker_name = find_stackable_sticker(cache, allowed_map, stack_mod)
		arg = sticker_file
		if sticker_name then
			label = sticker_name
		end
	end
	if not arg then
		if can_use_tickets then
			arg = "Tickets"
			label = "25 Tickets"
		else
			return false
		end
	end

	const toys = if workspace then workspace:FindFirstChild("Toys") else nil
	const machine = if toys then (toys:FindFirstChild("Sticker Stack") or toys:FindFirstChild("StickerStack")) else nil
	const platform = if machine then machine:FindFirstChild("Platform") else nil
	if platform and platform:IsA("BasePart") then
		if not Move(platform.Position + Vector3.new(0, 3, 0), "Sticker Stack") then
			return false
		end
	end

	if State.Console then
		State.Console.Status(true, `Activating Sticker Stack ({label})`)
	end
	pcall(Remotes.Event.StickerStackActivate, arg)
	task.wait(0.6)
	return true
end

const function TryDiscardStickers(cache: any): number
	if StateConfig["stacker_discard"] ~= true then
		return 0
	end
	const discard_map = StateConfig["discard_stickers"]
	if not has_any_true(discard_map) then
		return 0
	end

	local discarded = 0
	if type(cache) == "table" and type(cache.Stickers) == "table" and type(cache.Stickers.Book) == "table" then
		local sf_mod: any = nil
		local sf_checked = false
		for _, entry in table.clone(cache.Stickers.Book) do
			if not sf_checked and type(entry) == "table" and type(entry.GetTypeName) ~= "function" and type(entry[1]) == "number" then
				sf_checked = true
				sf_mod = get_sticker_file_module()
			end
			const wrapped, name = resolve_sticker_name(entry, sf_mod)
			const is_placed = wrapped ~= nil and type(wrapped.IsPlaced) == "function" and wrapped:IsPlaced() == true
			if
				wrapped
				and name
				and not is_placed
				and discard_map[name] == true
				and is_safe_discard_sticker(name)
				and get_cosmetic_type(wrapped) == "Sticker"
			then
				const ok = pcall(Remotes.Event.StickerDiscard, wrapped, false)
				if ok then
					discarded += 1
					task.wait(0.15)
				end
			end
		end
	end
	return discarded
end

const function TryStickerPrinter(cache: any): boolean
	if StateConfig["printer"] ~= true then
		return false
	end
	const eggs_allowed = StateConfig["printer_eggs"]
	if not has_any_true(eggs_allowed) then
		return false
	end

	const inv = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else nil
	if not inv then
		return false
	end

	const last = if type(Remotes.StatTools) == "table" and type(Remotes.StatTools.GetLastCooldownTime) == "function"
		then Remotes.StatTools.GetLastCooldownTime(cache, "StickerPrinter")
		else nil
	const now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()
	if type(last) == "number" and (now - last) < PRINTER_COOLDOWN then
		return false
	end

	local chosen_disp: string? = nil
	for disp, wanted in eggs_allowed do
		if wanted == true then
			const key = EGG_DISPLAY_TO_KEY[disp] or disp
			if (inv[key] or 0) > 0 then
				chosen_disp = disp
				break
			end
		end
	end
	if not chosen_disp then
		return false
	end

	const toys = if workspace then workspace:FindFirstChild("Toys") else nil
	const printer = if toys then toys:FindFirstChild("Sticker Printer") else nil
	const platform = if printer then printer:FindFirstChild("Platform") else nil
	if platform and platform:IsA("BasePart") then
		if not Move(platform.Position + Vector3.new(0, 3, 0), "Sticker Printer") then
			return false
		end
	end

	if State.Console then
		State.Console.Status(true, `Sticker Printer: {chosen_disp}`)
	end
	pcall(Remotes.Event.StickerPrinterActivate, chosen_disp)
	task.wait(0.8)
	return true
end

const function TryNectarCondenser(cache: any?): boolean
	if StateConfig["condenser"] ~= true then
		return false
	end
	const selected = StateConfig["condenser_nectars"]
	if not has_any_true(selected) then
		return false
	end
	const inv = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else nil

	const now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()

	for nectar, enabled in selected do
		if enabled ~= true then
			continue
		end
		if inv and (inv[`{nectar}Vial`] or 0) >= 10 then
			continue
		end
		const buff_name = NECTAR_BUFF_NAMES[nectar] or `{nectar} Nectar`
		const ok, tile = pcall(Remotes.GetBuffTile, buff_name)
		if ok and type(tile) == "table" and type(tile.TimerStart) == "number" and type(tile.TimerDur) == "number" then
			const rem = (tile.TimerStart + tile.TimerDur) - now
			if rem >= CONDENSER_MIN_SEC then
				const toys = if workspace then workspace:FindFirstChild("Toys") else nil
				const cond = if toys then toys:FindFirstChild("Nectar Condenser") else nil
				const platform = if cond then cond:FindFirstChild("Platform") else nil
				if platform and platform:IsA("BasePart") then
					if not Move(platform.Position + Vector3.new(0, 3, 0), "Nectar Condenser") then
						return false
					end
				end
				if State.Console then
					State.Console.Status(true, `Condensing 12h {nectar} Nectar -> Vial`)
				end
				pcall(Remotes.Event.NectarCondenser, nectar)
				task.wait(0.6)
				return true
			end
		end
	end
	return false
end

return {
	IsSafeDiscardSticker = is_safe_discard_sticker,
	ResolveStickerFile = resolve_sticker_file,
	TryStickerStack = TryStickerStack,
	TryDiscardStickers = TryDiscardStickers,
	TryStickerPrinter = TryStickerPrinter,
	TryNectarCondenser = TryNectarCondenser,
}