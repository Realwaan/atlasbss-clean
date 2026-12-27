const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const GetBuffInfo = Remotes.GetBuffInfo

export type Material =
	"Gumdrops"
	| "Stinger"
	| "Enzymes"
	| "Glue"
	| "Oil"
	| "Snowflake"
	| "Blue Extract"
	| "Red Extract"
	| "Jelly Beans"
	| "Cloud Vial"
	| "Tropical Drink"
	| "Purple Potion"
	| "Super Smoothie"

type MaterialData = {
	Name: Material,
	DefaultInterval: number, --minutes
	Seconds: number?, --seconds interval
}

const List: { MaterialData } = {
	{ Name = "Gumdrops", DefaultInterval = 2, Seconds = 2 },
	{ Name = "Stinger", DefaultInterval = 30, Seconds = 10 },
	{ Name = "Enzymes", DefaultInterval = 10 },
	{ Name = "Glue", DefaultInterval = 10 },
	{ Name = "Oil", DefaultInterval = 10 },
	{ Name = "Snowflake", DefaultInterval = 3, Seconds = 3 },
	{ Name = "Blue Extract", DefaultInterval = 10 },
	{ Name = "Red Extract", DefaultInterval = 10 },
	{ Name = "Jelly Beans", DefaultInterval = 1 },
	{ Name = "Cloud Vial", DefaultInterval = 3 },
	{ Name = "Tropical Drink", DefaultInterval = 10 },
	{ Name = "Purple Potion", DefaultInterval = 15 },
	{ Name = "Super Smoothie", DefaultInterval = 20 },
}

const function EggType(name: Material): string
	return (string.gsub(name, " ", ""))
end

const function ConfigPrefix(name: Material): string
	return "materials_" .. string.lower(EggType(name))
end

const materials = {}
const gumdrop_only = {}
const option_materials = {}
for i, material in List do
	const prefix = ConfigPrefix(material.Name)

	const entry = {
		Name = material.Name,
		EggType = EggType(material.Name),
		Seconds = if material.Seconds then 1 else 60,
		DefaultInterval = material.DefaultInterval,

		Enabled = prefix,
		Interval = prefix .. "_interval",
		UseAfterInterval = prefix .. "_after_interval",

		StarSaw = prefix .. "_star_saw",
		Pop = prefix .. "_pop",
		Scorch = prefix .. "_scorch",
		Gummy = prefix .. "_gummy",
	}
	materials[i] = entry
	if material.Name == "Gumdrops" then
		table.insert(gumdrop_only, entry)
		table.insert(option_materials, entry)
	elseif material.Name == "Stinger" or material.Name == "Enzymes" or material.Name == "Oil" then
		table.insert(option_materials, entry)
	end
end

-- BuffDefs.Overrides. Consider stronger buffs first so a single pass cannot spend both.
const POTION_OVERRIDES = { ["Red Extract"] = true, ["Blue Extract"] = true, Glue = true }
const SMOOTHIE_ONLY = { Enzymes = true, Oil = true, ["Purple Potion"] = true, ["Tropical Drink"] = true }

const function has_item_buff(name: Material): boolean
	if name == "Cloud Vial" then
		return GetBuffInfo("Cloud Boost") ~= nil or GetBuffInfo("Cloud Boost+") ~= nil
	elseif name == "Snowflake" then
		return GetBuffInfo("Cool Breeze") ~= nil
	end

	return GetBuffInfo(name) ~= nil
end

type Options = {
	Skip: boolean?,
	Gumdrops: boolean?,
	Stingers: boolean?,
	Enzymes: boolean?,
	Oil: boolean?,
	StarSaw: boolean?,
}

const function Run(
	_context: Types.Context?,
	options: Options?,
	cache: Types.ClientStatCache?,
	digital: boolean?
): boolean
	const data = cache or Remotes.Cache()
	const eggs = data.Eggs
	if not eggs then
		return true
	end
	const times = if type(data.PlayerActiveTimes) == "table" then data.PlayerActiveTimes else nil

	const use_config = StateConfig.materials and not (options and options.Skip)
	const active_list = if use_config then materials elseif options then option_materials else gumdrop_only
	const has_star_saw = data.Abilities and data.Abilities["Star Saw"] ~= nil

	const now = workspace:GetServerTimeNow()
	local pop: boolean?, scorch: boolean?, gummy: boolean?

	local smoothie = GetBuffInfo("Super Smoothie") ~= nil
	local potion = GetBuffInfo("Purple Potion") ~= nil
	for i = #active_list, 1, -1 do
		const material = active_list[i]
		if (eggs[material.EggType] or 0) <= 0 then
			continue
		end

		const name = material.Name
		if (POTION_OVERRIDES[name] and (potion or smoothie)) or (SMOOTHIE_ONLY[name] and smoothie) then
			continue
		end
		const last = if times then times[name] else nil

		const elapsed = if last then now - last else math.huge
		local use = false

		if name == "Gumdrops" and elapsed > 2.5 then
			use = (options and options.Gumdrops) or GetBuffInfo("Unlimited Gumdrops") ~= nil
		elseif name == "Stinger" and options then
			use = (options.Stingers and elapsed > 29) or (options.StarSaw and has_star_saw and elapsed > 10)
		elseif name == "Enzymes" and options then
			use = options.Enzymes and elapsed > 600
		elseif name == "Oil" and options then
			use = options.Oil and elapsed > 600
		end

		if not use and use_config and StateConfig[material.Enabled] then
			const saved = StateConfig[material.Interval]
			const interval = if type(saved) == "number" then saved else material.DefaultInterval

			const interval_seconds = interval * material.Seconds
			use = if StateConfig[material.UseAfterInterval] then elapsed >= interval_seconds else nil

			if not use then
				-- stylua: ignore
				const star_saw = name == "Stinger" and has_star_saw
					and StateConfig[material.StarSaw] == true

				const when_pop = StateConfig[material.Pop] == true
				const when_scorch = StateConfig[material.Scorch] == true
				const when_gummy = StateConfig[material.Gummy] == true

				if
					elapsed >= (if star_saw then 10 else interval_seconds)
					and (star_saw or when_pop or when_scorch or when_gummy)
				then
					if pop == nil then
						pop = GetBuffInfo("Pop Star Aura") ~= nil
						scorch = GetBuffInfo("Scorching Star Aura") ~= nil
						gummy = GetBuffInfo("Gummy Star Aura") ~= nil
					end

					if star_saw then
						use = pop or scorch or gummy
					elseif (when_pop and pop) or (when_scorch and scorch) or (when_gummy and gummy) then
						use = not has_item_buff(name)
					end
				end
			end
		end

		if use then
			const console = State.Console
			if console then
				console.Log("Using material:", name)
			end

			const ok_use = pcall(Remotes.Event.PlayerActivesCommand, { Name = name })
			if ok_use then
				if name == "Super Smoothie" then smoothie = true end
				if name == "Purple Potion" then potion = true end
				if times then times[name] = now end
			end
		end
	end

	return true
end

return {
	List = List,
	EggType = EggType,
	ConfigPrefix = ConfigPrefix,
	Run = Run,
}
