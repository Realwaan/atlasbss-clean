const StateConfig = require("@s/core/config").Values
const State = require("@s/state")
const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Field = require("@s/movement/field")
const Move = require("@s/movement").Move

const DEFAULT_SHRINE_COOLDOWN = 3600
const winds_names_cache: { [string]: { Full: string, Short: string? } } = {}

const function get_shrine_cooldown_remaining(cache: any): number
	const rs = Services.ReplicatedStorage
	const cd_obj = if rs and type(rs.FindFirstChild) == "function" then rs:FindFirstChild("WindShrineCooldown") else nil
	const cd_len = if cd_obj and type((cd_obj :: any).Value) == "number"
		then (cd_obj :: any).Value
		else DEFAULT_SHRINE_COOLDOWN

	const last = if type(Remotes.StatTools) == "table" and type(Remotes.StatTools.GetLastCooldownTime) == "function"
		then Remotes.StatTools.GetLastCooldownTime(cache, "WindShrine")
		else nil
	if type(last) ~= "number" then
		return 0
	end
	const now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()
	return math.max(0, cd_len - (now - last))
end

const function normalize_egg_key(raw: string): string
	return (raw:gsub("[%s%-]", ""))
end

const function donatable(item_key: string): boolean
	const ok, def = pcall(function()
		return require(Services.ReplicatedStorage.EggTypes).Get(item_key)
	end)
	return ok and type(def) == "table" and def.DonatableToWindShrine == true
end

const function donate(cache: any, raw_item: string, amount: number, partial: boolean?): boolean
	if raw_item == "" or not (amount >= 1 and amount < math.huge) or get_shrine_cooldown_remaining(cache) > 0 then
		return false
	end
	const eggs = if type(cache) == "table" and type(cache.Eggs) == "table" then cache.Eggs else nil
	if not eggs then
		return false
	end
	const item_key = if eggs[raw_item] ~= nil then raw_item else normalize_egg_key(raw_item)
	const have = eggs[item_key] or 0
	if type(have) ~= "number" or have < 1 or not donatable(item_key) then return false end
	if partial then amount = math.min(amount, have) end
	if have < amount then
		return false
	end

	const npcs = if workspace then workspace:FindFirstChild("NPCs") else nil
	const shrine = if npcs then npcs:FindFirstChild("Wind Shrine") else nil
	const platform = if shrine then shrine:FindFirstChild("Platform") else nil
	if not platform or not platform:IsA("BasePart") then
		return false
	end

	if State.Console then
		State.Console.Status(true, `Donating {amount}x {item_key} to Wind Shrine`)
	end
	if not Move(platform.Position + Vector3.new(0, 3, 0), "Wind Shrine") then
		return false
	end

	task.wait(0.25)
	if State.Context.Cancelled or (eggs[item_key] or 0) < amount then return false end
	if not pcall(Remotes.Event.WindShrineDonation, item_key, amount) then return false end
	pcall(Remotes.Event.WindShrineTrigger)
	task.wait(0.8)
	return true
end

const function TryDonate(cache: any): boolean
	const item = StateConfig["windshrine_item"]
	const amt = StateConfig["windshrine_amount"]
	if StateConfig["windshrine"] ~= true or type(item) ~= "string" then return false end
	return donate(cache, item, if type(amt) == "number" then math.floor(amt) else 1)
end

const function FindBestWindsField(): string?
	if StateConfig["winds_farm"] ~= true then
		return nil
	end
	const bl = StateConfig["winds_fields_bl"]
	const has_bl = type(bl) == "table"
	local best_field: string? = nil
	local best_combo = 0

	for _, fname in Field.AllFields do
		if not Field.FieldNames[fname] then
			continue
		end
		if has_bl and bl[fname] == true then
			continue
		end
		local entry = winds_names_cache[fname]
		if not entry then
			const short = fname:gsub(" Field$", ""):gsub(" Patch$", ""):gsub(" Forest$", "")
			entry = {
				Full = `{fname} Winds`,
				Short = if short ~= fname then `{short} Winds` else nil,
			}
			winds_names_cache[fname] = entry
		end
		const _, combo = Remotes.GetBuffInfo(entry.Full)
		local c = combo
		if not c and entry.Short then
			const _, combo2 = Remotes.GetBuffInfo(entry.Short)
			c = combo2
		end
		if c and c > best_combo then
			best_combo = c
			best_field = fname
		end
	end
	return best_field
end

return {
	GetShrineCooldownRemaining = get_shrine_cooldown_remaining,
	TryDonate = TryDonate,
	Donate = donate,
	FindBestWindsField = FindBestWindsField,
}