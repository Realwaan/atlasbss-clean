const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Items = require("@s/listeners/state").Items
const Field = require("@s/movement/field")
const Move = require("@s/movement").Move
const Tween = require("@s/movement/tween")
const Services = require("@s/services")
const BossLoot = require("@s/features/boss_loot")
const CombatKite = require("@s/features/combat_kite")

const UP_3 = Vector3.new(0, 3, 0)
local daily_kills = 0
local daily_day: string? = nil
local consecutive_defeats = 0

const function sync_day()
	const d = os.date("!*t") :: { year: number, yday: number }
	const tag = `{d.year}-{d.yday}`
	if daily_day ~= tag then
		daily_day = tag
		daily_kills = 0
	end
end

const function parse_windy_level(name: string): number
	const m = string.match(name, "%d+")
	return if m then (tonumber(m) or 1) else 1
end

const function should_fight_windy(level: number): boolean
	if StateConfig["windy"] ~= true then
		return false
	end
	sync_day()
	const max_kills = if type(StateConfig["windy_max_kills"]) == "number" then StateConfig["windy_max_kills"] else 5
	if daily_kills >= max_kills then
		return false
	end
	if StateConfig["windy_degrade"] == true and consecutive_defeats >= 3 then
		return false
	end
	const min_lvl = if type(StateConfig["windy_min"]) == "number" then StateConfig["windy_min"] else 1
	const max_lvl = if type(StateConfig["windy_max"]) == "number" then StateConfig["windy_max"] else 25
	return level >= min_lvl and level <= max_lvl
end

const function find_active_windy(): (Instance?, Vector3?, number, string?)
	for model in Items.WindyMob do
		if model and model.Parent then
			const root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
			if root and root:IsA("BasePart") then
				const lvl = parse_windy_level(model.Name)
				return model, root.Position, lvl, Field.Find(root.Position)
			end
		end
	end

	const npcs = if workspace then workspace:FindFirstChild("NPCBees") else nil
	if npcs then
		for _, child in npcs:GetChildren() do
			if string.find(child.Name, "Windy", 1, true) then
				const pos = if child:IsA("BasePart")
					then child.Position
					elseif child:IsA("Model") and child.PrimaryPart then child.PrimaryPart.Position
					else nil
				if pos then
					return child, pos, parse_windy_level(child.Name), Field.Find(pos)
				end
			end
		end
	end
	return nil, nil, 0, nil
end

const function maybe_donate_cloud_vials(): boolean
	if StateConfig["vials_donate"] ~= true or StateConfig["toys_enabled"] ~= true then
		return false
	end
	const ok, cache = pcall(Remotes.Cache)
	if not ok or type(cache) ~= "table" or type(cache.Eggs) ~= "table" then
		return false
	end
	const vials = cache.Eggs["CloudVial"] or 0
	const min_vials = if type(StateConfig["vials_min"]) == "number" then StateConfig["vials_min"] else 5
	if vials < min_vials then
		return false
	end

	const last = if type(Remotes.StatTools) == "table" and type(Remotes.StatTools.GetLastCooldownTime) == "function"
		then Remotes.StatTools.GetLastCooldownTime(cache, "WindShrine")
		else nil
	const now = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()
	if type(last) == "number" and (now - last) < 3600 then
		return false
	end

	const npcs = if workspace then workspace:FindFirstChild("NPCs") else nil
	const shrine = if npcs then npcs:FindFirstChild("Wind Shrine") else nil
	const platform = if shrine then shrine:FindFirstChild("Platform") else nil
	if not platform or not platform:IsA("BasePart") then
		return false
	end

	if State.Console then
		State.Console.Status(true, `Donating {vials} Cloud Vial(s) to Wind Shrine`)
	end
	if not Move(platform.Position + Vector3.new(0, 3, 0), "Wind Shrine") then
		return false
	end
	pcall(Remotes.Event.WindShrineDonation, "CloudVial", math.min(vials, 10))
	pcall(Remotes.Event.WindShrineTrigger)
	task.wait(0.8)
	return true
end

