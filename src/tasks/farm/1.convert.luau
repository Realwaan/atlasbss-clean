const Types = require("@s/types")
const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State
const ConfigValues = Config.Values

const Remotes = require("@s/remotes")
const Cache = Remotes.Cache

const Shops = require("@s/movement/shops")
const Materials = require("@s/features/materials").Run
const FindField = require("@s/movement/field").Find
const Equip = require("@s/features/equipment").Equip
const Move = require("@s/movement").Move
const Tween = require("@s/movement/tween")
const GlideTo = Tween.GlideTo
const HoldAt = Tween.HoldAt
const WalkTo = require("@s/movement/walk").WalkTo

const FESTIVE_GIFT_ICON = "1874564120"
const FESTIVE_RANGE_SQ = 45 * 45
const UP_3 = Vector3.new(0, 3, 0)
const TICKET_CONVERTERS = { "Instant Converter", "Instant Converter B", "Instant Converter C" }

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const WaitWhile = Services.WaitWhile
const RunService = Services.RunService
const Heartbeat = RunService.Heartbeat
const Player = Services.LocalPlayer

local festive_ray_params: RaycastParams? = nil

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

	const rpos = root.Position
	const sdx, sdy, sdz = spawn_pos.X - rpos.X, spawn_pos.Y - rpos.Y, spawn_pos.Z - rpos.Z
	if (not last or now - last > 180) and (sdx * sdx + sdy * sdy + sdz * sdz) > 81 then
		Remotes.Event.PlayerActivesCommand({
			Name = "Whirligig",
		})

		const sx, sz = spawn_pos.X, spawn_pos.Z
		const function fn()
			if Context.Cancelled or Context.Cancelled2 then
				return false
			end

			const p = root.Position
			const dx = sx - p.X
			const dz = sz - p.Z
			return dx * dx + dz * dz >= 81
		end

		if not WaitWhile(fn, 4) or Context.Cancelled or Context.Cancelled2 then
			return false
		end
	end

	return true
end

const function has_active_balloon(cache: any): boolean
	const hb = if type(cache) == "table" then cache.HiveBalloon else nil
	if type(hb) ~= "table" then
		return false
	end
	return type(hb.Pollen) ~= "number" or hb.Pollen > 0
end

const function hive_target_pos(platform: any): Vector3
	if platform then
		const pad = if typeof(platform) == "Instance" and type(platform.FindFirstChild) == "function"
			then platform:FindFirstChild("Platform")
			elseif type(platform) == "table" and type(platform.FindFirstChild) == "function" then platform:FindFirstChild("Platform")
			else nil
		if pad and (pad.Position ~= nil) then
			return pad.Position + UP_3
		end
	end
	return Player.SpawnPos.Value.Position
end

const function should_convert_balloon_with_bag(): boolean
	if not StateConfig.convert_balloon_bag then
		return false
	end
	if not StateConfig.convert_balloon_bloat then
		return true
	end

	const tile = Remotes.GetBuffTile("Bubble Bloat")
	if not tile then
		return false
	end
	-- Primary check: real BSS BuffDefs MaxDur = 9000 (2.5h), works even with Hide BSS UI
	if type(tile.TimerStart) == "number" and type(tile.TimerDur) == "number" then
		const now = if workspace and type(workspace.GetServerTimeNow) == "function"
			then workspace:GetServerTimeNow()
			else os.time()
		const rem = tile.TimerDur - (now - tile.TimerStart)
		if rem >= 9000 * 0.8 then
			return true
		end
	end
	const bg = if tile.Obj then tile.Obj:FindFirstChild("BG") else nil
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

const function prepare_balloon(
	instant: boolean?,
	character: Model,
	times: Types.CacheNumberMap?,
	hive_pos: Vector3?
): "balloon" | "restart"
	if
		instant
		and StateConfig.convert_honey_mask
		and not character:FindFirstChild("Honey Mask")
		and not Equip("Honey Mask")
	then
		return "restart"
	end

	const root = State.Root
	local near_hive = false
	if root and hive_pos then
		const dx, dz = root.Position.X - hive_pos.X, root.Position.Z - hive_pos.Z
		near_hive = (dx * dx + dz * dz) <= 144
	end
	if not near_hive then
		if StateConfig.convert_reset then
			reset()
		elseif instant and StateConfig.convert_instant and StateConfig.convert_allowed_instants.Whirligig then
			whirligig(times or Cache().PlayerActiveTimes)
		end
	end

	return "balloon"
