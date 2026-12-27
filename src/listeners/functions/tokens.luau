const Types = require("@s/types")
const StateConfig = require("@s/core/config").State

const FindField = require("@s/movement/field").Find

const StateHooks = require("@s/listeners/state")
const Hooks = StateHooks.List
const Items = StateHooks.Items

const Fields = Items.Field
const TokensIdMap = Items.TokensIdMap
const Telemetry = require("@s/utils/token_telemetry")

const function current_mode(): Telemetry.MoveMode
	return if StateConfig.tween_enabled == true and StateConfig.tween_farm == true then "Tween" else "WalkSpeed"
end

const clock = os.clock
const strmatch = string.match

const PriorityTokenCatalog = require("@s/utils/constants/priority_tokens")

const ICON_TO_TOKEN_NAME: { [number]: string } = {}
for _, entry in PriorityTokenCatalog do
	const num = tonumber(entry.Icon)
	if num then
		ICON_TO_TOKEN_NAME[num] = entry.Name
	end
end

type IconInfo = {
	read Id: number,
	read Str: string,
	read Name: string?,
}

const function matches_priority(tbl: any, info: IconInfo): boolean
	if type(tbl) ~= "table" then
		return false
	end
	if tbl[info.Id] == true or tbl[info.Str] == true then
		return true
	end
	const name = info.Name
	return name ~= nil and tbl[name] == true
end

const icon_info_cache: {
	[string]: IconInfo | false,
} = {}

const buff_tokens: { read [string]: string? } = {
	["rbxassetid://1629649299"] = "Focus",
	["rbxassetid://1472256444"] = "Baby Love",
	["rbxassetid://4097473201"] = "Dark Heat",
	["http://www.roblox.com/asset/?id=253828517"] = "Melody",
	["http://www.roblox.com/asset/?id=4528208186"] = "Flame Fuel",
	["rbxassetid://8173559749"] = "Precision",
	["rbxassetid://1442859163"] = "Red Boost",
	["rbxassetid://1442863423"] = "Blue Boost",
}

const Events = require("@s/remotes").Events
const conns = if type(getconnections) == "function" and Events and Events.CollectibleEvent
	then getconnections(Events.CollectibleEvent.OnClientEvent)
	else nil
const func = if type(conns) == "table" and conns[1] then conns[1].Function else nil
local original: (...unknown) -> ...unknown

const function on_event(name: string, t: unknown): ...unknown
	if name == "Spawn" then
		const data = t :: Types.TokenSpawnData
		const dur, pos, id, icon = data.Dur, data.Pos, data.ID, data.Icon
		const rainbow = data.Rainbow

		if not dur or not pos or not id or not icon then
			return original(name, data)
		end

		const field = FindField(pos) or "None"
		const field_bucket = Fields[field]

		if field_bucket then
			local bucket1: Types.TokenBucket
			local bucket2: Types.TokenBucket?

			if icon == "rbxassetid://1472135114" or icon == "rbxassetid://2028574353" then
				const target_bucket = field_bucket.TreatToken
				target_bucket[id] = pos
				bucket1 = target_bucket
			elseif icon == "rbxassetid://1629547638" then
				const target_bucket = field_bucket.TokenLink
				target_bucket[id] = pos
				bucket1 = target_bucket
			else
				const buff_name = buff_tokens[icon]
				if buff_name then
					const target_bucket = field_bucket.BuffToken
					target_bucket[id] = { Pos = pos, Name = buff_name }
					bucket1 = target_bucket
				elseif rainbow then
					const prio_bucket = field_bucket.PriorityToken
					const loot_bucket = field_bucket.PriorityTokenLoot
					prio_bucket[id] = pos
					loot_bucket[id] = pos
					bucket1 = prio_bucket
					bucket2 = loot_bucket
				else
					local info = icon_info_cache[icon]
					if info == nil then
						const match = strmatch(icon, "%d+")
						const num = if match then tonumber(match) else nil
						if num then
							info = {
								Id = num,
								Str = tostring(num),
								Name = ICON_TO_TOKEN_NAME[num],
							}
							icon_info_cache[icon] = info
						else
							info = false
							icon_info_cache[icon] = false
						end
					end

					if info then
						const prio_autofarm = StateConfig.priority_autofarm_tokens
						const prio_loot = StateConfig.priority_loot_tokens
						if matches_priority(prio_autofarm, info) then
							const prio_bucket = field_bucket.PriorityToken
							prio_bucket[id] = pos
							bucket1 = prio_bucket
							if matches_priority(prio_loot, info) then
								const loot_bucket = field_bucket.PriorityTokenLoot
								loot_bucket[id] = pos
								bucket2 = loot_bucket
							end
						elseif matches_priority(prio_loot, info) then
							const loot_bucket = field_bucket.PriorityTokenLoot
							loot_bucket[id] = pos
							bucket1 = loot_bucket
						else
							const token_bucket = field_bucket.Token
							token_bucket[id] = pos
							bucket1 = token_bucket
						end
					else
						const token_bucket = field_bucket.Token
						token_bucket[id] = pos
						bucket1 = token_bucket
					end
				end
			end

			TokensIdMap[id] = {
				End = clock() + dur,
				Bucket1 = bucket1,
				Bucket2 = bucket2,
			}
			Telemetry.RecordSpawn(id, pos, dur, current_mode())
		end

		if not StateConfig.hide_tokens or StateConfig.hide_honey_tokens and icon ~= "rbxassetid://1472135114" then
			return original(name, data)
		end
	elseif name == "Collect" or name == "Destroy" then
		const id = if type(t) == "table" then (t :: Types.TokenCollectData).ID else (t :: number)
		const mode = current_mode()
		if id ~= nil then
			if name == "Collect" then
				Telemetry.RecordCollect(id, mode)
			else
				Telemetry.RecordDestroy(id, mode)
			end
		end
		const token = if id ~= nil then TokensIdMap[id] else nil

		if token then
			TokensIdMap[id] = nil
			token.Bucket1[id] = nil

			const bucket2 = token.Bucket2
			if bucket2 then
				bucket2[id] = nil
			end
		end
	end

	if name ~= "Spawn" then
		return original(name, t)
	end
end

if func then
	original = hookfunction(func, newcclosure(on_event))
	Hooks[func] = true
end
return true