const function find_hidden_windy_cloud(): (Vector3?, string?)
	const clouds = if workspace then workspace:FindFirstChild("Clouds") else nil
	if not clouds then
		return nil, nil
	end
	for _, cloud in clouds:GetChildren() do
		const is_windy = string.find(cloud.Name, "Windy", 1, true) ~= nil
			or cloud:FindFirstChild("WindyCloud", true) ~= nil
		if is_windy then
			const part = if cloud:IsA("BasePart") then cloud else cloud:FindFirstChildWhichIsA("BasePart")
			if part then
				const fname = Field.Find(part.Position)
				if fname and Field.FieldNames[fname] then
					return part.Position, fname
				end
			end
		end
	end
	return nil, nil
end

Manager.Add("windy", function()
	if StateConfig["windy"] ~= true and StateConfig["vials_donate"] ~= true then
		Manager.EnabledTasks.windy = nil
		return true
	end

	if maybe_donate_cloud_vials() then
		return true
	end

	if StateConfig["windy"] ~= true then
		return true
	end

	const model, pos, lvl, field_name = find_active_windy()
	if not model or not pos then
		const cloud_pos, cloud_field = find_hidden_windy_cloud()
		if cloud_pos and cloud_field then
			if State.Console then
				State.Console.Status(true, `Waking Windy Bee cloud ({cloud_field})`)
			end
			Move(cloud_pos + UP_3, `Windy Cloud ({cloud_field})`)
			task.wait(0.8)
		end
		return true
	end
	if not should_fight_windy(lvl) then
		return true
	end

	if State.Console then
		State.Console.Status(true, `Fighting Windy Bee (Lvl {lvl}{if field_name then ` — {field_name}` else ""})`)
	end
	if not Move(pos + UP_3, field_name or "Windy Bee") then
		return false
	end

	const zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
	const zone = if field_name and zones then zones:FindFirstChild(field_name) else nil
	const bounds = if zone and zone:IsA("BasePart") then CombatKite.GetFieldBounds(zone, 4) else nil
	const windy_spec = CombatKite.GetMobSpec("Windy")
	const deadline = os.clock() + 60
	local angle = 0
	local cached_root: BasePart? = nil
	local last_pos = pos
	local windy_yaw: number? = if State.Root then CombatKite.GetRootYaw(State.Root) else nil
	local failed = true
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not model.Parent then
			sync_day()
			daily_kills += 1
			consecutive_defeats = 0
			failed = false
			BossLoot.Sweep(last_pos, 55, 10, 1.2, bounds, "Windy Bee")
			break
		end
		const root = State.Root
		const hum = State.Humanoid
		if not root or not hum or hum.Health <= 0 then
			break
		end
		if not cached_root or not cached_root.Parent then
			const r = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
			cached_root = if r and r:IsA("BasePart") then r else nil
		end
		const center = if cached_root then cached_root.Position else pos
		last_pos = center
		const use_tween = StateConfig["tween_enabled"] == true
		const spd = math.clamp(if type(StateConfig["tween_speed"]) == "number" then StateConfig["tween_speed"] else 36, 16, 36)
		const dt = if use_tween and Tween and Tween.WaitVisualStep
			then math.clamp(Tween.WaitVisualStep(), 1 / 240, 0.08)
			elseif Services.RunService and Services.RunService.PreRender
				then math.clamp(Services.RunService.PreRender:Wait() or 1 / 60, 1 / 240, 0.08)
				else (task.wait(0.05) and 0.05 or 0.05)
		angle += dt * 1.15
		const target = CombatKite.ComputeKiteStep(root.Position, center, bounds, windy_spec, angle, center, nil, false)
		windy_yaw = CombatKite.StepMove(hum, root, target, dt, use_tween, spd, windy_yaw, Tween, 10.0)
	end
	if failed and not Context.Cancelled and State.Active then
		consecutive_defeats += 1
	end
	if State.Humanoid then
		pcall(function()
			State.Humanoid:Move(Vector3.zero, false)
		end)
	end
	return true
end)

if StateConfig["windy"] == true or StateConfig["vials_donate"] == true then
	Manager.EnabledTasks.windy = true
end

return {
	ShouldFightWindy = should_fight_windy,
	ParseWindyLevel = parse_windy_level,
	MaybeDonateCloudVials = maybe_donate_cloud_vials,
	ResetCounters = function()
		daily_kills = 0
		consecutive_defeats = 0
	end,
}