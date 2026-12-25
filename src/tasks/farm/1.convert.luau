const Types = require("@s/types")
const Manager = require("@s/core/manager")
const StateConfig = require("@s/core/config").State

const Remotes = require("@s/remotes")
const Cache = Remotes.Cache

const Shops = require("@s/movement/shops")
const Materials = require("@s/features/materials").Run
const FindField = require("@s/movement/field").Find
const Equip = require("@s/features/equipment").Equip
const Move = require("@s/movement").Move
const WalkTo = require("@s/movement/walk").WalkTo

const FESTIVE_GIFT_ICON = "1874564120"

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const WaitWhile = Services.WaitWhile
const RunService = Services.RunService
const Player = Services.LocalPlayer

local lastfull: number?
const function get_bag_percentage(): number
	const pollen = Player.CoreStats.Pollen.Value
	const capacity = Player.CoreStats.Capacity.Value
	if capacity <= 0 then
		return 0
	end
	const percentage = pollen / capacity * 100

	if StateConfig.convert_wait then
		const honey_at = StateConfig.convert_honey_at

		if not lastfull and percentage >= math.min(honey_at, 95) then
			lastfull = os.clock()
		elseif percentage < honey_at then
			lastfull = nil
		end
	end

	return percentage
end

const function reset()
	if State.Humanoid then
		State.Humanoid.Health = 0
	end
	const wait_end = os.clock() + 10
	while State.Active and os.clock() < wait_end and (not State.Humanoid or State.Humanoid.Health <= 0) do
		task.wait(0.25)
	end
	task.wait(1)
end

const function whirligig(times: Types.CacheNumberMap): boolean
	const spawn_pos = Player.SpawnPos.Value.Position
	const root = State.Root

	const now = workspace:GetServerTimeNow()
	const last = times["Whirligig"]

	if (not last or now - last > 180) and (spawn_pos - root.Position).Magnitude > 9 then
		Remotes.Event.PlayerActivesCommand({
			Name = "Whirligig",
		})

		const function fn()
			if Context.Cancelled or Context.Cancelled2 then
				return false
			end

			const dx = spawn_pos.X - root.Position.X
			const dz = spawn_pos.Z - root.Position.Z
			const distance = dx * dx + dz * dz
			return distance >= 81
		end

		if not WaitWhile(fn, 4) or Context.Cancelled or Context.Cancelled2 then
			return false
		end
	end

	return true
end

const function should_convert_balloon_with_bag(): boolean
	if StateConfig.convert_balloon_bag then
		return true
	elseif not StateConfig.convert_balloon_bloat then
		return false
	end

	const tile = Remotes.GetBuffTile("Bubble Bloat")
	const bg = if tile then tile.Obj:FindFirstChild("BG") else nil
	const bar = if bg then bg:FindFirstChild("Bar") else nil
	return bar ~= nil and bar:IsA("Frame") and bar.Size.Y.Scale > 0.8
end

const function try_field_converter(
	times: Types.CacheNumberMap,
	bag_percentage: number,
	now: number,
	root: BasePart
): boolean
	if
		not (StateConfig.convert_honey and bag_percentage >= StateConfig.convert_honey_at)
		or Remotes.GetBuffInfo("Festive Blessing")
	then
		return false
	end

	const snowflake = StateConfig.convert_snowflake
		and bag_percentage >= StateConfig.convert_snowflake_at
		and (not times["Snowflake"] or now - times["Snowflake"] > 3)

	const coconut = StateConfig.convert_coconut_stand
		and StateConfig.convert_coconut_use
		and bag_percentage >= StateConfig.convert_coconut_use_at
		and (not times["Coconut"] or now - times["Coconut"] > 10)

	const field = State.FieldName
	if not (snowflake or coconut) or not field or FindField(root.Position) ~= field then
		return false
	end

	if snowflake and not Remotes.GetBuffInfo("Cool Breeze") then
		Remotes.Event.PlayerActivesCommand({ Name = "Snowflake" })
		return true
	end

	if coconut then
		Remotes.Event.PlayerActivesCommand({ Name = "Coconut" })
		return true
	end

	return false
end

const function prepare_balloon(instant: boolean?, character: Model, times: Types.CacheNumberMap?): "balloon" | "restart"
	if
		instant
		and StateConfig.convert_honey_mask
		and not character:FindFirstChild("Honey Mask")
		and not Equip("Honey Mask")
	then
		return "restart"
	end

	if StateConfig.convert_reset then
		reset()
	elseif instant and StateConfig.convert_instant and StateConfig.convert_allowed_instants.Whirligig then
		whirligig(times or Cache().PlayerActiveTimes)
	end

	return "balloon"
