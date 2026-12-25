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

const function get_rs_module(chain: { string }): any
	local cur: any = Services.ReplicatedStorage
	for _, seg in ipairs(chain) do
		if cur and type(cur.FindFirstChild) == "function" then
			cur = cur:FindFirstChild(seg)
		elseif type(cur) == "table" then
			cur = cur[seg]
		else
			return nil
		end
	end
	if not cur then
		return nil
	end
	const ok, mod = pcall(require, cur)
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

const function resolve_sticker_file(raw_entry: any): (any?, string?, string?)
	if type(raw_entry) ~= "table" then
		return nil, nil, nil
	end
	-- Real BSS StickerFile already wrapped (e.g. from StickerStack.GetDonatableStickerFiles)
	if type(raw_entry.GetTypeName) == "function" then
		const ok_n, name = pcall(raw_entry.GetTypeName, raw_entry)
		const ok_c, ctype = if type(raw_entry.GetCosmeticType) == "function"
			then pcall(raw_entry.GetCosmeticType, raw_entry)
			else true, "Sticker"
		return raw_entry, if ok_n and type(name) == "string" then name else nil, if ok_c and type(ctype) == "string" then ctype else "Sticker"
	end
	-- Bit-packed NumBitsArray entry from cache.Stickers.Book -> wrap with Stickers.StickerFile.FromData
	const sf_mod = get_rs_module({ "Stickers", "StickerFile" })
	if sf_mod and type(sf_mod.FromData) == "function" and type(raw_entry[1]) == "number" then
		const ok_w, wrapped = pcall(sf_mod.FromData, raw_entry)
		if ok_w and type(wrapped) == "table" and type(wrapped.GetTypeName) == "function" then
			const ok_n, name = pcall(wrapped.GetTypeName, wrapped)
			const ok_c, ctype = if type(wrapped.GetCosmeticType) == "function"
				then pcall(wrapped.GetCosmeticType, wrapped)
				else true, "Sticker"
			return wrapped, if ok_n and type(name) == "string" then name else nil, if ok_c and type(ctype) == "string" then ctype else "Sticker"
		end
	end
	-- Plain table fallback (tests / simplified fixtures)
	const name = raw_entry.Type or raw_entry.Name or (if type(raw_entry[1]) == "string" then raw_entry[1] else nil)
	return raw_entry, if type(name) == "string" then name else nil, "Sticker"
end

const function find_stackable_sticker(cache: any, allowed_map: any): (any?, string?)
	if type(allowed_map) ~= "table" or not next(allowed_map) then
		return nil, nil
	end
	-- Primary: real BSS StickerStack.GetDonatableStickerFiles(cache)
	const stack_mod = get_rs_module({ "StickerStack" })
	if stack_mod and type(stack_mod.GetDonatableStickerFiles) == "function" then
		const ok, files = pcall(stack_mod.GetDonatableStickerFiles, cache)
		if ok and type(files) == "table" then
			for _, sf in ipairs(files) do
				const wrapped, name, ctype = resolve_sticker_file(sf)
				if wrapped and name and ctype == "Sticker" and allowed_map[name] == true then
					return wrapped, name
				end
			end
			return nil, nil
		end
	end
	-- Fallback: cache.Stickers.Book
	if type(cache) == "table" and type(cache.Stickers) == "table" and type(cache.Stickers.Book) == "table" then
		for _, entry in cache.Stickers.Book do
			const wrapped, name, ctype = resolve_sticker_file(entry)
			if wrapped and name and ctype == "Sticker" and allowed_map[name] == true then
				return wrapped, name
			end
		end
	end
	return nil, nil
end

const function is_stack_off_cooldown(cache: any): boolean
	const stack_mod = get_rs_module({ "StickerStack" })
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
	if not is_stack_off_cooldown(cache) then
		return false
	end

	const sticker_file, sticker_name = find_stackable_sticker(cache, StateConfig["stacker_stickers"])
	local arg: any = sticker_file
	local label = sticker_name or "Sticker"
	if not arg then
		const tickets = if type(cache) == "table" and type(cache.Eggs) == "table" then (cache.Eggs.Ticket or 0) else 0
		if StateConfig["stacker_tickets"] == true and tickets >= 25 then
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
	if type(discard_map) ~= "table" or not next(discard_map) then
		return 0
	end

	local discarded = 0
	if type(cache) == "table" and type(cache.Stickers) == "table" and type(cache.Stickers.Book) == "table" then
		for _, entry in cache.Stickers.Book do
			const wrapped, name, ctype = resolve_sticker_file(entry)
			if wrapped and name and ctype == "Sticker" and discard_map[name] == true and is_safe_discard_sticker(name) then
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
	if type(eggs_allowed) ~= "table" or not next(eggs_allowed) then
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

	const inv = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else {}
	local chosen_key: string? = nil
	for disp, wanted in eggs_allowed do
		if wanted == true then
			const key = EGG_DISPLAY_TO_KEY[disp] or disp
			if (inv[key] or 0) > 0 then
				chosen_key = key
				break
			end
		end
	end
	if not chosen_key then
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
		State.Console.Status(true, `Sticker Printer: {chosen_key}`)
	end
	pcall(Remotes.Event.StickerPrinterActivate, chosen_key)
	task.wait(0.8)
	return true
end

const function TryNectarCondenser(): boolean
	if StateConfig["condenser"] ~= true then
		return false
	end
	const selected = StateConfig["condenser_nectars"]
	if type(selected) ~= "table" or not next(selected) then
		return false
	end

	const now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()

	for nectar, enabled in selected do
		if enabled ~= true then
			continue
		end
		const ok, tile = pcall(Remotes.GetBuffTile, `{nectar} Nectar`)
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