end

const function try_instant_convert(times: Types.CacheNumberMap, now: number, character: Model, cache: any?): boolean
	const allowed = StateConfig.convert_allowed_instants
	if type(allowed) ~= "table" then
		return false
	end

	local toys_cached: Instance? = nil
	local toys_checked = false
	const function get_toys(): Instance?
		if not toys_checked then
			toys_checked = true
			toys_cached = if workspace then workspace:FindFirstChild("Toys") else nil
		end
		return toys_cached
	end

	-- 1. Honey Wreath (Beesmas toy, optional Honey Mask swap)
	if allowed["Honey Wreath"] == true and Remotes.IsBeesmas then
		const toys = get_toys()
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
				if Move(platform.Position + UP_3, "Honey Wreath") then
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
		const c = cache or Cache()
		const count = if c and type(c.Eggs) == "table" then (c.Eggs["Micro-Converter"] or 0) else 0
		if count > 0 and (not times["Micro-Converter"] or now - times["Micro-Converter"] > 5) then
			pcall(Remotes.Event.PlayerActivesCommand, { Name = "Micro-Converter" })
			task.wait(0.35)
			return true
		end
	end

	-- 3. Ticket Converters (Instant Converter / B / C)
	if allowed["Ticket Converters"] == true then
		const toys = get_toys()
		if toys then
			for _, cname in TICKET_CONVERTERS do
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
						if Move(platform.Position + UP_3, cname) then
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