end

const function try_instant_convert(times: Types.CacheNumberMap, now: number, character: Model): boolean
	const allowed = StateConfig.convert_allowed_instants
	if type(allowed) ~= "table" then
		return false
	end

	-- 1. Honey Wreath (Beesmas toy, optional Honey Mask swap)
	if allowed["Honey Wreath"] == true and Remotes.IsBeesmas then
		const toys = if workspace then workspace:FindFirstChild("Toys") else nil
		const wreath = if toys then toys:FindFirstChild("Honey Wreath") else nil
		const platform = if wreath then wreath:FindFirstChild("Platform") else nil
		if wreath and platform and platform:IsA("BasePart") then
			const ok_txt, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, wreath)
			const ready = ok_txt and color ~= "Red" and disabled ~= true
				and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true))
			if ready then
				const swapped = StateConfig.convert_honey_mask_wreath == true
					and not character:FindFirstChild("Honey Mask")
					and Equip("Honey Mask")
				if Move(platform.Position + Vector3.new(0, 3, 0), "Honey Wreath") then
					task.wait(0.2)
					pcall(Remotes.Button, "Toys", false, Player, wreath)
					task.wait(0.6)
				end
				if swapped and type(StateConfig.convert_default_mask) == "string" then
					Equip(StateConfig.convert_default_mask)
				end
				return true
			end
		end
	end

	-- 2. Micro-Converter
	if allowed["Micro Converter"] == true then
		const cache = Cache()
		const count = if cache and type(cache.Eggs) == "table" then (cache.Eggs["Micro-Converter"] or 0) else 0
		if count > 0 and (not times["Micro-Converter"] or now - times["Micro-Converter"] > 5) then
			pcall(Remotes.Event.PlayerActivesCommand, { Name = "Micro-Converter" })
			task.wait(0.35)
			return true
		end
	end

	-- 3. Ticket Converters (Instant Converter / B / C)
	if allowed["Ticket Converters"] == true then
		const toys = if workspace then workspace:FindFirstChild("Toys") else nil
		if toys then
			for _, cname in { "Instant Converter", "Instant Converter B", "Instant Converter C" } do
				const conv = toys:FindFirstChild(cname)
				const platform = if conv then conv:FindFirstChild("Platform") else nil
				if conv and platform and platform:IsA("BasePart") then
					const ok_txt, text, color, disabled = pcall(Remotes.Button, "Toys", true, Player, conv)
					if
						ok_txt
						and color ~= "Red"
						and disabled ~= true
						and (type(text) ~= "string" or not text:lower():find("cooldown", 1, true))
					then
						if Move(platform.Position + Vector3.new(0, 3, 0), cname) then
							task.wait(0.2)
							pcall(Remotes.Button, "Toys", false, Player, conv)
							task.wait(0.5)
							return true
						end
					end
				end
			end
		end
	end

	return false
end

const function should_convert(instant: boolean?, converting: boolean?): ("honey" | "balloon" | "restart")?
	if Context.Cancelled or Context.Cancelled2 then
		return nil
	end

	const bag_percentage = get_bag_percentage()
	const times = if instant then Cache().PlayerActiveTimes else nil
	const now = workspace:GetServerTimeNow()

	if times then
		const micro = times["Micro-Converter"]
		const coconut = times["Coconut"]

		if micro and now - micro < 5 or coconut and now - coconut < 10 then
			return nil
		end
	end

	const character = State.Character
	const root = State.Root

	if times and try_field_converter(times, bag_percentage, now, root) then
		return nil
	end

	if
		instant
		and (
			StateConfig.pop_star and (Remotes.GetBuffInfo("Pop Star Aura") or Remotes.GetBuffInfo("Tidal Surge"))
			or StateConfig.scorching and Remotes.GetBuffInfo("Scorching Star Aura")
			or StateConfig.gummy_star and Remotes.GetBuffInfo("Gummy Star Aura")
			or Remotes.GetBuffInfo("Festive Blessing")
		)
	then
		return nil
	end

	if
		instant
		and times
		and StateConfig.convert_honey
		and StateConfig.convert_instant
		and bag_percentage >= StateConfig.convert_honey_at
		and try_instant_convert(times, now, character)
	then
		return nil
	end

	if converting and bag_percentage > 0 then
		return "honey"
	end

	const balloon = if StateConfig.balloons then Cache().HiveBalloon else nil

	if converting and balloon and should_convert_balloon_with_bag() then
		return "balloon"
	end

	if balloon then
		const start = Remotes.GetBuffInfo("Balloon Blessing")
		if not start or 3600 - (now - start) <= StateConfig.convert_balloon_at * 60 then
			return prepare_balloon(instant, character, times)
		end
	end

	if StateConfig.convert_wait and (not lastfull or os.clock() - lastfull < StateConfig.convert_wait_time) then
		return nil
	end

	if
		(balloon or StateConfig.convert_honey)
		and bag_percentage >= StateConfig.convert_honey_at
		and (
			not StateConfig.convert_field
			or lastfull == 0
			or State.FieldName and FindField(root.Position) == State.FieldName
			or (root.Position - Shops.MasterRoomShop).Magnitude < 20
		)
	then
		if balloon and should_convert_balloon_with_bag() then
			return prepare_balloon(instant, character, times)
		end

		if StateConfig.convert_honey and not Remotes.GetBuffInfo("Festive Blessing") then
			if StateConfig.convert_reset then
				reset()
			end

			return "honey"
		end
	end

	return nil
