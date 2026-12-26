const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Items = require("@s/listeners/state").Items
const Field = require("@s/movement/field")
const Move = require("@s/movement").Move
const WalkTo = require("@s/movement/walk").WalkTo
const BossLoot = require("@s/features/boss_loot")

const VICIOUS_FIELDS = {
	"Pepper Patch",
	"Mountain Top Field",
	"Cactus Field",
	"Rose Field",
	"Spider Field",
	"Clover Field",
}

const UP_3 = Vector3.new(0, 3, 0)
local last_kill_utc_day: string? = nil

const function get_utc_day(): string
	const d = os.date("!*t") :: { year: number, yday: number }
	return `{d.year}-{d.yday}`
end

const function has_done_daily_vicious(cache: any): boolean
	if type(cache) == "table" and type(cache.MonsterTimes) == "table" then
		const t = cache.MonsterTimes["ViciousDaily"] or cache.MonsterTimes["Vicious Bee"]
		if type(t) == "number" then
			const now = if workspace and type(workspace.GetServerTimeNow) == "function"
				then workspace:GetServerTimeNow()
				else os.time()
			if (now - t) < 86400 and os.date("!*t", math.floor(t)).yday == os.date("!*t", math.floor(now)).yday then
				return true
			end
		end
	end
	return last_kill_utc_day == get_utc_day()
end

const function should_fight_vicious(info: { Lvl: number, Gifted: boolean, Field: string }, cache: any): boolean
	if StateConfig["vicious"] ~= true then
		return false
	end
	const min_lvl = if type(StateConfig["vicious_min"]) == "number" then StateConfig["vicious_min"] else 1
	const max_lvl = if type(StateConfig["vicious_max"]) == "number" then StateConfig["vicious_max"] else 12
	if info.Lvl < min_lvl or info.Lvl > max_lvl then
		return false
	end
	if StateConfig["vicious_gifted"] == true and not info.Gifted then
		return false
	end
	if StateConfig["vicious_daily"] == true and has_done_daily_vicious(cache) then
		if not (StateConfig["vicious_ignore"] == true and info.Gifted) then
			return false
		end
	end
	return true
end

const function find_hidden_spike(): (Vector3?, string?)
	const particles = if workspace then workspace:FindFirstChild("Particles") else nil
	if not particles then
		return nil, nil
	end
	for _, inst in particles:GetChildren() do
		if inst.Name == "Vicious" and inst:IsA("BasePart") then
			const fname = Field.Find(inst.Position)
			if fname then
				return inst.Position, fname
			end
		end
	end
	return nil, nil
end

Manager.Add("vicious", function()
	if StateConfig["vicious"] ~= true then
		Manager.EnabledTasks.vicious = nil
		return true
	end

	const info = Items.Vicious
	if not info or not info.Instance or not info.Instance.Parent then
		-- Check for hidden night stinger spike if daily not satisfied
		const spike_pos, spike_field = find_hidden_spike()
		if spike_pos and spike_field then
			if State.Console then
				State.Console.Status(true, `Triggering Vicious Bee spike ({spike_field})`)
			end
			Move(spike_pos + UP_3, `Vicious Spike ({spike_field})`)
			task.wait(0.8)
		else
			Manager.EnabledTasks.vicious = nil
		end
		return true
	end

	const ok_c, cache = pcall(Remotes.Cache)
	if not should_fight_vicious(info, if ok_c then cache else nil) then
		return true
	end

	if State.Console then
		const tag = if info.Gifted then "Gifted Vicious Bee" else "Vicious Bee"
		State.Console.Status(true, `Fighting {tag} (Lvl {info.Lvl} — {info.Field})`)
	end

	const zones = if workspace then workspace:FindFirstChild("FlowerZones") else nil
	const zone = if zones then zones:FindFirstChild(info.Field) else nil
	if zone and zone:IsA("BasePart") then
		if not Move(zone.Position + UP_3, info.Field) then
			return false
		end
	end

	const deadline = os.clock() + 90
	local angle = 0
	local last_pos = if zone and zone:IsA("BasePart") then zone.Position + UP_3 else State.Root.Position
	while os.clock() < deadline and State.Active and not Context.Cancelled do
		if not Items.Vicious or not info.Instance or not info.Instance.Parent then
			last_kill_utc_day = get_utc_day()
			BossLoot.Sweep(last_pos, 55, 10, 1.2, nil, if info.Gifted then "Gifted Vicious Bee" else "Vicious Bee")
			return true
		end
		const center = if info.Root and info.Root.Parent then info.Root.Position else State.Root.Position
		last_pos = center
		angle += 1.0
		const target = Vector3.new(center.X + math.cos(angle) * 18, center.Y, center.Z + math.sin(angle) * 18)
		WalkTo(State.Humanoid, State.Root, target, 4)
		task.wait(0.25)
	end

	return true
end)

return {
	ViciousFields = VICIOUS_FIELDS,
	ShouldFightVicious = should_fight_vicious,
	FindHiddenSpike = find_hidden_spike,
}