const function should_convert(
	instant: boolean?,
	converting: boolean?,
	balloon_session: boolean?,
	hive_pos: Vector3?
): ("honey" | "balloon" | "restart")?
	if Context.Cancelled or Context.Cancelled2 then
		return nil
	end

	const bag_percentage = get_bag_percentage()
	const honey_at = StateConfig.convert_honey_at

	local cache: any = nil
	if not converting and bag_percentage < honey_at then
		if not StateConfig.convert_balloon then
			return nil
		end
		cache = Cache()
		if not has_active_balloon(cache) then
			return nil
		end
	end

	if instant and not cache then
		cache = Cache()
	end
	const times = if instant and cache then cache.PlayerActiveTimes else nil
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
		and bag_percentage >= honey_at
		and try_instant_convert(times, now, character, cache)
	then
		return nil
	end

	if converting and bag_percentage > 0 then
		return "honey"
	end

	local balloon = nil
	if StateConfig.convert_balloon then
		if not cache then
			cache = Cache()
		end
		if has_active_balloon(cache) then
			balloon = cache.HiveBalloon
		end
	end

	if converting and balloon and (balloon_session or should_convert_balloon_with_bag()) then
		return "balloon"
	end

	if balloon then
		const tile = Remotes.GetBuffTile("Balloon Blessing")
		const start = (if tile then tile.TimerStart else nil) or Remotes.GetBuffInfo("Balloon Blessing")
		const dur = if tile and tile.TimerStart == start and type(tile.TimerDur) == "number" and tile.TimerDur > 0
			then tile.TimerDur
			else 3600
		if not start or dur - (now - start) <= StateConfig.convert_balloon_at * 60 then
			return prepare_balloon(instant, character, times, hive_pos)
		end
	end

	if StateConfig.convert_wait and (not lastfull or os.clock() - lastfull < StateConfig.convert_wait_time) then
		return nil
	end

	if (balloon or StateConfig.convert_honey) and bag_percentage >= honey_at then
		local can_convert = not StateConfig.convert_field
			or lastfull == 0
			or (State.FieldName ~= nil and FindField(root.Position) == State.FieldName)
		if not can_convert then
			const rp = root.Position
			const mp = Shops.MasterRoomShop
			const dx, dy, dz = rp.X - mp.X, rp.Y - mp.Y, rp.Z - mp.Z
			can_convert = (dx * dx + dy * dy + dz * dz) < 400
		end
		if can_convert then
			if balloon and should_convert_balloon_with_bag() then
				return prepare_balloon(instant, character, times, hive_pos)
			end

			if StateConfig.convert_honey and not Remotes.GetBuffInfo("Festive Blessing") then
				if StateConfig.convert_reset then
					reset()
				end

				return "honey"
			end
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
	const hive_pos = hive_target_pos(platform)
	const item = should_convert(true, phase.Value ~= "Idle", false, hive_pos)

	if not item and not rbc then
		return true
	elseif item == "restart" then
		return false
	end

	const console = assert(State.Console)
	console.Status(true, "Converting", if rbc then "honey for rbc" else item)
	const balloon_session = item == "balloon"

	while should_convert(nil, true, balloon_session, hive_pos) and Heartbeat:Wait() do
		if not Move(hive_pos, "Hive") then
			return false
		end
		-- Ensure XZ <= 8 studs from platform (BSS nearHive checks dot <= 100 / 10 studs)
		if State.Root then
			const dx, dz = State.Root.Position.X - hive_pos.X, State.Root.Position.Z - hive_pos.Z
			if (dx * dx + dz * dz) > 64 then
				local glided = false
				if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true then
					glided = GlideTo(hive_pos, ConfigValues["tween_speed"], nil, nil, false)
				end
				const rdx = State.Root.Position.X - hive_pos.X
				const rdz = State.Root.Position.Z - hive_pos.Z
				if not glided or (rdx * rdx + rdz * rdz) > 64 then
					WalkTo(State.Humanoid, State.Root, hive_pos, 4)
				end
			end
		end

		--[[ if webhook.hourstart and webhook.laststatus ~= 2 and (atlas.webhook.graph or atlas.webhook.dashboard) then
			webhook.graph.status_changes[tostring(os.time() - webhook.hourstart)] = 2
			webhook.laststatus = 2
		end ]]

		if StateConfig.convert_balloon and StateConfig.convert_enzymes and has_active_balloon(Cache()) then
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
				const rpos = if State.Root then State.Root.Position else nil
				const dist_xz = if rpos
					then math.floor(math.sqrt((rpos.X - hive_pos.X) ^ 2 + (rpos.Z - hive_pos.Z) ^ 2) * 10) / 10
					else -1
				const hb = Cache().HiveBalloon
				const hb_info = if type(hb) == "table" then tostring(hb.Pollen) else tostring(hb)
				console.Error(`Failed to press convert button (dist={dist_xz}, phase={tostring(phase.Value)}, hb={hb_info})`)
			end
		end

		if StateConfig.convert_festive_gift then
			const collectibles = if workspace then workspace:FindFirstChild("Collectibles") else nil
			const root = State.Root
			if collectibles and root then
				const root_pos = root.Position
				const rx, ry, rz = root_pos.X, root_pos.Y, root_pos.Z
				for _, tok in collectibles:GetChildren() do
					if tok:IsA("BasePart") and tok.Transparency < 0.9 then
						const tok_pos = tok.Position
						const dx, dy, dz = tok_pos.X - rx, tok_pos.Y - ry, tok_pos.Z - rz
						if dx * dx + dy * dy + dz * dz <= FESTIVE_RANGE_SQ then
							const front = tok:FindFirstChild("FrontDecal")
							const tex = if front and front:IsA("Decal") then front.Texture else ""
							if string.find(tex, FESTIVE_GIFT_ICON, 1, true) then
								local rp = festive_ray_params
								if not rp then
									rp = RaycastParams.new()
									rp.FilterType = Enum.RaycastFilterType.Exclude
									festive_ray_params = rp
								end
								rp.FilterDescendantsInstances = { State.Character, collectibles }
								const blocked = workspace:Raycast(root_pos, Vector3.new(dx, dy, dz), rp)
								if not blocked then
									if ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true then
										const gift_done = function(): boolean
											return Context.Cancelled == true or tok.Parent == nil or tok.Transparency >= 0.9
										end
										if GlideTo(tok_pos, ConfigValues["tween_speed"], gift_done, nil, false) then
											HoldAt(tok_pos, 0.28, gift_done, true)
										end
									else
										WalkTo(State.Humanoid, root, tok_pos, 4)
										task.wait(0.3)
									end
									break
								end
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
		return not Context.Cancelled and not Context.Cancelled2
	end, 5)

	return not Context.Cancelled and not Context.Cancelled2
end, true, { "ComboField", "IgnoreField", "IgnoreConvert" })

Manager.EnabledTasks.convert = true
return nil