end

local hive: typeof(workspace.Honeycombs.Hive1)?

Manager.Add("convert", function(context, rbc)
	if not hive then
		hive = Player.Honeycomb.Value
	end

	if not hive or (not rbc and not StateConfig.convert_honey and not StateConfig.convert_balloon) then
		return true
	end

	const phase = hive.Phase
	const platform = hive.Platform.Value
	const item = should_convert(true, phase.Value ~= "Idle")

	if not item and not rbc then
		return true
	elseif item == "restart" then
		return false
	end

	const console = assert(State.Console)
	console.Status(true, "Converting", if rbc then "honey for rbc" else item)

	while should_convert(nil, true) and RunService.Heartbeat:Wait() do
		if not Move(Player.SpawnPos.Value.Position, "Hive") then
			return false
		end

		--[[ if webhook.hourstart and webhook.laststatus ~= 2 and (atlas.webhook.graph or atlas.webhook.dashboard) then
			webhook.graph.status_changes[tostring(os.time() - webhook.hourstart)] = 2
			webhook.laststatus = 2
		end ]]

		if StateConfig.convert_balloon and StateConfig.convert_enzymes and Cache().HiveBalloon then
			Materials(context, { Skip = true, Enzymes = true })
		end

		if StateConfig.convert_cool_breeze and not Remotes.GetBuffInfo("Cool Breeze") then
			const times = Cache().PlayerActiveTimes
			const now = workspace:GetServerTimeNow()

			if not times["Snowflake"] or now - times["Snowflake"] > 3 then
				Remotes.Event.PlayerActivesCommand({
					Name = "Snowflake",
				})
			end
		end

		if platform and phase.Value == "Idle" then
			Remotes.Button("Hives", nil, Player, platform)

			WaitWhile(function()
				return phase.Value == "Idle"
			end, 2)

			if phase.Value == "Idle" then
				console.Error("Failed to press convert button")
			end
		end

		if StateConfig.convert_festive_gift then
			const collectibles = if workspace then workspace:FindFirstChild("Collectibles") else nil
			const root = State.Root
			if collectibles and root then
				const ray_params = RaycastParams.new()
				ray_params.FilterType = Enum.RaycastFilterType.Exclude
				ray_params.FilterDescendantsInstances = { State.Character, collectibles }
				for _, tok in collectibles:GetChildren() do
					if tok:IsA("BasePart") and tok.Transparency < 0.9 and (tok.Position - root.Position).Magnitude <= 45 then
						const front = tok:FindFirstChild("FrontDecal")
						const tex = if front and front:IsA("Decal") then front.Texture else ""
						if string.find(tex, FESTIVE_GIFT_ICON, 1, true) then
							const delta = tok.Position - root.Position
							const blocked = workspace:Raycast(root.Position, delta, ray_params)
							if not blocked then
								WalkTo(State.Humanoid, root, tok.Position, 4)
								task.wait(0.3)
								break
							end
						end
					end
				end
			end
		end

		WaitWhile(function()
			return not Context.Cancelled
		end, 1)
	end

	WaitWhile(function()
		return not Context.Cancelled
	end, 5)

	return not Context.Cancelled
end, true, { "ComboField", "IgnoreField", "IgnoreConvert" })

Manager.EnabledTasks.convert = true
return nil
