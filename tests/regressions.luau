-- Appended to the offline harness by run_tests.py. All files and HTTP requests are mocked.
local function check(name, fn)
	fn()
	print("[PASS] " .. name)
end

check("Config operations reject reserved and invalid names before touching files", function()
	ISFILE_CALLS = {}
	for _, bad in { "_secrets", "_autoload", "../other", "some/path", "x.json", "X.JSON", "a:b", " ", string.rep("x", 65) } do
		assert(not Utils.LoadConfig(bad))
		assert(not Utils.SaveToConfig(bad))
		assert(not Utils.DeleteConfig(bad))
		assert(not Utils.RenameConfig(bad, "valid"))
		assert(not Utils.DuplicateConfig(bad))
		assert(not Config.WriteConfig(bad, "{}"))
		assert(not Utils.ImportJSON("{}", bad))
	end
	assert(#ISFILE_CALLS == 0 and MockState.ActiveConfig == "default")
end)

check("Graph test checks the configured destination and reports HTTP errors", function()
	load_mod("ui_config_actions/8.webhook", "@s/ui_config_actions/8.webhook")
	local notices = {}
	MockState.Notify = function(_, message, options)
		table.insert(notices, {message, options.Type})
	end
	local destination = "https://discord.com/api/webhooks/234/GRAPH"
	Config.Set("webhook_graph_url", "", true)
	Config.RunAction("webhook_graph_test")
	assert(#requests == 0 and notices[1][2] == "error")
	Config.Set("webhook_graph_url", destination, true)
	Config.RunAction("webhook_graph_test")
	assert(#requests == 1 and requests[1].Url == destination and notices[2][2] == "success")
	response = { Success = false, StatusCode = 429, Body = "not for display" }
	Config.RunAction("webhook_graph_test")
	assert(notices[3][2] == "error" and notices[3][1] == "HTTP status 429")
	response = { Success = true, StatusCode = 204 }
	MockState.Notify = function() end
end)

local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			listeners[fn] = true
			return { Disconnect = function() listeners[fn] = nil end }
		end,
		Fire = function(_, ...)
			for fn in listeners do fn(...) end
		end,
	}
end

check("Disabled graph uploads and old socket messages are ignored", function()
	local services = MODS["@s/services"]
	services.Players = {}
	MODS["@s/tasks/main/30.follow"] = {}
	local socket = { OnMessage = signal(), OnClose = signal(), Send = function() end, Close = function() end }
	WebSocket = { connect = function() return socket end }
	local tasks = MODS["@s/core/tasks"]
	local previousAdd, previousWait = tasks.Add, task.wait
	tasks.Add = function(_, fn)
		assert(coroutine.resume(coroutine.create(fn)))
	end
	task.wait = coroutine.yield
	local toggle = load_mod("integrations/websocket", "@s/integrations/websocket")
	Config.Values.follow = "None"
	Config.Values.enable_websocket = true
	Config.Values.webhook_graph = false
	toggle(true)
	local before = #requests
	local msg = "gt\137PNG\r\n\26\nmock"
	socket.OnMessage:Fire(msg)
	assert(#requests == before)
	Config.Values.webhook_graph = true
	socket.OnMessage:Fire(msg)
	assert(#requests == before + 1 and requests[#requests].Url == Config.Values.webhook_graph_url)
	toggle(false)
	socket.OnMessage:Fire(msg)
	assert(#requests == before + 1)
	tasks.Add, task.wait = previousAdd, previousWait
end)

-- Use fresh config modules with the actual tab definitions instead of the small fixture above.
Config = load_mod("core/config", "@s/core/config")
MockState.SelectedProfile = { Username = "Tester", Autoload = "default", UserId = "1" }
local Autoload = load_mod("utils/autoload", "@s/utils/autoload")
Utils = load_mod("utils/config", "@s/utils/config")
MODS["@s/library/utils"] = { SettingsIcon = "", OriginalColor = { ToHex = function() return "ffffff" end } }
load_mod("ui_schema/builder", "@s/ui_schema/builder")
local tabs = {}
check("Production tabs build and generate unique defaults", function()
	for i = 1, 10 do
		for key in FILES do
			if key:match("^ui_schema/" .. i .. "%.") then
				table.insert(tabs, load_mod(key, "@s/" .. key))
			end
		end
	end
	assert(#tabs == 10)
	Config.GenerateDefaults(tabs)
	local seen = {}
	local function inspect(tab, group)
		for _, item in group.Children or {} do
			if item.Children then
				inspect(tab, item)
			elseif item.ID then
				assert(not seen[item.ID], "Duplicate control ID " .. item.ID)
				seen[item.ID] = true
				if item.Kind == "textbox" and item.Options and item.Options.Number then
					assert(type(Config.Defaults[item.ID]) == "number", item.ID)
				end
				print("CONTROL", tab.Title, item.ID)
			end
		end
	end
	for _, tab in tabs do inspect(tab, tab) end
end)

check("Numeric settings survive save and reload, legacy strings migrate, invalid fields reset", function()
	Config.Set("window_scale", 1.25, true)
	Config.Set("sprouts_amount", 7, true)
	Config.Set("field", "Rose Field", true)
	assert(Config.SaveConfig(true, true))
	Config.Set("window_scale", 1, true)
	Config.Set("sprouts_amount", 1, true)
	Config.Set("field", "Dandelion Field", true)
	assert(Utils.LoadConfig("default"))
	assert(Config.Values.window_scale == 1.25 and Config.Values.sprouts_amount == 7)
	assert(Config.Values.field == "Rose Field")
	assert(Utils.ImportJSON('{"window_scale":"0.8","sprouts_amount":"3","field":"Unknown"}'))
	assert(Config.Values.window_scale == 0.8 and Config.Values.sprouts_amount == 3)
	assert(Config.Values.field == "Dandelion Field")
end)

check("Sprout count initializes after autoload and updates on changes", function()
	MODS["@s/listeners/state"] = { Items = { Sprout = {} } }
	MODS["@s/movement/pathfinding"] = {}
	MODS["@s/tasks"] = {}
	local label
	Config.GetEvents("sprouts_left").Update = function(text) label = text end
	load_mod("tasks/main/13.sprouts", "@s/tasks/main/13.sprouts")
	assert(label == "Amount Left: 3")
	Config.Set("sprouts_amount", 5)
	assert(label == "Amount Left: 5")
end)

check("Config lifecycle keeps active profiles and private files intact", function()
	local secrets = VFS["atlas/_secrets.json"]
	assert(Utils.CreateConfig("Demo"))
	assert(Utils.LoadConfig("Demo"))
	assert(Autoload.Set())
	assert(Utils.RenameConfig("Demo", "Example"))
	assert(MockState.SelectedProfile.Autoload == "Example" and MockState.ActiveConfig == "Example")
	assert(not Utils.DeleteConfig("EXAMPLE"))
	assert(Utils.DuplicateConfig("Example"))
	assert(Utils.DuplicateConfig("Example") and MockState.SelectedConfig == "Example_copy2")
	assert(Utils.LoadConfig("default"))
	assert(Utils.DeleteConfig("Example"))
	assert(MockState.SelectedProfile.Autoload == "default")
	assert(VFS["atlas/_secrets.json"] == secrets)
end)

check("Cloud, leaf and sprout listeners follow toggles and disconnect cleanly", function()
	local items = MODS["@s/listeners/state"].Items
	items.Cloud, items.Leaves, items.Sparkles, items.AntFire = {}, {}, {}, {}
	local previous = workspace.FindFirstChild
	local sprout = {
		Name = "Sprout", IsA = function() return true end, Position = Vector3.new(-30,4,220),
		BrickColor = { Name = "Sage green" },
	}
	local folders = {}
	for _, name in {"Flowers", "Clouds", "Sprouts"} do
		folders[name] = {
			ChildAdded = signal(), ChildRemoved = signal(),
			DescendantAdded = signal(), DescendantRemoving = signal(),
			GetChildren = function() return if name == "Sprouts" then {sprout} else {} end,
		}
	end
	workspace.FindFirstChild = function(self, key) return folders[key] or previous(self, key) end
	local listeners = load_mod("core/listeners", "@s/core/listeners")
	MockManager.CancelTask2 = function() end
	for _, name in {"flowers", "clouds", "sprouts"} do
		local path = "listeners/events/" .. name
		load_mod(path, "@s/" .. path)
	end
	local saved_sync_stubs = {}
	for _, k in {"@s/features/face", "@s/listeners/events/balloons", "@s/listeners/events/alerts", "@s/listeners/events/passives", "@s/listeners/functions/blooms"} do
		saved_sync_stubs[k] = MODS[k]
		MODS[k] = function() end
	end
	load_mod("tasks/tabs/2.farming", "@s/tasks/tabs/2.farming")
	for k, v in pairs(saved_sync_stubs) do MODS[k] = v end
	assert(listeners.Get("clouds1") and not listeners.Get("sprouts1") and not listeners.Get("flowers1"))
	Config.Set("clouds", false)
	Config.Set("sprouts_enabled", true)
	Config.Set("leaves", true)
	assert(not listeners.Get("clouds1") and listeners.Get("sprouts1") and listeners.Get("flowers1"))
	assert(items.Sprout[sprout] and MockManager.EnabledTasks.sprouts and not Config.Values.sprouts_plant)
	local parent = { IsA = function() return true end }
	folders.Flowers.DescendantAdded:Fire({Name = "LeafBurst", Parent = parent})
	assert(items.Leaves[parent] and MockManager.EnabledTasks.leaves)
	Config.Set("leaves", false)
	Config.Set("sprouts_enabled", false)
	assert(not next(items.Sprout) and not next(items.Leaves))
	assert(not listeners.Get("flowers1") and not listeners.Get("sprouts1"))
	listeners.DisconnectAll()
	workspace.FindFirstChild = previous
end)

check("Unimplemented actions give feedback instead of silently doing nothing", function()
	local warning
	MockState.Notify = function(_, message, options) warning = options.Type end
	Config.RunAction("nonexistent_test_action")
	assert(warning == "warning")
	MockState.Notify = function() end
end)

check("Field refresh removes stale access while keeping the complete list", function()
	local count = 35
	MOCK_REMOTES.StatTools = { CountBees = function() return count end }
	workspace.FlowerZones = setmetatable({}, { __index = function()
		return { Position = Vector3.new(0,0,0), Size = Vector3.new(10,10,10), FindFirstChild = function() end }
	end })
	local fields = load_mod("movement/field", "@s/movement/field")
	fields.Load()
	assert(fields.FieldNames["Pepper Patch"] and #fields.AllFields == 17)
	count = 0
	fields.Load()
	assert(not fields.FieldNames["Pepper Patch"] and #fields.FieldSearch == 5 and #fields.AllFields == 17)
end)

check("Visual toggles preserve original visibility and clean up respawn listeners", function()
	local function character(part)
		return { GetDescendants = function() return {part} end }
	end
	local function part(alpha)
		return { LocalTransparencyModifier = alpha, IsA = function(_, kind) return kind == "BasePart" end }
	end
	local first, second, flower = part(0.2), part(0.6), part(0.4)
	local other = { UserId = 7, Character = character(first), CharacterAdded = signal() }
	local services = MODS["@s/services"]
	services.Players = {
		GetPlayers = function() return {MockPlayer, other} end,
		PlayerAdded = signal(), PlayerRemoving = signal(),
	}
	local oldFind = workspace.FindFirstChild
	workspace.FindFirstChild = function(self, key)
		if key == "Flowers" then return { GetChildren = function() return {flower} end } end
		return oldFind(self, key)
	end
	MockScreenGui.Enabled = false
	MockScreenGui.IsA = function(_, kind) return kind == "ScreenGui" end
	MODS["@s/movement/tween"] = MODS["@s/movement/tween"] or { TweenTo = function() return true end, GlideTo = function() return true end, HoldAt = function() return true end, ReleaseGlide = function() end }
	local listeners = load_mod("core/listeners", "@s/core/listeners")
	local settings = load_mod("ui_config_actions/9.settings", "@s/ui_config_actions/9.settings")
	settings.RestoreVisuals()
	assert(first.LocalTransparencyModifier == 0.2 and flower.LocalTransparencyModifier == 0.4)
	Config.Set("hide_other_players", true)
	Config.Set("hide_flowers", true)
	Config.Set("hide_bssui", true)
	assert(first.LocalTransparencyModifier == 1 and flower.LocalTransparencyModifier == 1)
	other.Character = character(second)
	other.CharacterAdded:Fire(other.Character)
	assert(second.LocalTransparencyModifier == 1)
	settings.RestoreVisuals()
	assert(not listeners.Get("hide_character_7") and not MockScreenGui.Enabled)
	assert(second.LocalTransparencyModifier == 0.6 and flower.LocalTransparencyModifier == 0.4)
end)

check("Night Memory Match checks NightPlatforms / ClockTime before running", function()
	local services = MODS["@s/services"]
	local clock_time = 12
	services.Lighting = setmetatable({}, {
		__index = function(_, k) return if k == "ClockTime" then clock_time else nil end,
	})
	local moon_step = {
		CanCollide = false,
		IsA = function(_, c) return c == "BasePart" end,
		FindFirstChild = function() return nil end,
	}
	local night_mm = {
		Name = "Night Memory Match",
		FindFirstChild = function(_, ch)
			if ch == "Platform" then return make_part(Vector3.new(-40, 80, 120)) end
			return nil
		end,
	}
	local oldFind = workspace.FindFirstChild
	workspace.FindFirstChild = function(self, key)
		if key == "Platforms" then
			return {
				FindFirstChild = function(_, p)
					if p == "NightPlatforms" then
						return { GetChildren = function() return { moon_step } end }
					end
					return nil
				end,
			}
		elseif key == "Toys" then
			return {
				FindFirstChild = function(_, tname)
					if tname == "Night Memory Match" then return night_mm end
					return nil
				end,
			}
		end
		return oldFind(self, key)
	end

	local old_mm = MODS["@s/features/memory_match"]
	local mm_runs = 0
	MODS["@s/features/memory_match"] = function()
		mm_runs += 1
		return true
	end
	local toys_mod = load_mod("tasks/main/25.toys", "@s/tasks/main/25.toys")
	MockState.Context.Cancelled = nil
	Config.Set("toys_enabled", true, true)
	Config.Set("memorymatch_night", true, true)

	-- Daytime: moon steps CanCollide=false -> skipped
	moon_step.CanCollide = false
	clock_time = 12
	assert(toys_mod.IsNightActive() == false)
	toy_button_calls = {}
	registered_tasks.toys(MockState.Context)
	for _, c in ipairs(toy_button_calls) do
		assert(c.obj ~= night_mm, "Night Memory Match ran during daytime!")
	end

	-- Nighttime: moon steps CanCollide=true -> activated
	moon_step.CanCollide = true
	clock_time = 22
	assert(toys_mod.IsNightActive() == true)
	toy_button_calls = {}
	registered_tasks.toys(MockState.Context)
	local activated = false
	for _, c in ipairs(toy_button_calls) do
		if not c.is_text and c.obj == night_mm then activated = true end
	end
	assert(activated and mm_runs == 1, "Night Memory Match failed to activate at nighttime")

	-- Fallback to Lighting.ClockTime when Platforms folder absent
	workspace.FindFirstChild = function(self, key)
		if key == "Platforms" then return nil end
		return oldFind(self, key)
	end
	clock_time = 14
	assert(toys_mod.IsNightActive() == false)
	clock_time = 20
	assert(toys_mod.IsNightActive() == true)
	workspace.FindFirstChild = oldFind
	MODS["@s/features/memory_match"] = old_mm
end)

check("Mock TweenTo checks duration, endpoint, final collision flag and pre-cancellation", function()
	local services = MODS["@s/services"]
	local saved_tween_mod = MODS["@s/movement/tween"]
	local saved_rs = services.RunService
	Vector3.zero = Vector3.new(0, 0, 0)
	local old_v3_new = Vector3.new
	Vector3.new = function(x, y, z)
		local v = old_v3_new(x, y, z)
		local mt = getmetatable(v)
		mt.__sub = function(a, b)
			local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
			return { X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }
		end
		return v
	end
	CFrame = { new = function(v) return { Position = v } end }
	Enum = { EasingStyle = { Linear = 1 }, EasingDirection = { Out = 1 } }
	TweenInfo = { new = function(dur, style, dir) return { Time = dur, EasingStyle = style, EasingDirection = dir } end }

	local last_info = nil
	services.TweenService = {
		Create = function(_, inst, info, props)
			last_info = info
			local done_cb
			return {
				Completed = { Connect = function(_, fn) done_cb = fn; return { Disconnect = function() end } end },
				Play = function()
					inst.Position = props.CFrame.Position
					if done_cb then done_cb() end
				end,
				Cancel = function() end,
			}
		end,
	}
	services.RunService = { Heartbeat = signal() }
	services.RunService.Heartbeat.Wait = function() end
	MODS["@s/movement/walk"].Stopped = function(h) return h.Health == 0 or MockState.Context.Cancelled == true end

	local char_part = { Parent = {}, CanCollide = true, IsA = function(_, c) return c == "BasePart" end }
	MockState.Character = { GetDescendants = function() return { char_part } end }
	MockState.Humanoid = { Health = 100, WalkSpeed = 28 }
	MockState.Root = make_part(Vector3.new(0, 5, 0))
	MockState.Context.Cancelled = nil

	local tween_mod = load_mod("movement/tween", "@s/movement/tween")
	Config.Set("tween_enabled", true, true)
	Config.Set("tween_speed", 100, true)
	assert(tween_mod.TweenTo(Vector3.new(100, 5, 0), 100) == true)
	assert(MockState.Root.Position.X == 100)
	assert(char_part.CanCollide == true)
	assert(last_info and math.abs(last_info.Time - 1.0) < 0.05)

	MockState.Context.Cancelled = true
	assert(tween_mod.TweenTo(Vector3.new(200, 5, 0), 100) == false)
	MockState.Context.Cancelled = nil

	-- Force tween works even when tween_enabled is false (used by 1-click Tween To Selected Field)
	Config.Set("tween_enabled", false, true)
	assert(tween_mod.TweenTo(Vector3.new(10, 5, 0), 100, true) == true)
	assert(MockState.Root.Position.X == 10)

	-- 1-click tween_to_field action + tween_farm auto-enables tween_enabled
	local settings = load_mod("ui_config_actions/9.settings", "@s/ui_config_actions/9.settings")
	Config.Set("field", "Rose Field", true)
	Config.RunAction("tween_to_field")
	assert(MockState.Root.Position.X == -325 and MockState.Root.Position.Y == 23.5, "tween_to_field did not reach Rose Field +3.5Y")
	Config.Set("tween_enabled", false, true)
	Config.Set("tween_farm", true)
	assert(Config.Values["tween_enabled"] == true, "Enabling tween_farm should auto-enable tween_enabled")
	Config.Set("tween_farm", false, true)
	Config.Set("tween_enabled", false, true)
	settings.RestoreVisuals()
	Vector3.new = old_v3_new
	services.RunService = saved_rs
	MODS["@s/movement/tween"] = saved_tween_mod
end)

check("Mock Heartbeat checks WalkSpeed update and restoration", function()
	local services = MODS["@s/services"]
	local hb = signal()
	services.RunService = { Heartbeat = hb, Set3dRenderingEnabled = function() end }
	MockState.Humanoid = { Health = 100, WalkSpeed = 28 }

	local listeners = load_mod("core/listeners", "@s/core/listeners")
	local settings = load_mod("ui_config_actions/9.settings", "@s/ui_config_actions/9.settings")
	Config.Set("walkspeed_value", 85)
	Config.Set("walkspeed_enabled", true)
	assert(MockState.Humanoid.WalkSpeed == 85 and listeners.Get("walkspeed_loop") ~= nil)

	-- Simulate BSS overwriting WalkSpeed; Heartbeat restores custom speed
	MockState.Humanoid.WalkSpeed = 30
	hb:Fire()
	assert(MockState.Humanoid.WalkSpeed == 85)

	-- Slider change updates live
	Config.Set("walkspeed_value", 95)
	assert(MockState.Humanoid.WalkSpeed == 95)

	-- Disabling restores original WalkSpeed and disconnects loop
	Config.Set("walkspeed_enabled", false)
	assert(MockState.Humanoid.WalkSpeed == 28 and listeners.Get("walkspeed_loop") == nil)
	settings.RestoreVisuals()
end)

check("HiveView anti-cheat guardrail warns on Tween & WalkSpeed Confirm prompts", function()
	local services = MODS["@s/services"]
	local has_hv = false
	local old_find = services.ReplicatedStorage.FindFirstChild
	services.ReplicatedStorage.FindFirstChild = function(_, name)
		if name == "HiveView" and has_hv then return { Name = "HiveView" } end
		return if old_find then old_find(services.ReplicatedStorage, name) else nil
	end
	local schema = load_mod("ui_schema/9.settings", "@s/ui_schema/9.settings")
	local movement_folder = schema.Children[1]
	local guarded = {}
	for _, item in movement_folder.Children do
		if item.ID == "tween_enabled" or item.ID == "tween_farm" or item.ID == "tween_to_field" or item.ID == "walkspeed_enabled" then
			assert(item.Options and type(item.Options.Confirm) == "function", "Missing Confirm guard on " .. item.ID)
			guarded[item.ID] = item.Options.Confirm
		end
	end
	assert(guarded.tween_enabled and guarded.tween_farm and guarded.tween_to_field and guarded.walkspeed_enabled)
	has_hv = false
	assert(not guarded.tween_enabled():find("WARNING: ReplicatedStorage.HiveView", 1, true))
	has_hv = true
	assert(guarded.tween_enabled():find("WARNING: ReplicatedStorage.HiveView", 1, true))
	services.ReplicatedStorage.FindFirstChild = old_find
end)

check("Milestone A: Badges, Puffshrooms, Planters presets/rewards, and Quests priority/safe RJ", function()
	local fld = MODS["@s/movement/field"]
	fld.FieldNames["Sunflower Field"] = true
	fld.FieldNames["Dandelion Field"] = true
	fld.FieldNames["Rose Field"] = true
	fld.FieldNames["Pine Tree Forest"] = true
	-- 1. Badges priority selection & blacklist
	local badges_mod = load_mod("tasks/main/27.badges", "@s/tasks/main/27.badges")
	local fake_cache = {
		Badges = { Sunflower = 4, Dandelion = 1, ["Rose"] = 5 },
		Totals = { ZonePollen = { ["Sunflower Field"] = 240_000_000, ["Dandelion Field"] = 20_000 } },
	}
	Config.Set("badges_bl", { ["Dandelion Field"] = false }, true)
	Config.Set("badges_prio", "Highest Level", true)
	assert(badges_mod.PickBadgeField(fake_cache) == "Sunflower Field")
	Config.Set("badges_prio", "Lowest Level", true)
	local low = badges_mod.PickBadgeField(fake_cache)
	assert(low ~= "Rose Field" and low ~= "Sunflower Field")
	Config.Set("badges_prio", "Lowest Pollen Needed", true)
	Config.Set("badges_bl", { ["Dandelion Field"] = true }, true)
	assert(badges_mod.PickBadgeField(fake_cache) ~= "Dandelion Field")

	-- 2. Puffshrooms filtering & priority
	local puff_mod = load_mod("tasks/main/14.puffshrooms", "@s/tasks/main/14.puffshrooms")
	Config.Set("puffs_enabled", true, true)
	Config.Set("puffs_min_lvl", 5, true)
	Config.Set("puffs_max_lvl", 20, true)
	Config.Set("puffs_min_time", 20, true)
	Config.Set("puffs_min_rarity", "Rare", true)
	Config.Set("puffs_high_lvl_priority", true, true)
	Config.Set("puffs_maintain", false, true)
	Config.Set("puffs_fields_bl", { ["Clover Field"] = true }, true)
	Config.Set("puffs_priority_fields", { ["Pine Tree Forest"] = true }, true)
	local picked = puff_mod.SelectBestPuffshroom({
		{ Field = "Sunflower Field", Rarity = "Common", RarityRank = 1, Level = 10, TimeLeft = 60, Position = Vector3.new(0, 0, 0) },
		{ Field = "Clover Field", Rarity = "Epic", RarityRank = 3, Level = 12, TimeLeft = 60, Position = Vector3.new(0, 0, 0) },
		{ Field = "Rose Field", Rarity = "Rare", RarityRank = 2, Level = 15, TimeLeft = 10, Position = Vector3.new(0, 0, 0) },
		{ Field = "Pine Tree Forest", Rarity = "Rare", RarityRank = 2, Level = 9, TimeLeft = 90, Position = Vector3.new(0, 0, 0) },
	})
	assert(picked and picked.Field == "Pine Tree Forest")

	-- 3. Planters Nectar presets & Monthly Wax rewards
	load_mod("ui_config_actions/5.planters", "@s/ui_config_actions/5.planters")
	Config.Set("planters_nectar_preset", "Blue")
	assert(Config.Values.planters_nectar_comforting == true and Config.Values.planters_nectar_comforting_p == 1)
	local planters_mod = load_mod("tasks/main/22.planters", "@s/tasks/main/22.planters")
	Config.Set("planters_rewards_enabled", true, true)
	Config.Set("planters_rewards_swirled", true, true)
	Config.Set("planters_rewards_swirled_p", { ["Red Clay Planter"] = true }, true)
	local r_disp, r_field = planters_mod.PickMonthlyRewardPlan({ Eggs = { ["Red ClayPlanter"] = 1 } }, {}, {})
	assert(r_disp == "Red Clay Planter" and r_field == "Rose Field")

	-- 4. Quests Bear Priority & Safe RJ
	local quests_mod = load_mod("tasks/main/20.quests", "@s/tasks/main/20.quests")
	Config.Set("quest_rj_bee_bl", { BasicBee = true }, true)
	assert(not quests_mod.IsBeeRJAllowed({ EL = "Basic", G = false }))
	assert(not quests_mod.IsBeeRJAllowed({ EL = "Bomber", G = true }))
	assert(not quests_mod.IsBeeRJAllowed({ EL = "Fuzzy", G = false }))
	assert(quests_mod.IsBeeRJAllowed({ EL = "Bomber", G = false }))
end)

check("Milestone B: Amulets evaluator, Vicious/Windy filters, and Ant Challenge pass checks", function()
	local amulets = load_mod("features/amulets", "@s/features/amulets")
	Config.Set("amulet_kb_old", true, true)
	local ok1 = amulets.EvaluateOffer("kb", { Type = "King Beetle Amulet", Stats = { Pollen = 10 } })
	assert(not ok1)
	Config.Set("amulet_kb_old", false, true)
	Config.Set("amulet_cfg_kb_min_stats", 2, true)
	Config.Set("amulet_cfg_kb_stats", { Pollen = true, ["Convert Rate"] = true }, true)
	assert(not amulets.EvaluateOffer("kb", { Type = "King Beetle Amulet", Stats = { Pollen = 10 } }))
	assert(amulets.EvaluateOffer("kb", { Type = "King Beetle Amulet", Stats = { Pollen = 10, ["Convert Rate"] = 20 } }))

	local vicious = load_mod("tasks/main/17.vicious", "@s/tasks/main/17.vicious")
	Config.Set("vicious", true, true)
	Config.Set("vicious_min", 5, true)
	Config.Set("vicious_max", 10, true)
	Config.Set("vicious_gifted", true, true)
	assert(not vicious.ShouldFightVicious({ Lvl = 8, Gifted = false, Field = "Rose Field" }, nil))
	assert(not vicious.ShouldFightVicious({ Lvl = 12, Gifted = true, Field = "Rose Field" }, nil))
	assert(vicious.ShouldFightVicious({ Lvl = 8, Gifted = true, Field = "Rose Field" }, nil))

	local windy = load_mod("tasks/main/19.windy", "@s/tasks/main/19.windy")
	windy.ResetCounters()
	Config.Set("windy", true, true)
	Config.Set("windy_min", 4, true)
	Config.Set("windy_max", 15, true)
	Config.Set("windy_max_kills", 5, true)
	assert(not windy.ShouldFightWindy(2))
	assert(windy.ShouldFightWindy(10))

	local ant = load_mod("tasks/main/21.ant", "@s/tasks/main/21.ant")
	Config.Set("ant", true, true)
	assert(ant.WantsAntChallenge())
	assert(not ant.HasAntPass({ Eggs = { AntPass = 0 } }))
	assert(ant.HasAntPass({ Eggs = { AntPass = 3 } }))
end)

check("Milestone C: Stickers safety, Beequips real potential/wax, Hive RJ/Mutation matching, Progression route", function()
	local stickers = load_mod("features/stickers", "@s/features/stickers")
	assert(not stickers.IsSafeDiscardSticker("Aries Star Sign"))
	assert(not stickers.IsSafeDiscardSticker("Bear Bee Voucher"))
	assert(stickers.IsSafeDiscardSticker("Simple Sun"))

	local beequips = load_mod("features/beequips", "@s/features/beequips")
	assert(beequips.ComputeRealPotential(0.92) == 4.6)
	assert(beequips.PredictWaxSummary(2, 5):find("3 left", 1, true))

	local hive = load_mod("features/hive", "@s/features/hive")
	Config.Set("hive_rj_stop_gifted", true, true)
	Config.Set("hive_rj_bee_types", { Buoyant = true }, true)
	Config.Set("hive_rj_rarity", { ["Any Mythic"] = true }, true)
	assert(hive.MatchesRJTarget({ EL = "Basic", G = true }))
	assert(hive.MatchesRJTarget({ EL = "Tadpole", G = false }))
	assert(not hive.MatchesRJTarget({ EL = "Bomber", G = false }))
	Config.Set("hive_mutations_types", { AbilityRate = true }, true)
	Config.Set("hive_mutations_min_val", 4, true)
	assert(hive.MatchesMutationTarget({ Mut = { "AbilityRate", 5 } }))
	assert(not hive.MatchesMutationTarget({ Mut = { "AttackAdd", 10 } }))

	local prog = load_mod("features/progression", "@s/features/progression")
	prog.ResetRoute()
	local step, missing, next_slot = prog.EvaluateNextStep({ Honeycomb = {}, Eggs = {} })
	assert(step and step.Name == "Porcelain Dipper" and #missing >= 1 and next_slot >= 1)
	local ok_imp = prog.ImportRoute("[]")
	assert(not ok_imp)
end)

check("Milestone D: RBC drafting/presets/Cog Amulet and Dashboard telemetry circuit breaker", function()
	local rbc = load_mod("features/rbc", "@s/features/rbc")
	rbc.ApplyPreset("Blue")
	assert(Config.Values.rbc_best_blue_field == "Pine Tree Forest" and Config.Values.rbc_blue_mask == "Diamond Mask")

	Config.Set("rbc_reroll_bees", true, true)
	Config.Set("rbc_reroll_bees_max", 2, true)
	local b_idx, b_reroll = rbc.PickBestBeeIndex({ { Type = "Basic" }, { Type = "Cool" } }, 0)
	assert(b_idx == nil and b_reroll == true)
	local b_idx2, b_reroll2 = rbc.PickBestBeeIndex({ { Type = "Basic" }, { Type = "Digital" } }, 0)
	assert(b_idx2 == 2 and b_reroll2 == false)

	Config.Set("rbc_preset", "Red", true)
	Config.Set("rbc_highest_cog", true, true)
	Config.Set("rbc_cog_convert", false, true)
	Config.Set("rbc_cog_max_round", 9, true)
	local q_idx, q_reroll = rbc.PickBestQuestIndex({
		{ Color = "Blue", Cogs = 20, HasConvert = true },
		{ Color = "Red", Cogs = 15, HasConvert = false },
	}, 5)
	assert(q_idx == 2 and q_reroll == false)

	Config.Set("rbc_cog_upgrades", true, true)
	assert(rbc.PickUpgradeIndex({ { "Firewall", 5 }, { "Cog Boost", 8 } }, 10) == 2)

	local amulets = load_mod("features/amulets", "@s/features/amulets")
	Config.Set("amulet_cog_old", true, true)
	assert(not amulets.EvaluateOffer("cog", { Type = "Supreme Cog Amulet", Stats = { Pollen = 10 } }))
	local extracted = amulets.ExtractAmuletFromRewards({
		{ Category = "Eggs", Type = "Ticket", Amount = 5 },
		{ Category = "Amulet", Type = "Supreme Star Amulet", Mods = {} },
	})
	assert(extracted and extracted.Type == "Supreme Star Amulet")

	local dash = load_mod("integrations/dashboard", "@s/integrations/dashboard")
	Config.Set("dashboard", true, true)
	Config.Set("dashboard_key", "TEST_KEY", true)
	response = { Success = false, StatusCode = 503 }
	assert(not dash.SendTelemetry())
	assert(not dash.SendTelemetry())
	assert(not dash.SendTelemetry())
	assert(Config.Values.dashboard == false, "Dashboard circuit breaker did not pause after 3 failures")
	response = { Success = true, StatusCode = 204 }
end)

check("Phase 1 (v1.9.0): Real BSS schemas (Honeycomb x/y, Amulet StatModifier/PlayerAbility, Star Toy, BeequipIDs, RBC real coords/Cogs/upgrades)", function()
	-- 1. Real BSS Honeycomb x{col}.y{row}, Type, Traits, Mutas, LevelBondReqs
	local hc = load_mod("utils/hive_cells", "@s/utils/hive_cells")
	local real_cache = {
		Honeycomb = {
			x2 = {
				y4 = { Type = "Digital", Lvl = 12, Bond = 4000000, Traits = { "Gifted", "Radioactive" }, Mutas = { AttackMul = 1.18 } },
				y5 = { Type = "Basic", Lvl = 1, Bond = 0, Traits = {} },
			},
		},
		Eggs = { Cog = 25 },
	}
	local cell = hc.GetCell(real_cache, 2, 4)
	assert(cell and hc.GetBeeType(cell) == "Digital" and hc.HasTrait(cell, "Gifted") and hc.HasTrait(cell, "Radioactive"))
	assert(hc.BondNeededForLevel({ Lvl = 1, Bond = 0 }, 3) == 50)
	local hive = load_mod("features/hive", "@s/features/hive")
	Config.Set("hive_mutations_types", { AttackMul = true }, true)
	Config.Set("hive_mutations_min_val", 15, true)
	assert(hive.MatchesMutationTarget(cell))

	-- 2. Real BSS Amulets StatModifier & PlayerAbility parsing
	local amulets = load_mod("features/amulets", "@s/features/amulets")
	local stats, passives = amulets.ParseBSSMods({
		Type = "Supreme Star Amulet",
		Mods = {
			{ Type = "PollenBonus", Op = "Add", Value = 0.62, Params = { Color = "Blue" } },
			{ Type = "PollenBonus", Op = "Add", Value = 0.45, Params = { Zone = "Pine Tree Forest" } },
			{ Type = "BaseProductionRate", Op = "Mul", Value = 1.2 },
			{ Type = "PlayerAbility", Op = "Add", Value = 1, Params = { Ability = "Pop Star" } },
			{ Type = "PlayerAbility", Op = "Add", Value = 1, Params = { Ability = "Star Shower" } },
		},
	})
	assert(stats["Blue Pollen"] == 0.62 and stats["Pine Tree Forest Pollen"] == 0.45 and stats["Convert Rate"] == 1.2)
	assert(#passives == 2 and passives[1] == "Pop Star" and passives[2] == "Star Shower")

	-- 3. Star Amulet Double Passive prompt detection
	local star = load_mod("tasks/main/24.star_amulet", "@s/tasks/main/24.star_amulet")
	assert(star.IsDoublePassivePrompt("Spend 500 billion honey to guarantee 2 passive abilities?"))
	assert(not star.IsDoublePassivePrompt("Equip the new amulet?"))

	-- 4. Real BSS RBC {col, row} bee coords, cache.Eggs.Cog, "None" upgrade slot, real Quest Tasks + Reward
	local rbc = load_mod("features/rbc", "@s/features/rbc")
	assert(rbc.GetPlayerCogs(real_cache, {}) == 25)
	Config.Set("rbc_reroll_bees", true, true)
	local b_idx, b_reroll = rbc.PickBestBeeIndex({ { 2, 5 }, { 2, 4 } }, 0, real_cache)
	assert(b_idx == 2 and b_reroll == false)
	Config.Set("rbc_cog_upgrades", true, true)
	assert(rbc.PickUpgradeIndex({ "None", { "Botnet", 6 } }, 25) == 2)
	Config.Set("rbc_preset", "Blue", true)
	Config.Set("rbc_highest_cog", true, true)
	Config.Set("rbc_cog_convert", false, true)
	local q_idx = rbc.PickBestQuestIndex({
		{ Reward = 18, Tasks = { { Type = "Convert Pollen", Color = "Red" } } },
		{ Reward = 14, Tasks = { { Type = "Collect Pollen", Color = "Blue" } } },
	}, 4)
	assert(q_idx == 2)
end)

check("Phase 2 (v1.10.0): Gather Interrupt WL, RBC-only suppression, Star Saw WL, Puffshroom boss-field safety, Quest Craft idle Blender", function()
	-- 1. Gather Interrupt Whitelist in real core/manager
	local prev_mgr = MODS["@s/core/manager"]
	local real_mgr = load_mod("core/manager", "@s/core/manager")
	Config.Set("toys_interrupt", false, true)
	assert(not real_mgr.CanInterruptGather("combat"))
	assert(not real_mgr.CanInterruptGather("toys"))
	Config.Set("toys_interrupt", true, true)
	Config.Set("toys_int_wl", { Combat = true, Planters = false }, true)
	assert(real_mgr.CanInterruptGather("combat"))
	assert(not real_mgr.CanInterruptGather("planters"))
	assert(real_mgr.CanInterruptGather("convert")) -- core/non-whitelisted tasks always allowed
	MODS["@s/core/manager"] = prev_mgr

	-- 2. RBC-only Booster & Stacker suppression
	local rbc = load_mod("features/rbc", "@s/features/rbc")
	Config.Set("rbc_booster_srbc", true, true)
	Config.Set("rbc_stacker_rbc", true, true)
	assert(rbc.ShouldSuppressOutsideRBC("boosters", false))
	assert(not rbc.ShouldSuppressOutsideRBC("boosters", true))
	assert(rbc.ShouldSuppressOutsideRBC("stacker", false))
	assert(not rbc.ShouldSuppressOutsideRBC("stacker", true))

	-- 3. Star Saw whitelist in 18.combat
	local combat = load_mod("tasks/main/18.combat", "@s/tasks/main/18.combat")
	Config.Set("starsaw", true, true)
	Config.Set("starsaw_wl", { ["Mondo Chick"] = true }, true)
	assert(combat.CanUseCombatBuff("starsaw", "Mondo Chick"))
	assert(not combat.CanUseCombatBuff("starsaw", "Stump Snail"))

	-- 4. Puffshroom boss-field safety
	local puffs = load_mod("tasks/main/14.puffshrooms", "@s/tasks/main/14.puffshrooms")
	mob_ready_map["CoconutCrab"] = true
	assert(puffs.IsBossBlockingField("Coconut Field"))
	mob_ready_map["CoconutCrab"] = false
	assert(not puffs.IsBossBlockingField("Coconut Field"))
end)

check("Phase 3 (v1.11.0): Planter monthly wax summary, Total Sprouts webhook field, and Probe #13 Live Schema Contracts", function()
	local planters = load_mod("tasks/main/22.planters", "@s/tasks/main/22.planters")
	local sum = planters.GetMonthlyRewardSummary()
	assert(type(sum) == "string" and sum:find("Swirled:", 1, true) and sum:find("Caustic:", 1, true))

	MockState.TotalSprouts = 4
	local wh = MODS["@s/integrations/webhook"]
	local fields = wh.BuildStatusFields(600, 1000)
	local found_sprouts = false
	for _, f in ipairs(fields) do
		if f.name == "Total Sprouts" and f.value == "4" then found_sprouts = true end
	end
	assert(found_sprouts, "Total Sprouts missing from Webhook status fields")
	MockState.TotalSprouts = nil
end)

check("v1.13.0: HiveCells O(1) lookup parity, Planters readiness-before-smoking skip, Quests attempted-claim retry", function()
	-- 1. HiveCells fast x1..x10/y1..y25 lookup + out-of-range fallback + HasTrait
	local hc_mod = MODS["@s/utils/hive_cells"]
	local mock_hive_cache = {
		Honeycomb = {
			x1 = { y1 = { Type = "Basic", Lvl = 10, Traits = { "Gifted" } }, ["25"] = { Type = "Tabby", Lvl = 15, Traits = { "Radioactive", "Gifted" } } },
			[5] = { [10] = { Type = "Buoyant", Lvl = 18, G = true } },
			x12 = { y30 = { Type = "Digital", Lvl = 20, Rad = true } },
		},
	}
	assert(hc_mod.GetCell(mock_hive_cache, 1, 1).Type == "Basic")
	assert(hc_mod.GetCell(mock_hive_cache, 1, 25).Type == "Tabby")
	assert(hc_mod.GetCell(mock_hive_cache, 5, 10).Type == "Buoyant")
	assert(hc_mod.GetCell(mock_hive_cache, 12, 30).Type == "Digital")
	assert(hc_mod.HasTrait(hc_mod.GetCell(mock_hive_cache, 1, 25), "Gifted"))
	assert(hc_mod.HasTrait(hc_mod.GetCell(mock_hive_cache, 1, 25), "Radioactive"))
	assert(hc_mod.HasTrait(hc_mod.GetCell(mock_hive_cache, 5, 10), "Gifted"))
	assert(hc_mod.HasTrait(hc_mod.GetCell(mock_hive_cache, 12, 30), "Radioactive"))
	local seen_cells = 0
	hc_mod.ForEachCell(mock_hive_cache, function(c, r, cell)
		seen_cells += 1
		assert(type(c) == "number" and type(r) == "number" and type(cell.Type) == "string")
		return false
	end)
	assert(seen_cells == 4, "ForEachCell expected 4 cells across fast+fallback keys, got " .. tostring(seen_cells))

	-- 2. Planters ShouldHarvest checks growth/time readiness BEFORE is_smoking() PotModel:GetDescendants()
	local planters = load_mod("tasks/main/22.planters", "@s/tasks/main/22.planters")
	Config.Values.planters_nectar_ignore_smoking = true
	Config.Values.planters_nectar_harvest_atpercentage = true
	Config.Values.planters_nectar_harvest_at = 100
	Config.Values.planters_nectar_harvest_after_time = false
	local pot_desc_calls = 0
	local growing_planter = {
		ActorID = 901,
		Type = "Plastic",
		GrowthPercent = 0.5,
		Pos = Vector3.new(-30, 4, 220),
		PotModel = {
			GetDescendants = function()
				pot_desc_calls += 1
				return {}
			end,
		},
	}
	assert(planters.ShouldHarvest(growing_planter, "Nectar") == false and pot_desc_calls == 0,
		"Growing planter must skip is_smoking() PotModel:GetDescendants() when below harvest threshold")
	growing_planter.GrowthPercent = 1.0
	assert(planters.ShouldHarvest(growing_planter, "Nectar") == true and pot_desc_calls == 1,
		"Ready planter must check is_smoking() once when ignore_smoking is enabled (calls=" .. tostring(pot_desc_calls) .. ")")

	-- 3. Quests attempted claim retry: back-to-back DoDialog call executes after failed claim
	load_mod("tasks/main/20.quests", "@s/tasks/main/20.quests")
	local dialog_attempts = 0
	local saved_do_dialog = MODS["@s/tasks/main/2.menus"].DoDialog
	local saved_cancelled = MockState.Context.Cancelled
	MockState.Context.Cancelled = nil
	MODS["@s/tasks/main/2.menus"].DoDialog = function()
		dialog_attempts += 1
		return false
	end
	Config.Set("quest_enabled", true, true)
	Config.Set("quest_claim", { ["Black Bear"] = true }, true)
	registered_tasks.quests(MockState.Context)
	registered_tasks.quests(MockState.Context)
	MODS["@s/tasks/main/2.menus"].DoDialog = saved_do_dialog
	MockState.Context.Cancelled = saved_cancelled
	assert(dialog_attempts == 2, "Attempted NPC claim must not be throttled out on synchronous retry, got " .. tostring(dialog_attempts))
end)

check("v1.13.1: Auto Progression ItemPackages/array ownership/backoff & Auto Quest overlap/bear/Rage priority", function()
	-- 1. Auto Progression: real BSS array ownership (Collectors, Backpacks, Accessories), UnlockedCells, BadgeBearersGuild, backoff & auto-equip
	local prog = load_mod("features/progression", "@s/features/progression")
	prog.ResetRoute()
	local shops = MODS["@s/movement/shops"]
	assert(prog.ResolveShopPos("AceShop") == shops.BadgeBearersGuild, "AceShop alias must resolve to BadgeBearersGuild")
	local owned_cache = {
		UnlockedCells = 38,
		Collectors = { "Porcelain Dipper" },
		Backpacks = { "Porcelain Port-O-Hive" },
		Accessories = { "Honeycomb Belt", "Cobalt Guard" },
		Eggs = { RedExtract = 100, Stinger = 100, Oil = 50, Glitter = 25 },
	}
	local step, missing, next_slot = prog.EvaluateNextStep(owned_cache)
	assert(step and step.Name == "Crimson Guard", "Array ownership must skip Dipper/Port-O-Hive/Belt/Cobalt, got " .. tostring(step and step.Name))
	assert(next_slot == 39, "Next hive slot must use cache.UnlockedCells + 1, got " .. tostring(next_slot))

	-- Live ItemPackages.CanPurchase == false blocks purchase cleanly
	local rs = MODS["@s/services"].ReplicatedStorage
	rs.ItemPackages = {
		PlayerHas = function(pack, c)
			return pack.Type == "Porcelain Dipper"
		end,
		CanPurchase = function() return false end,
		GetCost = function() return { Category = "Honey", Amount = 10 } end,
	}
	local blocked_step, blocked_missing = prog.EvaluateNextStep({ UnlockedCells = 30, Eggs = {} })
	assert(blocked_step and blocked_step.Name == "Porcelain Port-O-Hive" and #blocked_missing >= 1,
		"Unmet ItemPackages.CanPurchase must append missing prerequisite")

	-- Purchase rejection triggers 60s backoff (no infinite shop loop); confirmed purchase triggers Equip
	local pkg_calls = {}
	local saved_pkg = MOCK_REMOTES.Event.ItemPackageEvent
	local saved_honey = MockPlayer.CoreStats.Honey.Value
	local saved_prog_cfg = Config.Values.prog
	MockPlayer.CoreStats.Honey.Value = 500_000_000
	Config.Values.prog = true
	rs.ItemPackages = {
		PlayerHas = function() return false end,
		CanPurchase = function() return true end,
		GetCost = function() return { Category = "Honey", Amount = 100 } end,
	}
	MOCK_REMOTES.Event.ItemPackageEvent = function(action, pack)
		table.insert(pkg_calls, { action = action, pack = pack })
		return false -- rejected
	end
	prog.ClearBackoff()
	assert(prog.TryStepProgression({ UnlockedCells = 30, Eggs = {} }) == false and #pkg_calls == 1)
	assert(prog.TryStepProgression({ UnlockedCells = 30, Eggs = {} }) == false and #pkg_calls == 1,
		"Rejected purchase must enter 60s backoff and not re-fire ItemPackageEvent immediately")

	-- Confirmed purchase calls Equip right after Purchase
	pkg_calls = {}
	prog.ClearBackoff()
	MOCK_REMOTES.Event.ItemPackageEvent = function(action, pack)
		table.insert(pkg_calls, { action = action, pack = pack })
		return true
	end
	assert(prog.TryStepProgression({ UnlockedCells = 30, Eggs = {} }) == true)
	assert(#pkg_calls == 2 and pkg_calls[1].action == "Purchase" and pkg_calls[2].action == "Equip" and pkg_calls[1].pack.Amount == nil,
		"Confirmed gear purchase must use itemToPack payload (no Amount) and auto-equip")

	rs.ItemPackages = nil
	MOCK_REMOTES.Event.ItemPackageEvent = saved_pkg
	MockPlayer.CoreStats.Honey.Value = saved_honey
	Config.Values.prog = saved_prog_cfg
	prog.ClearBackoff()

	-- 2. Auto Quest prioritization: substring Beesmas rank, multi-quest overlap, Bear Priority override, completion proximity, Rage
	local qm = load_mod("tasks/main/20.quests", "@s/tasks/main/20.quests")
	local fld = MODS["@s/movement/field"]
	fld.FieldNames["Sunflower Field"] = true
	fld.FieldNames["Rose Field"] = true
	fld.FieldNames["Spider Field"] = true
	fld.FieldNames["Pine Tree Forest"] = true

	-- Substring Beesmas NPC rank matching
	Config.Set("quest_bear_priority", true, true)
	Config.Set("quest_bear_prio_beebear", 1, true)
	Config.Set("quest_bear_prio_blackbear", 8, true)
	assert(qm.GetBearRank("Bee Bear 2026") == 1, "Substring match must give 'Bee Bear 2026' rank 1")
	assert(qm.GetBearRank("Black Bear") == 8)

	-- With Bear Priority OFF: multi-quest overlap picks Rose Field (3 quests: 1 Rose + 2 Red) over solo Sunflower
	Config.Set("quest_bear_priority", false, true)
	Config.Set("quest_xmas_prio", false, true)
	Config.Set("quest_rage_tokens", true, true)
	qm.ResetQuestSelection()
	mock_quests_state.List = {
		{ Type = "Farm", Type2 = "Field", Field = "Sunflower Field", NPC = "Black Bear", Title = "Solo Sun", Description = "D", ProgressRatio = 0.2 },
		{ Type = "Farm", Type2 = "Color", Color = "Red", NPC = "Riley Bee", Title = "Red 1", Description = "D", ProgressRatio = 0.3 },
		{ Type = "Farm", Type2 = "Field", Field = "Rose Field", NPC = "Spirit Bear", Title = "Rose Quest", Description = "D", ProgressRatio = 0.4 },
		{ Type = "Farm", Type2 = "Color", Color = "Red", NPC = "Panda Bear", Title = "Red 2", Description = "D", ProgressRatio = 0.5 },
	}
	mock_quests_state.Priority = {}
	local picked_ov, field_ov, ov_count = qm.PickFarmQuest()
	assert(picked_ov and field_ov == "Rose Field" and ov_count == 3,
		"Overlap scoring must choose Rose Field (3x overlap), got " .. tostring(field_ov) .. " ov=" .. tostring(ov_count))

	-- With Bear Priority ON: Black Bear (#1) beats Rose Field overlap (#8)
	Config.Set("quest_bear_priority", true, true)
	Config.Set("quest_bear_prio_blackbear", 1, true)
	Config.Set("quest_bear_prio_spiritbear", 8, true)
	Config.Set("quest_bear_prio_rileybee", 9, true)
	Config.Set("quest_bear_prio_pandabear", 10, true)
	qm.ResetQuestSelection()
	local picked_bp, field_bp = qm.PickFarmQuest()
	assert(picked_bp and field_bp == "Sunflower Field", "Bear Priority ON must put rank #1 bear first, got " .. tostring(field_bp))

	-- Completion proximity breaks ties when overlap & bear rank match (0.92 beats 0.10)
	Config.Set("quest_bear_priority", false, true)
	qm.ResetQuestSelection()
	mock_quests_state.List = {
		{ Type = "Farm", Type2 = "Field", Field = "Sunflower Field", NPC = "Black Bear", Title = "Early", Description = "D", ProgressRatio = 0.10 },
		{ Type = "Farm", Type2 = "Field", Field = "Pine Tree Forest", NPC = "Bucko Bee", Title = "Almost Done", Description = "D", ProgressRatio = 0.92 },
	}
	local picked_pr, field_pr = qm.PickFarmQuest()
	assert(picked_pr and field_pr == "Pine Tree Forest", "Completion proximity must finish 92% quest over 10% quest")

	-- Rage quest participates in PickFarmQuest cleanly (never overwritten)
	qm.ResetQuestSelection()
	mock_quests_state.List = {}
	mock_quests_state.Priority = {
		{ Type = "Rage", NPC = "Panda Bear", Title = "Rage Quest", Description = "D", ProgressRatio = 0.5 },
	}
	local picked_rage, field_rage = qm.PickFarmQuest()
	assert(picked_rage and picked_rage.Type == "Rage" and (field_rage == "Spider Field" or field_rage == "Rose Field"),
		"Rage quest must resolve cleanly in PickFarmQuest, got " .. tostring(field_rage))

	mock_quests_state.List = {}
	mock_quests_state.Priority = {}
	qm.ResetQuestSelection()
end)

check("v1.13.2: Gummy Bear / Glue Dispenser lair routing, statue climb target & Gumdrops touch-window guard", function()
	local saved_rp = RaycastParams
	local saved_enum = Enum
	local saved_svc = MODS["@s/services"]
	local saved_pf = MODS["@s/movement/pathfinding"]
	local saved_walk = MODS["@s/movement/walk"]
	local saved_mov = MODS["@s/movement"]

	RaycastParams = { new = function() return {} end }
	Enum = { RaycastFilterType = { Include = 1 } }
	local gumdrop_fires = 0
	local saved_active_cmd = MOCK_REMOTES.Event.PlayerActivesCommand
	local saved_cache = MOCK_REMOTES.Cache
	MOCK_REMOTES.Cache = function() return { Eggs = { Gumdrops = 10 }, PlayerActiveTimes = {} } end
	MOCK_REMOTES.Event.PlayerActivesCommand = function(data)
		if data and data.Name == "Gumdrops" then gumdrop_fires += 1 end
	end

	local climb_jumps = 0
	local trigger_on_jump = false
	local items = MODS["@s/listeners/state"].Items
	local fake_statue_part = { Position = Vector3.new(270, 78, -50), IsA = function(_, c) return c == "BasePart" end }
	local fake_plat = { Position = Vector3.new(270, 68, -50), IsA = function(_, c) return c == "BasePart" end }
	local fake_claimer = {
		FindFirstChild = function(_, n) if n == "Platform" then return fake_plat end return nil end,
		GetDescendants = function() return { fake_plat, fake_statue_part } end,
		IsA = function(_, c) return c == "Model" end,
	}
	local old_ws_find = workspace.FindFirstChild
	local old_ws_cave = workspace.Cave
	workspace.Cave = {}
	workspace.FindFirstChild = function(self, name)
		if name == "Toys" then
			return { FindFirstChild = function(_, t) if t == "Gummy Bee Claimer" then return fake_claimer end return nil end }
		end
		return old_ws_find(self, name)
	end

	local wait_ticks = 0
	MODS["@s/services"] = {
		LocalPlayer = MockPlayer,
		RunService = {
			Heartbeat = { Wait = function() return 0.5 end },
			PreRender = { Wait = function() wait_ticks += 1; return 0.5 end },
		},
		WaitWhile = function(fn)
			if fn() then return true end
			return true
		end,
	}
	MODS["@s/movement/pathfinding"] = { Pathfind = function() return true end }
	MODS["@s/movement/walk"] = {
		Stopped = function() return false end,
		WaitUntilLanded = function() return true end,
		WalkTo = function() return true end,
		Jump = function()
			climb_jumps += 1
			if trigger_on_jump then
				items.GummyBee = os.clock()
			end
		end,
	}

	load_mod("movement/pathfinding/kinematics", "@s/movement/pathfinding/kinematics")
	local mov = load_mod("movement/init", "@s/movement_real")
	-- 1. Lair routing covers Gummy Bear, Gummy Boots, Glue Dispenser, and Y > 10000
	assert(mov.IsLairDestination(Vector3.new(273, 25270, -785), "Gummy Bear"))
	assert(mov.IsLairDestination(Vector3.new(273, 25270, -785), "Gummy Boots"))
	assert(mov.IsLairDestination(Vector3.new(273, 25270, -785), "Glue Dispenser"))
	assert(mov.IsLairDestination(Vector3.new(0, 25000, 0), "Unknown Lair Spot"))
	assert(not mov.IsLairDestination(Vector3.new(0, 50, 0), "Rose Field"))

	-- 2. Statue target locates elevated Gummy Bee part above Platform
	local st = mov.GetGummyStatueTarget(fake_claimer, fake_plat)
	assert(st.Y == 78, "Must target elevated Gummy Bee statue part above Platform, got Y=" .. tostring(st.Y))

	-- 3. Touch-window freshness rejects stale timestamps (> 1.75s)
	items.GummyBee = os.clock() - 3.0
	assert(not mov.IsGummyTouchFresh(), "Stale >2s GummyBee touch must not pass freshness check")
	items.GummyBee = os.clock()
	assert(mov.IsGummyTouchFresh(), "Fresh GummyBee touch must pass")

	-- 4. When Gummy Bee prompt never triggers -> aborts cleanly WITHOUT wasting Gumdrops!
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	MockState.Root = { Position = Vector3.new(268, 68, -42), AssemblyLinearVelocity = Vector3.new(0, 0, 0) }
	MockState.Humanoid = { Health = 100, Move = function() end }
	-- Add Magnitude on Vector3 subtraction for Move() checks
	local saved_v3 = Vector3
	Vector3 = {
		zero = { X = 0, Y = 0, Z = 0 },
		new = function(x, y, z)
			local m = math.sqrt(x*x + y*y + z*z)
			return setmetatable({ X = x, Y = y, Z = z, Magnitude = m }, {
				__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
				__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
			})
		end,
	}
	MockState.Root.Position = Vector3.new(268, 68, -42)
	fake_plat.Position = Vector3.new(270, 68, -50)
	fake_statue_part.Position = Vector3.new(270, 78, -50)

	trigger_on_jump = false
	gumdrop_fires = 0
	climb_jumps = 0
	local entered_fail = mov.Move(Vector3.new(273, 25270, -785), "Glue Dispenser")
	assert(entered_fail == false and gumdrop_fires == 0 and climb_jumps >= 1,
		"Must NOT waste Gumdrops when Gummy Bee did not ask! fires=" .. tostring(gumdrop_fires) .. " jumps=" .. tostring(climb_jumps))

	-- 5. When Gummy Bee prompt fires on climb -> throws Gumdrops once and teleports into lair
	trigger_on_jump = true
	gumdrop_fires = 0
	MOCK_REMOTES.Event.PlayerActivesCommand = function(data)
		if data and data.Name == "Gumdrops" then
			gumdrop_fires += 1
			MockState.Root.Position = Vector3.new(273, 25270, -785) -- simulate BSS teleport to GummyBox.PortPos
		end
	end
	local entered_ok = mov.Move(Vector3.new(273, 25270, -785), "Gummy Bear")
	assert(entered_ok == true and gumdrop_fires == 1,
		"Must enter Gummy Lair once prompt triggers! ok=" .. tostring(entered_ok) .. " fires=" .. tostring(gumdrop_fires))

	Vector3 = saved_v3
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	workspace.FindFirstChild = old_ws_find
	workspace.Cave = old_ws_cave
	MOCK_REMOTES.Cache = saved_cache
	MOCK_REMOTES.Event.PlayerActivesCommand = saved_active_cmd
	RaycastParams = saved_rp
	Enum = saved_enum
	MODS["@s/services"] = saved_svc
	MODS["@s/movement/pathfinding"] = saved_pf
	MODS["@s/movement/walk"] = saved_walk
	MODS["@s/movement"] = saved_mov
	items.GummyBee = nil
end)

check("v1.13.3: Context.FarmClaimed prevents 39.setfield & lower farm tasks from overwriting 20.quests field", function()
	load_mod("tasks/main/39.setfield", "@s/tasks/main/39.setfield")
	local fld = MODS["@s/movement/field"]
	fld.FieldNames["Spider Field"] = true
	fld.FieldNames["Pumpkin Patch"] = true

	Config.Set("field", "Pumpkin Patch", true)
	MockState.FieldName = "Spider Field"
	MockState.Context.FarmClaimed = true
	local res_claimed = registered_tasks.setfield(MockState.Context)
	assert(res_claimed == true and MockState.FieldName == "Spider Field",
		"39.setfield must NOT overwrite Quest field when Context.FarmClaimed is set! got " .. tostring(MockState.FieldName))

	MockState.Context.FarmClaimed = nil
	local res_free = registered_tasks.setfield(MockState.Context)
	assert(res_free == "farm" and MockState.FieldName == "Pumpkin Patch",
		"39.setfield must farm default field when no higher task claimed the farm turn")
end)

check("v1.13.4: Accurate tween token collection (tight in-field radius, HoldAt server confirm, ResolveTweenY, Destroy cleanup)", function()
	local saved_svc = MODS["@s/services"]
	local saved_tween = MODS["@s/movement/tween"]
	local saved_mov = MODS["@s/movement"]
	local saved_walk = MODS["@s/movement/walk"]
	local saved_pf = MODS["@s/movement/pathfinding"]
	local saved_v3 = Vector3
	local saved_cf = CFrame
	local saved_enum = Enum
	local saved_ti = TweenInfo
	local saved_rp = RaycastParams
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_char = MockState.Character
	local saved_fpos = MockState.FieldPosition
	local saved_ws_cave = workspace.Cave
	local saved_getconn = getconnections
	local saved_hookfn = hookfunction
	local saved_newccl = newcclosure

	local function v3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
		})
	end
	Vector3 = { new = v3, zero = v3(0, 0, 0) }
	CFrame = { new = function(v) return { Position = v } end }
	Enum = { EasingStyle = { Linear = 1 }, EasingDirection = { Out = 1 }, RaycastFilterType = { Include = 1 } }
	TweenInfo = { new = function(dur, style, dir) return { Time = dur, EasingStyle = style, EasingDirection = dir } end }
	RaycastParams = { new = function() return {} end }
	workspace.Cave = {}

	local tween_plays = 0
	local hb_waits = 0
	local stepped_sig = signal()
	local hb_sig = signal()
	local on_hb_wait = nil
	hb_sig.Wait = function()
		hb_waits += 1
		if on_hb_wait then on_hb_wait(hb_waits) end
		return 0.016
	end
	local pre_sig = hb_sig

	local svc = {}
	for k, val in pairs(saved_svc) do svc[k] = val end
	svc.RunService = { Heartbeat = hb_sig, PreRender = pre_sig, Stepped = stepped_sig }
	svc.TweenService = {
		Create = function(_, inst, info, props)
			local done_cb
			return {
				Completed = { Connect = function(_, fn) done_cb = fn; return { Disconnect = function() end } end },
				Play = function()
					tween_plays += 1
					inst.Position = props.CFrame.Position
					if done_cb then done_cb() end
				end,
				Cancel = function() end,
			}
		end,
	}
	MODS["@s/services"] = svc
	MODS["@s/movement/walk"] = {
		Stopped = function(h) return h.Health == 0 or MockState.Context.Cancelled == true end,
		WalkTo = function() return true end,
		Jump = function() end,
		WaitUntilLanded = function() return true end,
	}
	MODS["@s/movement/pathfinding"] = { Pathfind = function() return true end }

	local char_part = { Parent = {}, CanCollide = true, IsA = function(_, c) return c == "BasePart" end }
	MockState.Character = { GetDescendants = function() return { char_part } end }
	MockState.Humanoid = { Health = 100, WalkSpeed = 28, Move = function() end }
	MockState.Root = make_part(v3(0, 7, 0))
	MockState.FieldPosition = v3(0, 4, 0) -- stand_y = 7.0
	MockState.Context.Cancelled = nil
	MockState.Context.Cancelled2 = nil

	local tween_mod = load_mod("movement/tween", "@s/movement/tween")
	MODS["@s/movement/tween"] = tween_mod
	local mov = load_mod("movement/init", "@s/movement")
	MODS["@s/movement"] = mov

	Config.Set("tween_enabled", true, true)
	Config.Set("tween_farm", true, true)
	Config.Set("tween_speed", 100, true)

	-- 1. Close in-field token (3.5 studs away) MUST actually tween (old code skipped <= 4 studs!)
	tween_plays = 0
	assert(tween_mod.TweenTo(v3(3.5, 7, 0), 100, false, true) == true)
	assert(tween_plays == 1 and math.abs(MockState.Root.Position.X - 3.5) < 0.01,
		"in_field TweenTo must move onto 3.5-stud targets! plays=" .. tostring(tween_plays))
	assert(char_part.CanCollide == true, "CanCollide must be restored after TweenTo")

	-- 2. Early should_abort stops TweenTo before playing
	tween_plays = 0
	assert(tween_mod.TweenTo(v3(50, 7, 0), 100, false, true, function() return true end) == false)
	assert(tween_plays == 0, "should_abort=true must abort before tween plays")

	-- 3. ResolveTweenY safety: flat/sprinkler/cloud -> stand_y=7; low token -> floor-safe inside 3D <5 sphere
	assert(mov.ResolveTweenY(0, 12, false, false) == 7.0, "flat flower target must recover to stand_y=7.0")
	assert(mov.ResolveTweenY(4, 7, false, false) == 7.0, "sprinkler target (bucket=nil) must stay at stand_y=7.0, not floor Y=4")
	assert(mov.ResolveTweenY(22, 7, true, true) == 7.0, "cloud target must stay at ground stand_y=7.0")
	local low_y = mov.ResolveTweenY(5.0, 7, true, false)
	assert(low_y >= 6.5 and math.abs(low_y - 5.0) <= 2.5, "low token Y must stay floor-safe & within 2.5 studs of token: " .. tostring(low_y))

	-- 4. FarmParticle with tracked server token: tweens to 3.5-stud token, waits in HoldAt until server clears bucket[id], returns false (chains to next token without 34.flower detour!)
	local items = MODS["@s/listeners/state"].Items
	items.TokensIdMap = items.TokensIdMap or {}
	local tok_bucket = { [77] = v3(7.0, 6.5, 0) }
	items.TokensIdMap[77] = { End = os.clock() + 10, Bucket1 = tok_bucket }
	MockState.Root.Position = v3(3.5, 7, 0) -- 3.5 studs away from token #77
	tween_plays = 0
	hb_waits = 0
	on_hb_wait = function(n)
		if n >= 2 then
			-- Simulate BSS server CollectibleEvent("Collect", { ID = 77 }) on Heartbeat #2
			tok_bucket[77] = nil
			items.TokensIdMap[77] = nil
		end
	end
	local farm_res = mov.FarmParticle(v3(7.0, 6.5, 0), 4, tok_bucket, 77, true)
	on_hb_wait = nil
	assert(farm_res == false, "Tracked token pickup must return false so run_fallback() chains tokens instead of detouring to 34.flower")
	assert(tween_plays == 0 and MockState.Root.Position.X >= 6.5 and MockState.Root.Position.X <= 7.01 and math.abs(MockState.Root.Position.Y - 7.0) < 0.01,
		"FarmParticle must glide flat onto token via GlideTo and exit immediately on server Collect! plays=" .. tostring(tween_plays) .. " x=" .. tostring(MockState.Root.Position.X) .. " y=" .. tostring(MockState.Root.Position.Y))
	assert(hb_waits == 2, "Must exit on Heartbeat #2 immediately when server clears bucket[id] (got waits=" .. tostring(hb_waits) .. ")")

	-- 5. Non-token target (sprinkler/flower, bucket=nil) still returns true on arrival
	MockState.Root.Position = v3(0, 7, 0)
	assert(mov.FarmParticle(v3(15, 4, 0), 4) == true, "Non-token FarmParticle (sprinkler/flower) must return true on arrival")
	assert(math.abs(MockState.Root.Position.Y - 7.0) < 0.01, "Sprinkler tween must land at stand_y=7.0, not underground Y=4")

	-- 6. CollectibleEvent("Destroy", id) immediately purges token from bucket & TokensIdMap
	local hooked_cb = nil
	local orig_called = 0
	MOCK_REMOTES.Events = MOCK_REMOTES.Events or {}
	MOCK_REMOTES.Events.CollectibleEvent = { OnClientEvent = {} }
	getconnections = function()
		return { { Function = function() orig_called += 1 end } }
	end
	newcclosure = function(f) return f end
	hookfunction = function(orig, repl)
		hooked_cb = repl
		return orig
	end
	items.Field = items.Field or {}
	items.Field["Rose Field"] = {
		Token = {}, PriorityToken = {}, PriorityTokenLoot = {},
		TreatToken = {}, TokenLink = {}, BuffToken = {}, Petal = {},
	}
	local old_find_fld = MODS["@s/movement/field"].Find
	MODS["@s/movement/field"].Find = function() return "Rose Field" end
	MODS["@s/listeners/state"].List = MODS["@s/listeners/state"].List or {}
	load_mod("utils/constants/priority_tokens", "@s/utils/constants/priority_tokens")
	load_mod("listeners/functions/tokens", "@s/listeners/functions/tokens")
	assert(hooked_cb ~= nil, "tokens listener hook did not install")
	hooked_cb("Spawn", { ID = 909, Pos = v3(10, 7, 10), Dur = 10, Icon = "rbxassetid://999999" })
	assert(items.TokensIdMap[909] ~= nil and items.Field["Rose Field"].Token[909] ~= nil, "Spawn must register token 909")
	hooked_cb("Destroy", 909)
	assert(items.TokensIdMap[909] == nil and items.Field["Rose Field"].Token[909] == nil, "Destroy event must purge token 909 immediately")

	MODS["@s/movement/field"].Find = old_find_fld
	getconnections = saved_getconn
	hookfunction = saved_hookfn
	newcclosure = saved_newccl
	Config.Set("tween_farm", false, true)
	Config.Set("tween_enabled", false, true)
	Vector3 = saved_v3
	CFrame = saved_cf
	Enum = saved_enum
	TweenInfo = saved_ti
	RaycastParams = saved_rp
	workspace.Cave = saved_ws_cave
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	MockState.Character = saved_char
	MockState.FieldPosition = saved_fpos
	MODS["@s/services"] = saved_svc
	MODS["@s/movement/tween"] = saved_tween
	MODS["@s/movement"] = saved_mov
	MODS["@s/movement/walk"] = saved_walk
	MODS["@s/movement/pathfinding"] = saved_pf
end)

check("v1.13.5: Accurate Petal & Bloom collection (Pos schema, InitPlants, PetalCollected, landing schedule, 16-stud Bloom anchor)", function()
	local saved_svc = MODS["@s/services"]
	local saved_mov = MODS["@s/movement"]
	local saved_tween = MODS["@s/movement/tween"]
	local saved_blooms_fn = MODS["@s/listeners/functions/blooms"]
	local saved_getconn = getconnections
	local saved_hookfn = hookfunction
	local saved_newccl = newcclosure
	local saved_ishooked = isfunctionhooked
	local saved_restore = restorefunction
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_fpos = MockState.FieldPosition
	local saved_fname = MockState.FieldName
	local saved_v3 = Vector3
	local saved_ws_find = workspace.FindFirstChild
	local saved_ws_st = workspace.ServerTime

	local function v3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
		})
	end
	Vector3 = { new = v3, zero = v3(0, 0, 0) }
	workspace.ServerTime = { Value = os.clock() }

	local items = MODS["@s/listeners/state"].Items
	items.Bloom = {}
	items.PetalsIdMap = {}
	items.Field = items.Field or {}
	items.Field["Rose Field"] = {
		Token = {}, PriorityToken = {}, PriorityTokenLoot = {},
		TreatToken = {}, TokenLink = {}, BuffToken = {}, Petal = {},
	}
	MODS["@s/listeners/state"].List = MODS["@s/listeners/state"].List or {}
	MODS["@s/movement/field"].FieldNames["Rose Field"] = true
	local old_find_fld = MODS["@s/movement/field"].Find
	MODS["@s/movement/field"].Find = function() return "Rose Field" end

	-- 1. Blooms hook parses real BSS `data.Pos` (not `data.Position`), `PoppablePlant_InitPlants`, & `PoppablePlant_Remove`
	local spawn_orig, upd_orig, rem_orig, init_orig = function() end, function() end, function() end, function() end
	local hooked_map = {}
	local petal_collected_sig = signal()
	local localfx_orig = function() end
	MOCK_REMOTES.Events = MOCK_REMOTES.Events or {}
	MOCK_REMOTES.Events.PoppablePlant_Spawn = { OnClientEvent = { _fn = spawn_orig } }
	MOCK_REMOTES.Events.PoppablePlant_Update = { OnClientEvent = { _fn = upd_orig } }
	MOCK_REMOTES.Events.PoppablePlant_Remove = { OnClientEvent = { _fn = rem_orig } }
	MOCK_REMOTES.Events.PoppablePlant_InitPlants = { OnClientEvent = { _fn = init_orig } }
	MOCK_REMOTES.Events.LocalFX = { OnClientEvent = { _fn = localfx_orig } }
	MOCK_REMOTES.Events.PetalCollected = { OnClientEvent = petal_collected_sig }

	getconnections = function(ev)
		return { { Function = ev._fn } }
	end
	newcclosure = function(f) return f end
	isfunctionhooked = function(f) return hooked_map[f] ~= nil end
	hookfunction = function(orig, repl)
		hooked_map[orig] = repl
		return orig
	end
	restorefunction = function(orig)
		hooked_map[orig] = nil
	end

	Config.Set("blooms", true, true)
	Config.Set("petals", true, true)
	local blooms_toggle = load_mod("listeners/functions/blooms", "@s/listeners/functions/blooms")
	blooms_toggle(true)
	assert(hooked_map[spawn_orig] ~= nil and hooked_map[init_orig] ~= nil, "Blooms spawn & InitPlants hooks must install")
	hooked_map[spawn_orig]({ ID = 501, Pos = v3(-320, 20, 120) })
	assert(items.Bloom[501] and items.Bloom[501].Position.X == -320, "PoppablePlant_Spawn must read BSS `data.Pos`")
	hooked_map[init_orig]({ { ID = 502, Pos = v3(-330, 20, 130) } })
	assert(items.Bloom[502] and items.Bloom[502].Position.X == -330, "PoppablePlant_InitPlants must register existing blooms")
	hooked_map[rem_orig](502)
	assert(items.Bloom[502] == nil, "PoppablePlant_Remove must remove bloom 502")

	-- 2. PluckedPetal stores structured PetalEntry + PetalsIdMap, and Events.PetalCollected(id) purges immediately
	load_mod("listeners/functions/particles", "@s/listeners/functions/particles")
	assert(hooked_map[localfx_orig] ~= nil, "LocalFX hook must install")
	hooked_map[localfx_orig]("PluckedPetal", {
		ID = 801,
		ZoneName = "Rose Field",
		GoalPos = v3(-310, 20, 125),
		Duration = 3.0,
	})
	assert(items.Field["Rose Field"].Petal[801] ~= nil and items.PetalsIdMap[801] ~= nil,
		"PluckedPetal must track structured entry by ID in Petal bucket & PetalsIdMap")
	petal_collected_sig:Fire(801)
	assert(items.Field["Rose Field"].Petal[801] == nil and items.PetalsIdMap[801] == nil,
		"Events.PetalCollected(801) must immediately remove caught petal")

	-- 3. 21.petals schedules soonest-landing petal, skips high petals still >1.5s in sky, holds until PetalCollected, and returns false
	local moved_to = nil
	local held_calls = 0
	local hb_sig = signal()
	hb_sig.Wait = function() return 0.016 end
	local svc = {}
	for k, val in pairs(saved_svc) do svc[k] = val end
	svc.RunService = { Heartbeat = hb_sig, PreRender = hb_sig }
	MODS["@s/services"] = svc
	MODS["@s/movement"] = {
		FarmParticle = function(pos)
			moved_to = pos
			MockState.Root.Position = pos
			return true
		end,
	}
	MODS["@s/movement/tween"] = {
		TweenTo = function(pos)
			moved_to = pos
			MockState.Root.Position = pos
			return true
		end,
		GlideTo = function(pos)
			moved_to = pos
			MockState.Root.Position = pos
			return true
		end,
		HoldAt = function(_, _, is_done)
			held_calls += 1
			-- Simulate BSS firing PetalCollected while standing on GoalPos
			petal_collected_sig:Fire(802)
			return is_done()
		end,
	}
	load_mod("tasks/farm/check_range", "@s/tasks/farm/check_range")
	load_mod("tasks/farm/get_field", "@s/tasks/farm/get_field")
	load_mod("utils/hit", "@s/utils/hit")
	load_mod("tasks/farm/particles/21.petals", "@s/tasks/farm/particles/21.petals")
	load_mod("tasks/farm/particles/27.blooms", "@s/tasks/farm/particles/27.blooms")

	MockState.FieldName = "Rose Field"
	MockState.FieldPosition = v3(-325, 20, 125)
	MockState.Root = make_part(v3(-325, 23, 125))
	MockState.Humanoid = { Health = 100, WalkSpeed = 40, Move = function() end }
	MockState.Context.Cancelled = nil
	MockState.Context.Cancelled2 = nil
	Config.Set("tween_enabled", true, true)
	Config.Set("tween_farm", true, true)
	Config.Set("tween_speed", 100, true)

	-- High petal (3.5s left, 5 studs away) -> skip for now so Atlas keeps farming instead of staring at sky
	local now = os.clock()
	items.Field["Rose Field"].Petal[803] = { Pos = v3(-320, 20, 125), Start = now, End = now + 3.5, Duration = 3.5, ID = 803 }
	items.PetalsIdMap[803] = { Bucket = items.Field["Rose Field"].Petal, Key = 803 }
	assert(registered_tasks.petals(MockState.Context) == true and moved_to == nil,
		"21.petals must NOT freeze under high petal (>1.5s left) while still 25 studs in air")

	-- Landing petal (0.8s left, 18 studs away) -> MUST intercept even though #803 is closer, hold for PetalCollected, return false
	items.Field["Rose Field"].Petal[802] = { Pos = v3(-307, 20, 125), Start = now - 2.2, End = now + 0.8, Duration = 3.0, ID = 802 }
	items.PetalsIdMap[802] = { Bucket = items.Field["Rose Field"].Petal, Key = 802 }
	local pres = registered_tasks.petals(MockState.Context)
	assert(pres == false, "21.petals must return false after catching petal so run_fallback() chains petals")
	assert(moved_to and math.abs(moved_to.X - (-307)) < 0.01, "21.petals must prioritize soonest-landing petal #802")
	assert(held_calls == 1 and items.Field["Rose Field"].Petal[802] == nil, "21.petals must hold until PetalCollected clears #802")
	assert(items.Field["Rose Field"].Petal[803] ~= nil, "High petal #803 must remain intact until its landing window")

	-- 4. 27.blooms anchors Origin & tight 16-stud Range and approaches when > 16 studs away
	MockState.Root.Position = v3(-290, 23, 125) -- 30 studs from bloom #501 (-320, 20, 120)
	moved_to = nil
	local bctx = { Cancelled = nil, Cancelled2 = nil }
	assert(registered_tasks.blooms(bctx) == true)
	assert(bctx.Origin and bctx.Origin.X == -320 and bctx.Range == 16,
		"27.blooms must anchor Origin to Bloom Pos with tight Range=16")
	assert(moved_to and moved_to.X == -320, "27.blooms must move closer when >16 studs from Bloom")

	-- Cleanup
	blooms_toggle(false)
	Config.Set("blooms", false, true)
	Config.Set("petals", false, true)
	Config.Set("tween_farm", false, true)
	Config.Set("tween_enabled", false, true)
	MODS["@s/movement/field"].Find = old_find_fld
	MODS["@s/services"] = saved_svc
	MODS["@s/movement"] = saved_mov
	MODS["@s/movement/tween"] = saved_tween
	MODS["@s/listeners/functions/blooms"] = saved_blooms_fn
	getconnections = saved_getconn
	hookfunction = saved_hookfn
	newcclosure = saved_newccl
	isfunctionhooked = saved_ishooked
	restorefunction = saved_restore
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	MockState.FieldPosition = saved_fpos
	MockState.FieldName = saved_fname
	Vector3 = saved_v3
	workspace.FindFirstChild = saved_ws_find
	workspace.ServerTime = saved_ws_st
end)

check("v1.13.6: BossLoot.Sweep (cave bounds, 3D Y, 2-attempt skip) & King Beetle diamond pattern", function()
	local saved_svc = MODS["@s/services"]
	local saved_mov = MODS["@s/movement"]
	local saved_walk = MODS["@s/movement/walk"]
	local saved_tween = MODS["@s/movement/tween"]
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_ws_find = workspace.FindFirstChild
	local saved_v3 = Vector3
	local saved_active = MockState.Active
	local saved_cancel = MockState.Context.Cancelled

	local function v3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
		})
	end
	Vector3 = { new = v3, zero = v3(0, 0, 0) }
	MockState.Active = true
	MockState.Context.Cancelled = nil
	MockState.Humanoid = { Health = 100, WalkSpeed = 32, Move = function() end }
	MockState.Root = make_part(v3(219, 5, 150)) -- drop-in from Blue Flower node [2727]

	local hb_sig = signal()
	local kb_ready = true
	local kb_steps = 0
	local move_dirs = {}
	hb_sig.Wait = function()
		if kb_ready then
			kb_steps += 1
			if kb_steps >= 4 then
				kb_ready = false -- King Beetle dies after 4 reactive ticks
			end
		end
		return 0.05
	end
	MockState.Humanoid = {
		Health = 100,
		WalkSpeed = 32,
		Move = function(_, dir)
			table.insert(move_dirs, dir)
		end,
	}
	local svc = {}
	for k, val in pairs(saved_svc) do svc[k] = val end
	svc.RunService = { Heartbeat = hb_sig, PreRender = hb_sig }
	MODS["@s/services"] = svc

	local walked = {}
	local moved_to = nil
	local old_is_ready = MOCK_REMOTES.IsMobReady
	MOCK_REMOTES.IsMobReady = function(name)
		if name == "King Beetle Cave" then return kb_ready end
		return false
	end

	-- Create cave + outside collectibles (stuck token, valid cave tokens, Blue Flower Z=120, Clover Y=31)
	local tok_stuck = { Name = "Stuck", Transparency = 0, Position = v3(175, 2, 190), IsA = function(_, c) return c == "BasePart" end }
	local tok_valid1 = { Name = "Valid1", Transparency = 0, Position = v3(182, 2, 196), IsA = function(_, c) return c == "BasePart" end }
	local tok_valid2 = { Name = "Valid2", Transparency = 0, Position = v3(185, 2, 200), IsA = function(_, c) return c == "BasePart" end }
	local tok_blueflower = { Name = "OutsideBF", Transparency = 0, Position = v3(180, 2, 120), IsA = function(_, c) return c == "BasePart" end }
	local tok_clover = { Name = "OutsideClover", Transparency = 0, Position = v3(180, 31, 194), IsA = function(_, c) return c == "BasePart" end }
	local all_toks = { tok_stuck, tok_valid1, tok_valid2, tok_blueflower, tok_clover }
	local fake_collectibles = { GetChildren = function() return all_toks end }
	for _, tok in ipairs(all_toks) do tok.Parent = fake_collectibles end

	workspace.FindFirstChild = function(self, name)
		if name == "Collectibles" then return fake_collectibles end
		if name == "Monsters" then return { GetChildren = function() return {} end } end
		return saved_ws_find(self, name)
	end

	MODS["@s/movement"] = {
		Move = function(pos)
			moved_to = pos
			MockState.Root.Position = pos
			return true
		end,
	}
	MODS["@s/movement/walk"] = {
		Stopped = function(h) return h.Health == 0 or MockState.Context.Cancelled == true end,
		WalkTo = function(_, root, goal, radius, _, next_target)
			root.Position = goal
			table.insert(walked, { Goal = goal, Radius = radius, Next = next_target })
			-- Simulate collecting valid tokens on arrival, never collecting stuck token
			if math.abs(goal.X - tok_valid1.Position.X) < 0.1 and math.abs(goal.Z - tok_valid1.Position.Z) < 0.1 then
				tok_valid1.Parent = nil
			elseif math.abs(goal.X - tok_valid2.Position.X) < 0.1 and math.abs(goal.Z - tok_valid2.Position.Z) < 0.1 then
				tok_valid2.Parent = nil
			end
			if kb_ready then
				kb_steps += 1
				if kb_steps >= 4 then
					kb_ready = false -- King Beetle dies after 1 full diamond lap
				end
			end
			return true
		end,
	}
	MODS["@s/movement/tween"] = {
		TweenTo = function(goal)
			MockState.Root.Position = goal
			return true
		end,
		HoldAt = function(_, _, is_done) return is_done() end,
	}

	local boss_loot = load_mod("features/boss_loot", "@s/features/boss_loot")
	local combat = load_mod("tasks/main/18.combat", "@s/tasks/main/18.combat")

	-- 1. Diamond geometry strictly inside verified cave floor (X=121..238, Z=149..240) with >=13 stud wall margin & >=23 stud center clearance
	local verts = combat.KingBeetleDiamond
	assert(#verts == 4, "King Beetle diamond must have exactly 4 vertices")
	for i, v in ipairs(verts) do
		assert(v.X >= 134 and v.X <= 225, "Vertex " .. i .. " X too close to cave wall: " .. tostring(v.X))
		assert(v.Z >= 162 and v.Z <= 227, "Vertex " .. i .. " Z too close to cave wall: " .. tostring(v.Z))
		local nv = verts[(i % 4) + 1]
		local edge_clr_sq = combat.PointToSegmentDistSq(180, 194, v.X, v.Z, nv.X, nv.Z)
		assert(edge_clr_sq >= 23 * 23, "Diamond edge " .. i .. " passes too close to center! clr=" .. tostring(math.sqrt(edge_clr_sq)))
	end

	-- 2. ChooseNextDiamondStep advances CCW cleanly when clear, reverses when boss blocks upcoming edge, obeys hysteresis
	local idx_clear, dir_clear = combat.ChooseNextDiamondStep(verts, 1, 1, v3(180, 4, 164), nil, 0, 10)
	assert(idx_clear == 2 and dir_clear == 1, "Must proceed CCW 1->2 when clear")
	local idx_avoid, dir_avoid, rev_cd = combat.ChooseNextDiamondStep(verts, 1, 1, v3(180, 4, 164), v3(160, 4, 179), 0, 10)
	assert(idx_avoid == 4 and dir_avoid == -1 and rev_cd > 10, "Must reverse 1->4 when King Beetle blocks edge 1->2")
	local idx_hyst, dir_hyst = combat.ChooseNextDiamondStep(verts, 4, -1, v3(218, 4, 194), v3(199, 4, 209), rev_cd, 10.5)
	assert(idx_hyst == 3 and dir_hyst == -1, "Hysteresis cooldown must prevent instant back-and-forth flipping")

	-- 3. ResolveStandY stays inside BSS <5-stud 3D sphere for low LootHeightOffset tokens
	local kb_stand_y = boss_loot.ResolveStandY(2.0, 4.0, combat.KingBeetleBounds)
	assert(math.abs(kb_stand_y - 2.0) <= 2.5 and kb_stand_y >= 4.0, "King Beetle stand_y invalid: " .. tostring(kb_stand_y))
	local tb_stand_y = boss_loot.ResolveStandY(1.0, 5.0, nil)
	assert(math.abs(tb_stand_y - 1.0) <= 2.5, "Tunnel Bear stand_y must stay within 2.5 studs of low Line token: " .. tostring(tb_stand_y))

	-- 4. End-to-end RunKingBeetle: enters North vertex (not wall-clipped Z=140), runs reactive diamond ticks, collects cave loot ONLY
	Config.Set("king_beetle", true, true)
	Config.Set("tween_enabled", false, true)
	local kb_res = combat.RunKingBeetle()
	assert(kb_res == true, "RunKingBeetle must return true after killing King Beetle")
	assert(moved_to and moved_to.X == 180 and moved_to.Z == 164, "Must enter King Beetle at North diamond vertex (180,4,164), not Z=140")
	assert(#move_dirs >= 3, "Reactive diamond loop must drive Humanoid:Move toward diamond vertices")
	assert(tok_valid1.Parent == nil and tok_valid2.Parent == nil, "Must collect all reachable King Beetle cave tokens despite stuck token")
	assert(tok_blueflower.Parent ~= nil and tok_clover.Parent ~= nil, "Must NOT leave cave to chase Blue Flower/Clover tokens")

	-- Cleanup
	Config.Set("king_beetle", false, true)
	MOCK_REMOTES.IsMobReady = old_is_ready
	MockState.Active = saved_active
	MockState.Context.Cancelled = saved_cancel
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	workspace.FindFirstChild = saved_ws_find
	Vector3 = saved_v3
	MODS["@s/services"] = saved_svc
	MODS["@s/movement"] = saved_mov
	MODS["@s/movement/walk"] = saved_walk
	MODS["@s/movement/tween"] = saved_tween
end)

check("v1.13.7: Continuous flat in-field GlideTo (no TweenService churn, cached noclip, flat field Y, live target tracking)", function()
	local saved_svc = MODS["@s/services"]
	local saved_tween = MODS["@s/movement/tween"]
	local saved_mov = MODS["@s/movement"]
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_char = MockState.Character
	local saved_fpos = MockState.FieldPosition
	local saved_fsize = MockState.FieldSize
	local saved_v3 = Vector3
	local saved_cf = CFrame
	local saved_enum = Enum
	local saved_rp = RaycastParams
	local saved_cave = workspace.Cave
	local saved_active = MockState.Active
	local saved_cancel = MockState.Context.Cancelled
	local saved_cancel2 = MockState.Context.Cancelled2

	local function v3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
		})
	end
	Vector3 = { new = v3, zero = v3(0, 0, 0) }
	CFrame = { new = function(v) return { Position = v } end }
	Enum = { EasingStyle = { Linear = 1 }, EasingDirection = { Out = 1 }, RaycastFilterType = { Include = 1 } }
	RaycastParams = { new = function() return {} end }
	workspace.Cave = {}

	local tween_creates = 0
	local desc_calls = 0
	local hb_sig = signal()
	local stepped_sig = signal()
	hb_sig.Wait = function() return 0.1 end

	local svc = {}
	for k, val in pairs(saved_svc) do svc[k] = val end
	svc.RunService = { Heartbeat = hb_sig, PreRender = hb_sig, Stepped = stepped_sig }
	svc.TweenService = {
		Create = function()
			tween_creates += 1
			error("GlideTo must not allocate TweenService objects!")
		end,
	}
	MODS["@s/services"] = svc

	local char_part = { Parent = {}, CanCollide = true, IsA = function(_, c) return c == "BasePart" end }
	MockState.Character = {
		GetDescendants = function()
			desc_calls += 1
			return { char_part }
		end,
	}
	MockState.Humanoid = { Health = 100, WalkSpeed = 28, Move = function() end }
	MockState.Root = make_part(v3(0, 7, 0))
	MockState.FieldPosition = v3(0, 4, 0) -- stand_y = 7.0
	MockState.FieldSize = v3(80, 0, 80)
	MockState.Active = true
	MockState.Context.Cancelled = nil
	MockState.Context.Cancelled2 = nil

	local tween_mod = load_mod("movement/tween", "@s/movement/tween")
	MODS["@s/movement/tween"] = tween_mod
	local mov = load_mod("movement/init", "@s/movement")
	MODS["@s/movement"] = mov

	Config.Set("tween_enabled", true, true)
	Config.Set("tween_farm", true, true)
	Config.Set("tween_speed", 100, true)

	-- 1. Flat continuous glide across 25 studs (token slightly lower at Y=5.2 -> stays flat at Y=7.0!)
	assert(tween_mod.GlideTo(v3(25, 5.2, 0), 100, nil, nil, true) == true)
	assert(tween_creates == 0, "GlideTo must not create TweenService objects")
	assert(math.abs(MockState.Root.Position.X - 25) < 0.01 and math.abs(MockState.Root.Position.Y - 7.0) < 0.01,
		"GlideTo must arrive flat on stand_y=7.0! got " .. tostring(MockState.Root.Position.X) .. "," .. tostring(MockState.Root.Position.Y))
	assert(desc_calls == 1 and char_part.CanCollide == false, "GlideTo must cache noclip parts continuously across hops")

	-- 2. Second consecutive hop reuses cached noclip (zero extra GetDescendants call!)
	assert(tween_mod.GlideTo(v3(25, 8.5, 20), 100, nil, nil, true) == true)
	assert(desc_calls == 1, "Second glide hop must reuse cached noclip without calling GetDescendants()")
	assert(math.abs(MockState.Root.Position.Y - 7.0) < 0.01, "Second glide hop must remain flat at stand_y=7.0")

	-- 3. Dynamic target tracking follows moving cloud/fuzzbomb without restarting
	local dyn_x = 30
	assert(tween_mod.GlideTo(v3(25, 7, 20), 100, nil, function()
		if dyn_x < 40 then dyn_x += 5 end
		return v3(dyn_x, 22, 20)
	end, true) == true)
	assert(math.abs(MockState.Root.Position.X - 40) < 0.01, "GlideTo must follow moving target smoothly to X=40")

	-- 4. ReleaseGlide immediately restores original CanCollide
	tween_mod.ReleaseGlide()
	assert(char_part.CanCollide == true, "ReleaseGlide must restore original CanCollide=true")

	-- 5. ResolveTweenY keeps flat plane for normal tokens (5.0..9.0) and only dips for sunken tokens (3.0 -> 6.0)
	assert(mov.ResolveTweenY(5.0, 7.0, true, false) == 7.0)
	assert(mov.ResolveTweenY(9.0, 7.0, true, false) == 7.0)
	assert(mov.ResolveTweenY(3.0, 7.0, true, false) == 6.0)

	Config.Set("tween_farm", false, true)
	Config.Set("tween_enabled", false, true)
	MockState.Active = saved_active
	MockState.Context.Cancelled = saved_cancel
	MockState.Context.Cancelled2 = saved_cancel2
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	MockState.Character = saved_char
	MockState.FieldPosition = saved_fpos
	MockState.FieldSize = saved_fsize
	Vector3 = saved_v3
	CFrame = saved_cf
	Enum = saved_enum
	RaycastParams = saved_rp
	workspace.Cave = saved_cave
	MODS["@s/services"] = saved_svc
	MODS["@s/movement/tween"] = saved_tween
	MODS["@s/movement"] = saved_mov
end)

check("v1.13.8: Reactive Tunnel Bear kite, King Beetle proximity dodge & 36 studs/s boss tween cap", function()
	local saved_svc = MODS["@s/services"]
	local saved_mov = MODS["@s/movement"]
	local saved_walk = MODS["@s/movement/walk"]
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_ws_find = workspace.FindFirstChild
	local saved_v3 = Vector3
	local saved_active = MockState.Active
	local saved_cancel = MockState.Context.Cancelled
	local old_is_ready = MOCK_REMOTES.IsMobReady

	local function v3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
		})
	end
	Vector3 = { new = v3, zero = v3(0, 0, 0) }
	local entered_pos = nil
	local tb_ready = true
	local tb_tick = 0
	local last_combat_x = 284
	local max_combat_step = 0
	local tb_tok = { Name = "TBRj", Transparency = 0, Position = v3(440, 3, -45), IsA = function(_, c) return c == "BasePart" end }
	local hb_sig = signal()
	hb_sig.Wait = function()
		if MockState.Root then
			local cur_x = MockState.Root.Position.X
			local delta = math.abs(cur_x - last_combat_x)
			if delta > max_combat_step then max_combat_step = delta end
			last_combat_x = cur_x
		end
		tb_tick += 1
		if tb_tick >= 4 then
			tb_ready = false
		end
		return 0.05
	end
	local svc = {}
	for k, val in pairs(saved_svc) do svc[k] = val end
	svc.RunService = { Heartbeat = hb_sig, PreRender = hb_sig }
	MODS["@s/services"] = svc
	MODS["@s/movement"] = {
		Move = function(pos)
			entered_pos = pos
			MockState.Root.Position = pos
			return true
		end,
	}
	MODS["@s/movement/walk"] = {
		Stopped = function(h) return h.Health == 0 or MockState.Context.Cancelled == true end,
		Jump = function() end,
		WalkTo = function(_, root, goal)
			root.Position = goal
			tb_tok.Parent = nil
			return true
		end,
	}
	local combat = load_mod("tasks/main/18.combat", "@s/tasks/main/18.combat")

	-- 1. Boss tween speed cap (150 -> 36, 65 -> 36, 28 -> 28, 8 -> 16)
	assert(combat.ResolveBossTweenSpeed(150) == 36, "High tween speed must cap at 36 studs/s during boss fights")
	assert(combat.ResolveBossTweenSpeed(65) == 36)
	assert(combat.ResolveBossTweenSpeed(28) == 28, "Lower user tween speed must be respected")
	assert(combat.ResolveBossTweenSpeed(8) == 16)

	-- 2. King Beetle reactive step: follows diamond when far, immediately dodges away when <24 studs inside cave bounds
	local verts = combat.KingBeetleDiamond
	local g_safe, idx_safe, _, _, ev_safe = combat.ComputeKingBeetleStep(verts, 1, 1, v3(180, 4, 164), v3(180, 4, 210), 0, 10)
	assert(ev_safe == false and idx_safe == 2 and g_safe.X == 142 and g_safe.Z == 194,
		"Safe King Beetle step must follow diamond CCW 1->2")
	local g_ev, _, _, _, ev_near = combat.ComputeKingBeetleStep(verts, 2, 1, v3(180, 4, 180), v3(180, 4, 196), 0, 10)
	assert(ev_near == true and g_ev.Z < 180, "King Beetle <24 studs south must trigger immediate north evade! got Z=" .. tostring(g_ev.Z))
	assert(g_ev.X >= 134 and g_ev.X <= 225 and g_ev.Z >= 162 and g_ev.Z <= 227, "Evade must remain strictly inside safe cave bounds")

	-- 3. Tunnel Bear reactive step: probes east when nil, kites at 34-stud standoff, retreats when <26, slips past when cornered
	local tb_probe = combat.ComputeTunnelBearStep(v3(284, 6, -45), nil, 0, -1)
	assert(tb_probe.X > 400, "Must probe east calmly from west entry while Tunnel Bear has not spawned")
	local tb_kite, _, _, tb_j1, tb_ev1 = combat.ComputeTunnelBearStep(v3(380, 6, -45), v3(430, 6, -45), 0, -1)
	assert(tb_j1 == false and tb_ev1 == false and math.abs(tb_kite.X - 396) < 0.01,
		"Tunnel Bear far east must kite to 34-stud standoff (X=396), got " .. tostring(tb_kite.X))
	local tb_ret, _, _, tb_j2, tb_ev2 = combat.ComputeTunnelBearStep(v3(385, 6, -45), v3(400, 6, -45), 0, -1)
	assert(tb_ev2 == true and tb_j2 == false and tb_ret.X < 385,
		"Tunnel Bear <26 studs away must trigger immediate retreat west! got X=" .. tostring(tb_ret.X))
	local tb_slip, slip_dir, _, tb_jump, tb_ev3 = combat.ComputeTunnelBearStep(v3(290, 6, -45), v3(310, 6, -45), 0, -1)
	assert(tb_jump == true and slip_dir == 1 and tb_ev3 == true and tb_slip.X > 310 and math.abs(tb_slip.Z - (-45)) >= 7,
		"Cornered at west wall must jump + hug opposite Z edge to slip past Tunnel Bear")
	local tb_done, slip_after = combat.ComputeTunnelBearStep(v3(332, 6, -38), v3(310, 6, -45), 1, 1)
	assert(slip_after == 0 and tb_done.X > 332 and math.abs(tb_done.Z - (-45)) < 0.1,
		"Once clear past Tunnel Bear, must exit wall-slip and resume centerline kiting")

	-- 4. End-to-end RunTunnelBear: enters west TUNNEL_ENTRY (284, NOT 507!), evades bear via capped tween, sweeps Line loot
	entered_pos = nil
	tb_ready = true
	tb_tick = 0
	local bear_root = { Position = v3(450, 6, -45), Parent = {}, IsA = function(_, c) return c == "BasePart" end }
	local bear_model = {
		Name = "Tunnel Bear (Lvl 9)",
		Parent = {},
		FindFirstChild = function(_, n) if n == "HumanoidRootPart" then return bear_root end return nil end,
		FindFirstChildWhichIsA = function(_, c) if c == "BasePart" then return bear_root end return nil end,
	}
	local fake_col = { GetChildren = function() return { tb_tok } end }
	tb_tok.Parent = fake_col

	workspace.FindFirstChild = function(self, name)
		if name == "Monsters" then return { GetChildren = function() return if tb_ready then { bear_model } else {} end } end
		if name == "Collectibles" then return fake_col end
		return saved_ws_find(self, name)
	end
	MOCK_REMOTES.IsMobReady = function(name) return name == "TunnelBear" and tb_ready end
	MockState.Active = true
	MockState.Context.Cancelled = nil
	MockState.Humanoid = { Health = 100, WalkSpeed = 32, Move = function() end }
	MockState.Root = make_part(v3(284, 6, -46))
	last_combat_x = 284
	max_combat_step = 0
	Config.Set("tunnel_bear", true, true)
	Config.Set("tween_enabled", true, true)
	Config.Set("tween_speed", 150, true) -- must cap to 36 studs/s -> 0.05s * 36 = 1.8 studs/tick max!
	local tb_res = combat.RunTunnelBear()
	assert(tb_res == true, "RunTunnelBear must return true after kill")
	assert(entered_pos and entered_pos.X == 284 and entered_pos.Z == -46,
		"Tunnel Bear MUST enter west entrance (284,6,-46), NOT 507!")
	assert(max_combat_step > 0 and max_combat_step <= 1.85,
		"Boss tween speed must stay capped at 36 studs/s during combat! max_step=" .. tostring(max_combat_step))

	Config.Set("tunnel_bear", false, true)
	Config.Set("tween_enabled", false, true)
	MOCK_REMOTES.IsMobReady = old_is_ready
	MockState.Active = saved_active
	MockState.Context.Cancelled = saved_cancel
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	workspace.FindFirstChild = saved_ws_find
	Vector3 = saved_v3
	MODS["@s/services"] = saved_svc
	MODS["@s/movement"] = saved_mov
	MODS["@s/movement/walk"] = saved_walk
end)

check("v1.13.9: Follow Player dropdown populates server players & 30.follow tracks/clears cleanly", function()
	local saved_svc = MODS["@s/services"]
	local saved_find = MODS["@s/movement/field"].Find
	local saved_fname = MockState.FieldName
	local saved_follow_mod = MODS["@s/tasks/main/30.follow"]
	local saved_ws_find = workspace.FindFirstChild

	local friend_root = { Position = Vector3.new(-320, 20, 125), IsA = function(_, c) return c == "BasePart" end }
	local friend_char = { FindFirstChild = function(_, n) if n == "HumanoidRootPart" then return friend_root end return nil end }
	local friend = { Name = "ZedBee", DisplayName = "Zed", Character = friend_char }
	local ally = { Name = "AlphaBee", DisplayName = "Alpha", Character = nil }
	local all_players = { MockPlayer, friend, ally }

	local svc = {}
	for k, val in pairs(saved_svc) do svc[k] = val end
	svc.Players = {
		GetPlayers = function() return all_players end,
		FindFirstChild = function(_, name)
			for _, p in ipairs(all_players) do
				if p.Name == name then return p end
			end
			return nil
		end,
	}
	MODS["@s/services"] = svc
	workspace.FindFirstChild = function(self, n)
		if n == "ZedBee" or n == "AlphaBee" or n == "GoneBee" then return nil end
		return saved_ws_find(self, n)
	end
	MODS["@s/movement/field"].Find = function(pos)
		if pos and pos.X == -320 then return "Pine Tree Forest" end
		if pos and pos.X == -30 then return "Dandelion Field" end
		return nil
	end

	-- 1. UI schema Follow Player dropdown returns sorted other players (excludes LocalPlayer)
	local farming_schema = load_mod("ui_schema/2.farming", "@s/ui_schema/2.farming")
	local follow_dd = nil
	local function scan(nodes)
		if type(nodes) ~= "table" then return end
		for _, node in ipairs(nodes) do
			if type(node) == "table" then
				if node.ID == "follow" then follow_dd = node end
				scan(node.Children)
			end
		end
	end
	scan(farming_schema.Children)
	assert(follow_dd and follow_dd.Options and type(follow_dd.Options.Values) == "function", "Follow Player dropdown must provide live Options.Values()")
	local plist = follow_dd.Options.Values()
	assert(#plist == 2 and plist[1] == "AlphaBee" and plist[2] == "ZedBee",
		"Follow Player dropdown must list sorted players excluding LocalPlayer")

	-- 2. 30.follow activates on saved target, resolves via Players/DisplayName, respects blacklist & FarmClaimed, clears on None/leave
	Config.Set("follow", "Zed", true) -- DisplayName match
	Config.Set("follow_fields_bl", {}, true)
	local mgr = MODS["@s/core/manager"]
	local state_follow = load_mod("tasks/main/30.follow", "@s/tasks/main/30.follow")
	assert(mgr.EnabledTasks.follow == true, "30.follow must enable Manager.EnabledTasks.follow when saved target is set")
	MockState.FieldName = "Dandelion Field"
	MockState.Context.FarmClaimed = nil
	local r1 = registered_tasks.follow(MockState.Context)
	assert(r1 == "farm" and state_follow.Field == "Pine Tree Forest" and MockState.FieldName == "Pine Tree Forest",
		"30.follow must switch to followed player's field and return 'farm'")

	-- Respects blacklist when player moves into blocked field
	Config.Set("follow_fields_bl", { ["Dandelion Field"] = true }, true)
	friend_root.Position = Vector3.new(-30, 4, 220)
	local r_bl = registered_tasks.follow(MockState.Context)
	assert(r_bl == "farm" and state_follow.Field == "Pine Tree Forest",
		"30.follow must ignore blacklisted fields")

	-- Respects Context.FarmClaimed
	MockState.Context.FarmClaimed = true
	assert(registered_tasks.follow(MockState.Context) == true)
	MockState.Context.FarmClaimed = nil

	-- Clears stale field if player left server
	Config.Set("follow", "GoneBee", true)
	local r_gone = registered_tasks.follow(MockState.Context)
	assert(r_gone == true and state_follow.Field == nil,
		"30.follow must clear stale Field when target left server")

	-- Disables cleanly on "None"
	Config.Set("follow", "None", true)
	local r_none = registered_tasks.follow(MockState.Context)
	assert(r_none == true and mgr.EnabledTasks.follow == nil and state_follow.Field == nil,
		"30.follow must disable cleanly when follow='None'")

	Config.Set("follow_fields_bl", {}, true)
	MockState.FieldName = saved_fname
	MODS["@s/movement/field"].Find = saved_find
	MODS["@s/services"] = saved_svc
	MODS["@s/tasks/main/30.follow"] = saved_follow_mod
	workspace.FindFirstChild = saved_ws_find
end)

check("v1.14.0: Smooth yaw turning, PreRender cadence, ShiftLock/Gyro arbitration, curved GlideTo & boss yaw", function()
	local saved_svc = MODS["@s/services"]
	local saved_v3 = Vector3
	local saved_cf = CFrame
	local saved_enum = Enum
	local saved_active = MockState.Active
	local saved_cancel = MockState.Context.Cancelled
	local saved_cancel2 = MockState.Context.Cancelled2
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_char = MockState.Character
	local saved_fpos = MockState.FieldPosition
	local saved_fsize = MockState.FieldSize
	local saved_gyro = MockState.Gyro
	local saved_tween_mod = MODS["@s/movement/tween"]
	local saved_walk = MODS["@s/movement/walk"]

	local function make_v3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, {})
			end,
		})
	end
	local v3_zero = make_v3(0, 0, 0)
	Vector3 = { new = make_v3, zero = v3_zero }

	local function make_cf(pos, yaw)
		local y = yaw or 0
		return setmetatable({
			Position = pos,
			Yaw = y,
			ToOrientation = function(self)
				return 0, self.Yaw, 0
			end,
		}, {
			__mul = function(a, b)
				return make_cf(a.Position, (a.Yaw or 0) + (b.Yaw or 0))
			end,
		})
	end
	local old_typeof = typeof
	local function mock_typeof(v)
		if type(v) == "table" and v.ToOrientation ~= nil and v.Position ~= nil then
			return "CFrame"
		end
		return old_typeof(v)
	end
	local function load_mod_cf(key, modname)
		local fn, err = loadstring("local typeof = select(1, ...)\n" .. FILES[key], "=" .. modname)
		assert(fn, "Compile failed " .. modname .. ": " .. tostring(err))
		local res = fn(mock_typeof)
		MODS[modname] = res
		return res
	end
	CFrame = {
		new = function(pos)
			return make_cf(pos, 0)
		end,
		Angles = function(_, yaw, _)
			return make_cf(v3_zero, yaw)
		end,
	}
	typeof = mock_typeof
	Enum = {
		MouseBehavior = { LockCenter = 1, Default = 0 },
		EasingStyle = { Linear = 1 },
		EasingDirection = { Out = 1 },
	}
	TweenInfo = { new = function(dur, style, dir) return { Time = dur, EasingStyle = style, EasingDirection = dir } end }

	local prerender_waits = 0
	local hb_waits = 0
	local step_dt = 0.05
	local prerender_sig = {
		Wait = function()
			prerender_waits += 1
			return step_dt
		end,
		Connect = function() return { Disconnect = function() end } end,
	}
	local hb_sig = {
		Wait = function()
			hb_waits += 1
			return step_dt
		end,
		Connect = function() return { Disconnect = function() end } end,
	}
	local stepped_sig = {
		Connect = function() return { Disconnect = function() end } end,
	}
	local uis = { MouseBehavior = 0 }
	local last_goal_cf = nil
	local svc = {}
	for k, val in pairs(saved_svc) do svc[k] = val end
	svc.UserInputService = uis
	svc.RunService = { PreRender = prerender_sig, Heartbeat = hb_sig, Stepped = stepped_sig }
	svc.TweenService = {
		Create = function(_, inst, _, props)
			last_goal_cf = props.CFrame
			local done_cb
			return {
				Completed = { Connect = function(_, fn) done_cb = fn; return { Disconnect = function() end } end },
				Play = function()
					inst.CFrame = props.CFrame
					inst.Position = props.CFrame.Position
					if done_cb then done_cb() end
				end,
				Cancel = function() end,
			}
		end,
	}
	MODS["@s/services"] = svc
	MODS["@s/movement/walk"] = { Stopped = function(h) return h.Health == 0 or MockState.Context.Cancelled == true end }

	local tween = load_mod_cf("movement/tween", "@s/movement/tween")

	-- 1. LookYaw matches Roblox -Z forward convention & WrapAngle takes shortest arc
	assert(math.abs(tween.LookYaw(0, -1) - 0) < 1e-6, "-Z forward must be yaw 0")
	assert(math.abs(tween.LookYaw(1, 0) - (-math.pi / 2)) < 1e-6, "+X east must be yaw -pi/2")
	assert(math.abs(math.abs(tween.LookYaw(0, 1)) - math.pi) < 1e-6, "+Z south must be yaw +-pi")
	assert(math.abs(tween.LookYaw(-1, 0) - (math.pi / 2)) < 1e-6, "-X west must be yaw +pi/2")
	local wrap_delta = tween.WrapAngle(math.rad(-170) - math.rad(170))
	assert(math.abs(wrap_delta - math.rad(20)) < 1e-6, "WrapAngle must choose +20 deg shortest arc across +-180")

	-- 2. StepYaw is frame-rate independent (2 x 0.05s == 1 x 0.10s) with zero overshoot
	local y_two = tween.StepYaw(tween.StepYaw(0, -math.pi / 2, 10.0, 0.05), -math.pi / 2, 10.0, 0.05)
	local y_one = tween.StepYaw(0, -math.pi / 2, 10.0, 0.10)
	assert(math.abs(y_two - y_one) < 1e-5, "StepYaw must be frame-rate independent")
	assert(y_one < 0 and y_one > -math.pi / 2, "StepYaw must approach target smoothly without overshoot")

	-- 3. ShouldAutoRotate defers to ShiftLock and active BodyGyro
	uis.MouseBehavior = Enum.MouseBehavior.Default
	MockState.Gyro = nil
	assert(tween.ShouldAutoRotate() == true, "Auto-rotate should run in normal third-person")
	uis.MouseBehavior = Enum.MouseBehavior.LockCenter
	assert(tween.ShouldAutoRotate() == false, "Auto-rotate must yield to ShiftLock (LockCenter)")
	uis.MouseBehavior = Enum.MouseBehavior.Default
	MockState.Gyro = { Parent = {}, MaxTorque = make_v3(0, 4000, 0) }
	assert(tween.ShouldAutoRotate() == false, "Auto-rotate must yield to active BodyGyro")
	MockState.Gyro = nil

	-- 4. Curved GlideTo multi-hop: hop1 (+X) -> hop2 (+Z) curves smoothly, converges cleanly, resets on ReleaseGlide
	local root_data = {
		Position = make_v3(0, 7, 0),
		CFrame = make_cf(make_v3(0, 7, 0), 0),
		AssemblyLinearVelocity = v3_zero,
		AssemblyAngularVelocity = v3_zero,
	}
	local root = setmetatable({}, {
		__index = root_data,
		__newindex = function(_, k, v)
			root_data[k] = v
			if k == "CFrame" then
				root_data.Position = v.Position
			end
		end,
	})
	MockState.Active = true
	MockState.Context.Cancelled = nil
	MockState.Context.Cancelled2 = nil
	MockState.FieldPosition = make_v3(0, 4, 0)
	MockState.FieldSize = make_v3(80, 1, 80)
	MockState.Root = root
	MockState.Humanoid = { Health = 100, WalkSpeed = 32, Move = function() end }
	MockState.Character = { GetDescendants = function() return {} end }
	Config.Set("tween_enabled", true, true)
	Config.Set("tween_farm", true, true)
	Config.Set("tween_speed", 40, true) -- 2 studs/step at dt=0.05

	step_dt = 0.05
	prerender_waits = 0
	assert(tween.GlideTo(make_v3(10, 7, 0), 40) == true)
	assert(prerender_waits > 0 and hb_waits == 0, "GlideTo must use PreRender cadence before Heartbeat")
	local yaw_after_east = root.CFrame.Yaw
	assert(yaw_after_east < -1.0, "GlideTo east should rotate yaw toward -pi/2, got " .. tostring(yaw_after_east))

	-- Hop 2 turns 90 deg south (+Z > 6 studs away): frame 1 keeps positive X drift (curve), then converges dead-center
	local start_x2, start_z2 = root.Position.X, root.Position.Z
	local first_step_x = nil
	local first_step_yaw = nil
	local prev_wait = prerender_sig.Wait
	local hop2_steps = 0
	prerender_sig.Wait = function()
		if hop2_steps == 1 then
			first_step_x = root.Position.X
			first_step_yaw = root.CFrame.Yaw
		end
		hop2_steps += 1
		prerender_waits += 1
		return step_dt
	end
	assert(tween.GlideTo(make_v3(start_x2, 7, start_z2 + 20), 40) == true)
	prerender_sig.Wait = prev_wait
	assert(first_step_x and first_step_x > start_x2 + 0.1,
		"Curved GlideTo frame 1 after +X->+Z turn must retain +X momentum (got dx=" .. tostring((first_step_x or start_x2) - start_x2) .. ")")
	assert(first_step_yaw and first_step_yaw < yaw_after_east,
		"GlideTo must smoothly sweep yaw from east (-pi/2) toward south (-pi) without snapping")
	assert(math.abs(root.Position.X - start_x2) < 0.05 and math.abs(root.Position.Z - (start_z2 + 20)) < 0.05,
		"Curved GlideTo must lock tight inside 6 studs and finish dead-center without orbiting")

	-- ReleaseGlide clears persistent heading/velocity so next hop starts crisp
	tween.ReleaseGlide()
	local saved_x = root.Position.X
	local saved_z = root.Position.Z
	assert(tween.GlideTo(make_v3(saved_x - 10, 7, saved_z), 40) == true)
	assert(root.CFrame.Yaw > 1.0, "Post-ReleaseGlide hop west should smoothly face +pi/2")

	-- 5. Long-range TweenTo sets destination quaternion yaw facing travel direction
	last_goal_cf = nil
	assert(tween.TweenTo(make_v3(saved_x - 10, 7, saved_z - 50), 50, true) == true)
	assert(last_goal_cf and math.abs(last_goal_cf.Yaw - 0) < 1e-4, "TweenTo north (-Z) goal CFrame must face yaw 0")

	-- 6. Boss combat smooth yaw uses tween.LookYaw/StepYaw & PreRender cadence
	MODS["@s/movement/tween"] = tween
	MODS["@s/movement"] = { Move = function() return true end }
	local combat = load_mod_cf("tasks/main/18.combat", "@s/tasks/main/18.combat")
	local kb_ready = true
	local kb_steps = 0
	local kb_yaws = {}
	local kb_boss_root = { Position = make_v3(180, 4, 210), Parent = {}, IsA = function(_, c) return c == "BasePart" end }
	local kb_model = {
		Name = "King Beetle",
		Parent = {},
		FindFirstChild = function(_, n) if n == "HumanoidRootPart" then return kb_boss_root end return nil end,
		FindFirstChildWhichIsA = function(_, c) if c == "BasePart" then return kb_boss_root end return nil end,
	}
	local saved_ws_find = workspace.FindFirstChild
	local old_is_ready = MOCK_REMOTES.IsMobReady
	workspace.FindFirstChild = function(self, name)
		if name == "Monsters" then return { GetChildren = function() return if kb_ready then { kb_model } else {} end } end
		if name == "Collectibles" then return { GetChildren = function() return {} end } end
		return saved_ws_find(self, name)
	end
	MOCK_REMOTES.IsMobReady = function(name) return name == "King Beetle Cave" and kb_ready end
	prerender_sig.Wait = function()
		kb_steps += 1
		table.insert(kb_yaws, root.CFrame.Yaw)
		if kb_steps >= 4 then kb_ready = false end
		return 0.05
	end
	root.CFrame = make_cf(make_v3(180, 4, 164), 0)
	Config.Set("king_beetle", true, true)
	Config.Set("tween_enabled", true, true)
	Config.Set("tween_speed", 60, true)
	combat.RunKingBeetle()
	assert(kb_steps >= 4 and #kb_yaws >= 4, "King Beetle fight must step on PreRender cadence under tween mode")
	assert(kb_yaws[2] ~= 0 and kb_yaws[4] ~= kb_yaws[2],
		"King Beetle boss stepping must smoothly rotate yaw each frame instead of freezing at 0")

	Config.Set("king_beetle", false, true)
	Config.Set("tween_enabled", false, true)
	Config.Set("tween_farm", false, true)
	workspace.FindFirstChild = saved_ws_find
	MOCK_REMOTES.IsMobReady = old_is_ready
	typeof = old_typeof
	Vector3 = saved_v3
	CFrame = saved_cf
	Enum = saved_enum
	MODS["@s/services"] = saved_svc
	MODS["@s/movement/tween"] = saved_tween_mod
	MODS["@s/movement/walk"] = saved_walk
	MockState.Active = saved_active
	MockState.Context.Cancelled = saved_cancel
	MockState.Context.Cancelled2 = saved_cancel2
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	MockState.Character = saved_char
	MockState.FieldPosition = saved_fpos
	MockState.FieldSize = saved_fsize
	MockState.Gyro = saved_gyro
end)

check("v1.14.0: High WalkSpeed token collection (proportional brake, 3D sphere, server confirm + recenter, duped & falling)", function()
	local saved_svc = MODS["@s/services"]
	local saved_mov = MODS["@s/movement"]
	local saved_v3 = Vector3
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_fpos = MockState.FieldPosition
	local saved_fname = MockState.FieldName
	local saved_cancel = MockState.Context.Cancelled
	local saved_cancel2 = MockState.Context.Cancelled2
	local saved_rp = RaycastParams
	local saved_cave = workspace.Cave
	local saved_enum = Enum
	local saved_get_field = MODS["@s/tasks/farm/get_field"]
	local saved_duped_task = registered_tasks.dupedtokens

	local function v3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
		})
	end
	Vector3 = { new = v3, zero = v3(0, 0, 0) }
	RaycastParams = { new = function() return {} end }
	workspace.Cave = {}
	Enum = { RaycastFilterType = { Include = 1 }, EasingStyle = { Linear = 1 }, EasingDirection = { Out = 1 } }

	local move_calls = {}
	local step_hook = nil
	local pre_sig = signal()
	pre_sig.Wait = function()
		if step_hook then step_hook() end
		return 0.016
	end
	local hb_sig = signal()
	hb_sig.Wait = function()
		if step_hook then step_hook() end
		return 0.016
	end
	local svc = {}
	for k, val in pairs(saved_svc) do svc[k] = val end
	svc.RunService = { PreRender = pre_sig, Heartbeat = hb_sig, Stepped = signal() }
	MODS["@s/services"] = svc

	local root = make_part(v3(0, 7, 0))
	local hum = {
		Health = 100,
		WalkSpeed = 100,
		Move = function(_, vec)
			table.insert(move_calls, vec)
		end,
	}
	MockState.Root = root
	MockState.Humanoid = hum
	MockState.FieldPosition = v3(0, 4, 0)
	MockState.FieldName = "Rose Field"
	MockState.Context.Cancelled = nil
	MockState.Context.Cancelled2 = nil
	Config.Set("tween_enabled", false, true)
	Config.Set("tween_farm", false, true)

	local mov = load_mod("movement/init", "@s/movement")
	local items = MODS["@s/listeners/state"].Items
	items.TokensIdMap = items.TokensIdMap or {}

	-- 1. Tracked token at (10, 7, 0): at 3.2 studs w/ WS=100 (brake_d=3.6, floor=0.55) trims lightly without crawling;
	--    on arrival (<=3.0 XZ, <4.2 3D) holds briefly (ping-aware 0.10-0.18s), recenters only if drifted >3.0 XZ, exits on Collect, returns false;
	--    expired ghost tokens (End <= os.clock()) are purged immediately with zero Move calls.
	local tok_bucket = { [404] = v3(10, 7, 0) }
	items.TokensIdMap[404] = { End = os.clock() + 10, Bucket1 = tok_bucket }
	root.Position = v3(6.8, 7, 0) -- 3.2 studs away (inside brake_d=3.6, outside 3.0 arrive gate)
	move_calls = {}
	local tick = 0
	step_hook = function()
		tick += 1
		if tick == 1 then
			-- Arrive at (8.5, 7, 0) -> 1.5 studs from token
			root.Position = v3(8.5, 7, 0)
		elseif tick == 2 then
			-- Momentum overshoot to (14.5, 7, 0) -> 4.5 studs past token (> 3.5 recenter threshold!)
			root.Position = v3(14.5, 7, 0)
		elseif tick == 3 then
			-- Pull back and server fires CollectibleEvent("Collect")
			root.Position = v3(10.0, 7, 0)
			tok_bucket[404] = nil
			items.TokensIdMap[404] = nil
		end
	end
	local fp_res = mov.FarmParticle(v3(10, 7, 0), 4, tok_bucket, 404, true)
	step_hook = nil
	assert(fp_res == false, "WalkSpeed tracked token must return false so run_fallback() chains to next token")
	assert(#move_calls >= 3, "Expected approach + hold + recenter Move calls, got " .. tostring(#move_calls))
	local c1 = move_calls[1]
	assert(c1.X >= 0.55 and c1.X < 1.0, "At 4.0 studs w/ WS=100 (brake_d=4.5), Move X must keep >=55 studs/s floor (got " .. tostring(c1.X) .. ")")
	local saw_recenter_west = false
	for _, mc in ipairs(move_calls) do
		if mc.X < 0 then saw_recenter_west = true end
	end
	assert(saw_recenter_west, "Hold loop must steer back (-X) when high-WS momentum overshoots past 3.5 studs")

	-- 1b. Expired ghost token purged immediately without walking or waiting
	tok_bucket[405] = v3(30, 7, 0)
	items.TokensIdMap[405] = { End = os.clock() - 1, Bucket1 = tok_bucket }
	move_calls = {}
	assert(mov.FarmParticle(v3(30, 7, 0), 4, tok_bucket, 405, true) == false)
	assert(tok_bucket[405] == nil and items.TokensIdMap[405] == nil and #move_calls == 0,
		"Expired token must be purged immediately without any Move call")

	-- 2. Duped token walk (22.dupedtokens): live re-steer when player drifts perpendicular + stop inside 2.0 studs
	items.DupedTokens = items.DupedTokens or {}
	table.clear(items.DupedTokens)
	local duped_tok = { Position = v3(10, 7, 0), IconId = "rbxassetid://1", End = os.clock() + 10 }
	items.DupedTokens[1] = duped_tok
	Config.Values["duped_tokens_wl"] = { ["rbxassetid://1"] = true }
	MODS["@s/tasks/farm/get_field"] = function() return "Rose Field" end
	load_mod("utils/constants/duped_tokens", "@s/utils/constants/duped_tokens")
	load_mod("tasks/farm/duped/22.dupedtokens", "@s/tasks/farm/duped/22.dupedtokens")
	root.Position = v3(0, 7, 0)
	move_calls = {}
	tick = 0
	step_hook = function()
		tick += 1
		if tick == 1 then
			-- Simulate lateral overshoot (+Z drift): next Move MUST steer -Z (old frozen move_dir stayed Z=0!)
			root.Position = v3(6, 7, 5)
		elseif tick == 2 then
			root.Position = v3(9.5, 7, 0.5)
		elseif tick == 3 then
			duped_tok.ChargeStart = os.clock() - 2 -- finish hold after stopping at center
		end
	end
	registered_tasks.dupedtokens(MockState.Context)
	step_hook = nil
	local saw_z_correction = false
	local saw_stop = false
	for _, mc in ipairs(move_calls) do
		if mc.Z < -0.1 then saw_z_correction = true end
		if mc.X == 0 and mc.Z == 0 then saw_stop = true end
	end
	assert(saw_z_correction, "dupedtokens walk must re-steer dynamically (-Z) instead of freezing initial move_dir")
	assert(saw_stop, "dupedtokens walk must brake to Move(0,0,0) on arrival instead of running past")
	table.clear(items.DupedTokens)

	-- 3. falling/farm.luau at WS=120: must NOT inflate radius 5.0 -> 7.0 & must steer back inside circle if drifted
	local falling_farm = load_mod("tasks/farm/falling/farm", "@s/tasks/farm/falling/farm")
	hum.WalkSpeed = 120
	local fall_tgt = v3(10, 4, 0)
	local fall_bucket = { [fall_tgt] = { End = os.clock() + 5 } }
	root.Position = v3(4.2, 7, 0) -- 5.8 studs away (old code inflated 5.0->7.0 and stopped outside!)
	move_calls = {}
	tick = 0
	step_hook = function()
		tick += 1
		if tick == 1 then
			root.Position = v3(8.0, 7, 0) -- inside 5.0
		elseif tick == 2 then
			root.Position = v3(16.0, 7, 0) -- drifted outside 5.0 during hold!
		elseif tick == 3 then
			fall_bucket[fall_tgt] = nil
		end
	end
	local ff_ok = falling_farm(MockState.Context, fall_bucket, fall_tgt, 25, false)
	step_hook = nil
	assert(ff_ok == true)
	assert(move_calls[1] and move_calls[1].X >= 0.48 and move_calls[1].X < 1.0,
		"falling/farm must keep moving at 5.8 studs (no radius inflation past 5.0) and trim gently (got " .. tostring(move_calls[1] and move_calls[1].X) .. ")")
	local saw_hold_back = false
	for _, mc in ipairs(move_calls) do
		if mc.X < -0.1 then saw_hold_back = true end
	end
	assert(saw_hold_back, "falling/farm hold must steer back inside circle if momentum drifted player out")

	Config.Values["duped_tokens_wl"] = {}
	registered_tasks.dupedtokens = saved_duped_task
	MODS["@s/tasks/farm/get_field"] = saved_get_field
	MODS["@s/services"] = saved_svc
	MODS["@s/movement"] = saved_mov
	Vector3 = saved_v3
	RaycastParams = saved_rp
	workspace.Cave = saved_cave
	Enum = saved_enum
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	MockState.FieldPosition = saved_fpos
	MockState.FieldName = saved_fname
	MockState.Context.Cancelled = saved_cancel
	MockState.Context.Cancelled2 = saved_cancel2
end)

check("v1.14.2: LosFilter includes FieldDecos/Toys/NPCs, Pathfind retry skips smoothing + sidesteps, cannon verifies landing", function()
	local saved_ws_find = workspace.FindFirstChild
	local saved_rp = RaycastParams
	local saved_enum = Enum
	local saved_svc = MODS["@s/services"]
	local saved_walk = MODS["@s/movement/walk"]
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_char = MockState.Character
	local saved_active = MockState.Active
	local saved_cancel = MockState.Context.Cancelled
	local saved_v3 = Vector3
	local saved_use_toy = MODS["@s/movement/pathfinding/paths/toys"]
	local saved_search = MODS["@s/movement/pathfinding/search"]
	local saved_fn = MODS["@s/movement/pathfinding/find_nodes"]
	local saved_rr = MODS["@s/movement/pathfinding/route_rules"]
	local saved_run_custom = MODS["@s/movement/pathfinding/paths"]
	local saved_wp = MODS["@s/movement/pathfinding/mesh_data/waypoints"]
	local saved_conn = MODS["@s/movement/pathfinding/mesh_data/connections"]
	local saved_er = MODS["@s/movement/pathfinding/mesh_data/edge_rules"]
	local saved_nr = MODS["@s/movement/pathfinding/mesh_data/node_rules"]
	local saved_cl = MODS["@s/movement/pathfinding/mesh_data/cannonlinks"]
	local saved_jl = MODS["@s/movement/pathfinding/mesh_data/jumplinks"]
	local saved_cc = MODS["@s/movement/pathfinding/paths/cannon_costs"]
	local saved_lf = MODS["@s/movement/pathfinding/los_filter"]
	local saved_kin = MODS["@s/movement/pathfinding/kinematics"]
	local saved_tween = MODS["@s/movement/tween"]

	local function v3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
		})
	end
	Vector3 = { new = v3, zero = v3(0, 0, 0) }
	Enum = { RaycastFilterType = { Include = 1 }, EasingStyle = { Linear = 1 }, EasingDirection = { Out = 1 } }
	RaycastParams = { new = function() return {} end }

	-- 1. LosFilter includes FieldDecos, Toys, NPCs, and standalone Decorations BaseParts
	local seen_folders = {}
	local deco_part = { Name = "MushroomStem", IsA = function(_, c) return c == "BasePart" end }
	local deco_model = { Name = "BigTree", IsA = function(_, c) return c == "Model" end }
	workspace.FindFirstChild = function(self, name)
		seen_folders[name] = { Name = name, GetDescendants = function() return { deco_part, deco_model } end }
		return seen_folders[name]
	end
	local lf = load_mod("movement/pathfinding/los_filter", "@s/movement/pathfinding/los_filter")
	lf.Reset()
	local params = lf.GetParams()
	assert(params and params.FilterDescendantsInstances, "LosFilter.GetParams must build params")
	local found_names = {}
	for _, inst in ipairs(params.FilterDescendantsInstances) do
		found_names[inst.Name] = true
	end
	for _, req in ipairs({ "Map", "Gates", "Leaderboards", "FieldDecos", "Toys", "NPCs", "MushroomStem", "BigTree" }) do
		assert(found_names[req], "LosFilter missing obstacle filter entry: " .. req)
	end

	-- 2. Pathfind: smooths collinear nodes on attempt 0, walks RAW unsmoothed nodes on attempt 1+, and sidesteps when stuck
	local walk_targets = {}
	local nudge_calls = {}
	local attempt_fail_done = false
	MODS["@s/movement/pathfinding/mesh_data/waypoints"] = {}
	MODS["@s/movement/pathfinding/mesh_data/connections"] = {}
	MODS["@s/movement/pathfinding/mesh_data/edge_rules"] = {}
	MODS["@s/movement/pathfinding/mesh_data/node_rules"] = {}
	MODS["@s/movement/pathfinding/mesh_data/cannonlinks"] = {}
	MODS["@s/movement/pathfinding/mesh_data/jumplinks"] = {}
	MODS["@s/movement/pathfinding/paths/cannon_costs"] = { Costs = {} }
	MODS["@s/movement/pathfinding/los_filter"] = { GetParams = function() return nil end, Reset = function() end }
	MODS["@s/movement/pathfinding/route_rules"] = function() return nil end
	MODS["@s/movement/pathfinding/paths"] = function() return nil end
	MODS["@s/movement/pathfinding/find_nodes"] = function() return 1, 5 end
	local raw_route = {
		{ Position = v3(-92, 1, 123), Label = "" },
		{ Position = v3(-92, 1, 136), Label = "" },
		{ Position = v3(-92, 1, 149), Label = "" },
		{ Position = v3(-92, 1, 162), Label = "" },
	}
	MODS["@s/movement/pathfinding/search"] = function() return raw_route end
	MODS["@s/movement/pathfinding/kinematics"] = load_mod("movement/pathfinding/kinematics", "@s/movement/pathfinding/kinematics")
	MODS["@s/movement/walk"] = {
		HorizontalDistanceSquared = function(a, b) local dx, dz = b.X - a.X, b.Z - a.Z return dx * dx + dz * dz end,
		Stopped = function(h) return h.Health == 0 or MockState.Context.Cancelled == true end,
		InAir = function() return false end,
		Jump = function() end,
		WaitUntilLanded = function() return true end,
		MoveTowardFor = function(_, _, goal)
			table.insert(nudge_calls, goal)
			return true
		end,
		WalkTo = function(_, _, target)
			table.insert(walk_targets, target)
			if not attempt_fail_done then
				attempt_fail_done = true
				return false -- simulate getting stuck on mushroom stem on attempt 0
			end
			return true
		end,
	}
	local svc = {}
	for k, val in pairs(saved_svc) do svc[k] = val end
	svc.WaitWhile = function(cond) return not cond() end
	MODS["@s/services"] = svc
	MockState.Active = true
	MockState.Context.Cancelled = nil
	MockState.Root = make_part(v3(-92, 1, 123))
	MockState.Humanoid = { Health = 100, WalkSpeed = 60, Move = function() end }
	MockState.Character = {}
	Config.Set("tween_enabled", false, true)

	local pf = load_mod("movement/pathfinding/init", "@s/movement/pathfinding/init")
	local ok = pf.Pathfind(v3(-92, 1, 162), "Mountain Top Field")
	assert(ok == true, "Pathfind must recover cleanly on retry using raw unsmoothed nodes")
	assert(#nudge_calls == 1 and math.abs(nudge_calls[1].X - (-92)) >= 6,
		"Pathfind retry stuck at same position must sidestep ~7 studs perpendicular before re-pathing")
	-- Attempt 0 merged 4 collinear nodes -> 2 targets (failed on #1); Attempt 1 walked ALL 4 raw nodes (1 + 4 = 5)
	assert(#walk_targets == 5, "Attempt 0 must smooth (1 failed target) and Attempt 1 must walk all 4 raw nodes (got " .. tostring(#walk_targets) .. ")")

	-- 3. cannon.luau (duration=0, Mountain Top Field) returns false if landing missed >30 studs
	MODS["@s/movement/pathfinding/paths/toys"] = function() return true end
	local cannon = load_mod("movement/pathfinding/paths/cannon", "@s/movement/pathfinding/paths/cannon")
	MockState.Root.Position = v3(-233, 18, 349) -- failed to reach Mountain Top
	assert(cannon(v3(72, 174, -189), 2.25, 0) == false, "duration=0 cannon shot landing >30 studs away must return false")
	MockState.Root.Position = v3(75, 174, -185) -- landed cleanly within 30 studs
	assert(cannon(v3(72, 174, -189), 2.25, 0) == true, "duration=0 cannon shot landing <=30 studs away must return true")

	workspace.FindFirstChild = saved_ws_find
	RaycastParams = saved_rp
	Enum = saved_enum
	MODS["@s/services"] = saved_svc
	MODS["@s/movement/walk"] = saved_walk
	MODS["@s/movement/pathfinding/paths/toys"] = saved_use_toy
	MODS["@s/movement/pathfinding/search"] = saved_search
	MODS["@s/movement/pathfinding/find_nodes"] = saved_fn
	MODS["@s/movement/pathfinding/route_rules"] = saved_rr
	MODS["@s/movement/pathfinding/paths"] = saved_run_custom
	MODS["@s/movement/pathfinding/mesh_data/waypoints"] = saved_wp
	MODS["@s/movement/pathfinding/mesh_data/connections"] = saved_conn
	MODS["@s/movement/pathfinding/mesh_data/edge_rules"] = saved_er
	MODS["@s/movement/pathfinding/mesh_data/node_rules"] = saved_nr
	MODS["@s/movement/pathfinding/mesh_data/cannonlinks"] = saved_cl
	MODS["@s/movement/pathfinding/mesh_data/jumplinks"] = saved_jl
	MODS["@s/movement/pathfinding/paths/cannon_costs"] = saved_cc
	MODS["@s/movement/pathfinding/los_filter"] = saved_lf
	MODS["@s/movement/pathfinding/kinematics"] = saved_kin
	MODS["@s/movement/tween"] = saved_tween
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	MockState.Character = saved_char
	MockState.Active = saved_active
	MockState.Context.Cancelled = saved_cancel
	Vector3 = saved_v3
end)

check("v1.14.3: Client-side swept-touch & ghost-touch telemetry (WalkSpeed vs Tween, unique ID dedupe, late confirm, Totals delta)", function()
	local saved_v3 = Vector3
	local function v3(x, y, z)
		return { X = x, Y = y, Z = z }
	end
	Vector3 = { new = v3, zero = v3(0, 0, 0) }
	local tt = load_mod("utils/token_telemetry", "@s/utils/token_telemetry")
	tt.Reset({ Totals = { Collectibles = { Honey = 100, Strawberry = 10 } } })

	-- 1. Swept segment catches tunneling across 5-stud sphere even when both endpoints sit >5 studs away!
	assert(tt.SegmentDistSq3D(0, 7, 0, 20, 7, 0, 10, 7, 2) == 4, "Closest point on segment should be (10,7,0) -> d^2=4")
	assert(tt.SegmentDistSq3D(0, 7, 0, 20, 7, 0, 10, 7, 6) == 36, "Outside 5-stud sphere -> d^2=36")

	-- 2. WalkSpeed: token #1 swept across + confirmed + duplicate Collect ignored (0% false/dup)
	tt.RecordSpawn(1, v3(10, 7, 0), 10, "WalkSpeed")
	tt.RecordAttempt(1, v3(10, 7, 0), "WalkSpeed")
	assert(tt.RecordSweep(1, v3(10, 7, 0), 0, 7, 0, 20, 7, 0, "WalkSpeed") == true)
	assert(tt.RecordCollect(1, "WalkSpeed") == true)
	assert(tt.RecordCollect(1, "WalkSpeed") == false, "Duplicate Collect must NOT double-count Confirmed")

	-- 3. WalkSpeed: token #2 swept -> timeout (Unconfirmed=1) -> late Collect (Unconfirmed->0, LateConfirmed=1, Confirmed=2)
	tt.RecordSpawn(2, v3(30, 7, 0), 10, "WalkSpeed")
	tt.RecordAttempt(2, v3(30, 7, 0), "WalkSpeed")
	assert(tt.RecordSweep(2, v3(30, 7, 0), 20, 7, 0, 40, 7, 0, "WalkSpeed") == true)
	tt.RecordTimeout(2, "WalkSpeed")
	assert(tt.GetSnapshot().WalkSpeed.Unconfirmed == 1 and tt.GetSnapshot().WalkSpeed.Confirmed == 1)
	assert(tt.RecordCollect(2, "WalkSpeed") == true)
	assert(tt.GetSnapshot().WalkSpeed.Unconfirmed == 0 and tt.GetSnapshot().WalkSpeed.LateConfirmed == 1 and tt.GetSnapshot().WalkSpeed.Confirmed == 2)

	-- 4. Tween: token #3 swept -> timeout -> silent expiry (GhostTouches=1, Expired=1, Confirmed stays 0!)
	tt.RecordSpawn(3, v3(50, 7, 0), 10, "Tween")
	tt.RecordAttempt(3, v3(50, 7, 0), "Tween")
	assert(tt.RecordSweep(3, v3(50, 7, 0), 40, 7, 0, 60, 7, 0, "Tween") == true)
	tt.RecordTimeout(3, "Tween")
	tt.RecordExpire(3)
	-- 5. Tween: token #4 swept -> explicit Destroy (GhostTouches=2, Destroyed=1, Confirmed stays 0!)
	tt.RecordSpawn(4, v3(70, 7, 0), 10, "Tween")
	tt.RecordAttempt(4, v3(70, 7, 0), "Tween")
	assert(tt.RecordSweep(4, v3(70, 7, 0), 60, 7, 0, 80, 7, 0, "Tween") == true)
	tt.RecordDestroy(4, "Tween")

	local snap = tt.GetSnapshot()
	assert(snap.FalseReports == 0, "Structural guarantee: zero false client reports")
	assert(snap.WalkSpeed.Confirmed == 2 and snap.WalkSpeed.DupEvents == 1 and snap.WalkSpeed.GhostTouches == 0)
	assert(snap.Tween.Confirmed == 0 and snap.Tween.GhostTouches == 2 and snap.Tween.Expired == 1 and snap.Tween.Destroyed == 1)
	assert(tt.GetTotalsDelta({ Totals = { Collectibles = { Honey = 105, Strawberry = 12 } } }) == 7)
	local summary = tt.FormatSummary({ Totals = { Collectibles = { Honey = 105, Strawberry = 12 } } })
	assert(summary:find("WS conf=2/2", 1, true) and summary:find("TW conf=0/2", 1, true) and summary:find("d=+7", 1, true),
		"Unexpected telemetry summary: " .. tostring(summary))

	-- 6. Soft backoff retry: miss #1 keeps CanTarget=false during 0.35s backoff, miss #2 returns 2 (drop)
	tt.RecordSpawn(5, v3(90, 7, 0), 10, "WalkSpeed")
	assert(tt.CanTarget(5, os.clock()) == true)
	local f1 = tt.RecordTimeout(5, "WalkSpeed", 0.35)
	assert(f1 == 1 and tt.CanTarget(5, os.clock()) == false and tt.CanTarget(5, os.clock() + 0.4) == true,
		"Timeout #1 must return 1 and soft-backoff for 0.35s")
	local f2 = tt.RecordTimeout(5, "WalkSpeed", 0.35)
	assert(f2 == 2, "Timeout #2 must return 2 so FarmParticle drops unreachable token")

	-- 7. FarmParticle: 100% speed at 5.0 studs + soft-backoff keeps bucket[id] on miss #1, drops on miss #2
	local saved_svc = MODS["@s/services"]
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_fpos = MockState.FieldPosition
	local saved_cancel = MockState.Context.Cancelled
	local saved_cancel2 = MockState.Context.Cancelled2
	local saved_rp = RaycastParams
	local saved_cave = workspace.Cave
	local saved_enum = Enum
	local saved_mov = MODS["@s/movement"]
	local saved_player_ping = MockPlayer.GetNetworkPing
	local function mkv3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return mkv3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
		})
	end
	Vector3 = { new = mkv3, zero = mkv3(0, 0, 0) }
	RaycastParams = { new = function() return {} end }
	workspace.Cave = {}
	Enum = { RaycastFilterType = { Include = 1 }, EasingStyle = { Linear = 1 }, EasingDirection = { Out = 1 } }
	MockPlayer.GetNetworkPing = function() return 0.14 end
	local move_xs = {}
	local pre = signal()
	pre.Wait = function() return 0.05 end
	local svc = {}
	for k, val in pairs(saved_svc) do svc[k] = val end
	svc.RunService = { PreRender = pre, Heartbeat = pre, Stepped = signal() }
	MODS["@s/services"] = svc
	local r_part = make_part(mkv3(5.0, 7, 0)) -- 5.0 studs from (10,7,0) -> outside 4.5 brake_d -> scale MUST be 1.0!
	MockState.Root = r_part
	MockState.Humanoid = { Health = 100, WalkSpeed = 100, Move = function(_, vec) table.insert(move_xs, vec.X) end }
	MockState.FieldPosition = mkv3(0, 4, 0)
	MockState.Context.Cancelled = nil
	MockState.Context.Cancelled2 = nil
	Config.Set("tween_enabled", false, true)
	Config.Set("tween_farm", false, true)
	local mov = load_mod("movement/init", "@s/movement")
	local items = MODS["@s/listeners/state"].Items
	items.TokensIdMap = items.TokensIdMap or {}
	local sb = { [777] = mkv3(10, 7, 0) }
	items.TokensIdMap[777] = { End = os.clock() + 10, Bucket1 = sb }
	-- Confirm full speed at 5.0 studs, then move inside core (8.5,7,0) and let ping-aware hold time out #1
	local step_i = 0
	pre.Wait = function()
		step_i += 1
		if step_i == 1 then r_part.Position = mkv3(8.5, 7, 0) end
		return 0.05
	end
	assert(mov.FarmParticle(mkv3(10, 7, 0), 4, sb, 777, true) == false)
	assert(move_xs[1] and math.abs(move_xs[1] - 1.0) < 1e-4,
		"WalkSpeed must stay 100% full speed at 5.0 studs (outside 4.5-stud trim), got " .. tostring(move_xs[1]))
	assert(sb[777] ~= nil, "Timeout #1 must NOT delete bucket[id] (soft backoff keeps in-flight Collect alive)")
	assert(tt.CanTarget(777, os.clock()) == false, "Timeout #1 must put token 777 into retry backoff")
	-- Timeout #2 drops unreachable token cleanly
	r_part.Position = mkv3(8.5, 7, 0)
	assert(mov.FarmParticle(mkv3(10, 7, 0), 4, sb, 777, true) == false)
	assert(sb[777] == nil, "Timeout #2 must drop unreachable token from bucket")

	MockPlayer.GetNetworkPing = saved_player_ping
	MODS["@s/services"] = saved_svc
	MODS["@s/movement"] = saved_mov
	RaycastParams = saved_rp
	workspace.Cave = saved_cave
	Enum = saved_enum
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	MockState.FieldPosition = saved_fpos
	MockState.Context.Cancelled = saved_cancel
	MockState.Context.Cancelled2 = saved_cancel2
	tt.Reset()
	Vector3 = saved_v3
end)

check("v1.15.0: Edge-penalty A*, Token Chain AI, Boss Overhaul (Crab/BugRun/BattleToken) & Gather Patterns", function()
	local saved_v3 = Vector3
	local saved_ws_find = workspace.FindFirstChild
	local old_is_ready = MOCK_REMOTES.IsMobReady
	local function mkv3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return mkv3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
		})
	end
	Vector3 = { new = mkv3, zero = mkv3(0, 0, 0) }

	-- 1. Ephemeral edge penalty routes A* around failed edge (1->2->4 penalized -> chooses 1->3->4)
	local rr = load_mod("movement/pathfinding/route_rules", "@s/movement/pathfinding/route_rules")
	local search = load_mod("movement/pathfinding/search", "@s/movement/pathfinding/search")
	rr.ClearEdgePenalties()
	rr.PenalizeEdge(1, 2, 30)
	local pens = rr.GetEdgePenalties()
	assert(pens and pens[1] and pens[1][2] and pens[1][2] > 0, "PenalizeEdge must store active edge penalty")
	local wps = { mkv3(0, 0, 0), mkv3(10, 0, 0), mkv3(10, 0, 12), mkv3(20, 0, 0) }
	local conns = { [1] = { [2] = "", [3] = "" }, [2] = { [4] = "" }, [3] = { [4] = "" }, [4] = {} }
	local p_norm = search(wps, conns, 1, 4, wps[1], wps[4], nil, nil, { WalkSpeed = 28 })
	local p_pen = search(wps, conns, 1, 4, wps[1], wps[4], nil, nil, { WalkSpeed = 28, EdgePenalties = pens })
	assert(p_norm and p_norm[1].Id == 2, "Unpenalized route should take direct node 2 (always-on Id)")
	assert(p_pen and p_pen[1].Id == 3, "Penalized route must detour via node 3 instead of looping through stuck edge 1->2")
	rr.ClearEdgePenalties()

	-- 2. TokenScorer: reachability gate, hive-profile weighting, 2-step cluster & urgency boost
	local ts = load_mod("utils/token_scorer", "@s/utils/token_scorer")
	assert(ts.IsReachable(100 * 100, 1.0, 50) == false, "100 studs at 50 WS with 1.0s left must be pruned")
	assert(ts.IsReachable(20 * 20, 2.0, 50) == true, "20 studs at 50 WS with 2.0s left must be reachable")
	assert(ts.GetWeight("Blue", "Blue Boost") > ts.GetWeight("Blue", "Red Boost"), "Blue profile must prefer Blue Boost")
	assert(ts.GetWeight("Red", "Precision") > ts.GetWeight("Red", "Blue Boost"), "Red profile must prefer Precision")
	local sc_solo = ts.ScoreCandidate(15 * 15, 6.0, 50, 1.0, 0)
	local sc_cluster = ts.ScoreCandidate(15 * 15, 6.0, 50, 1.0, 3)
	local sc_urgent = ts.ScoreCandidate(15 * 15, 2.0, 50, 1.0, 0)
	assert(sc_cluster > sc_solo and sc_urgent > sc_solo, "Cluster & urgency must outscore isolated long-lived token")

	-- 3. Gather Patterns: deterministic cycle anchored to sprinkler & clamped inside field bounds
	local pat = load_mod("movement/patterns", "@s/movement/patterns")
	pat.Reset()
	local fp, fs = mkv3(0, 4, 0), mkv3(80, 0, 80)
	local pt1 = pat.GetNextPoint("Diamonds", fp, fs, mkv3(50, 4, 50))
	local pt2 = pat.GetNextPoint("Diamonds", fp, fs, mkv3(0, 4, 0))
	assert(pt1 and math.abs(pt1.X) <= fs.X * 0.42 + 0.01 and math.abs(pt1.Z) <= fs.Z * 0.42 + 0.01,
		"Pattern point must clamp strictly inside field bounds even for edge sprinkler")
	assert(pt2 and (pt2.X ~= pt1.X or pt2.Z ~= pt1.Z), "Diamonds must advance through distinct waypoints")
	local st = pat.GetNextPoint("Stationary", fp, fs, mkv3(10, 4, -8))
	assert(st and st.X == 10 and st.Z == -8, "Stationary pattern must anchor directly on sprinkler")

	-- 4. Boss Overhaul: Coconut Crab dodges falling coconut & body, BattleToken ignores near-boss tokens, BugRun picks nearest
	local combat = load_mod("tasks/main/18.combat", "@s/tasks/main/18.combat")
	local center = mkv3(-260, 70, 470)
	local coco_dodge = combat.ComputeCoconutCrabStep(center, center, 0, nil, { [mkv3(center.X + 4, 70, center.Z)] = true })
	assert(coco_dodge.X < center.X, "Must dodge west away from falling coconut east of player")
	local body_dodge = combat.ComputeCoconutCrabStep(center, center, 0, mkv3(center.X, 70, center.Z + 10), nil)
	assert(body_dodge.Z < center.Z, "Must dodge north away from Coconut Crab body south of player")

	local items = MODS["@s/listeners/state"].Items
	items.Field = items.Field or {}
	items.Field["King Beetle Cave"] = {
		TokenLink = { [1] = mkv3(140, 4, 165), [2] = mkv3(180, 4, 194) },
		BuffToken = {},
	}
	assert(combat.FindBattleToken(mkv3(145, 4, 165), mkv3(150, 4, 165), "King Beetle Cave", combat.KingBeetleBounds) == nil,
		"Must NOT chase battle tokens when boss is closer than 24 studs")
	local bt = combat.FindBattleToken(mkv3(145, 4, 165), mkv3(180, 4, 210), "King Beetle Cave", combat.KingBeetleBounds)
	assert(bt and bt.X == 140 and bt.Z == 165, "Should pick safe TokenLink outside boss radius")

	workspace.FindFirstChild = function(self, name)
		if name == "FlowerZones" then
			return {
				FindFirstChild = function(_, fn)
					local coords = {
						["Clover Field"] = mkv3(160, 30, 190),
						["Strawberry Field"] = mkv3(-180, 20, -10),
						["Rose Field"] = mkv3(-325, 20, 125),
					}
					if coords[fn] then return { Position = coords[fn], IsA = function(_, c) return c == "BasePart" end } end
					return nil
				end,
			}
		end
		return saved_ws_find(self, name)
	end
	Config.Set("ladybug", true, true)
	Config.Set("scorpion", true, true)
	MOCK_REMOTES.IsMobReady = function(sp) return sp == "Ladybug Bush" or sp == "RoseBush" end
	local near_bug = combat.PickNearestReadyBug(mkv3(-310, 20, 120))
	assert(near_bug and near_bug.Field == "Rose Field", "BugRun must chain to nearest ready field (Rose), not static list order")
	Config.Set("ladybug", false, true)
	Config.Set("scorpion", false, true)

	MOCK_REMOTES.IsMobReady = old_is_ready
	workspace.FindFirstChild = saved_ws_find
	Vector3 = saved_v3
end)

check("v1.15.1: State.Sprinkler centroid/clear, buff-order scoring, avoid pattern steering & None-bucket battle tokens", function()
	local saved_v3 = Vector3
	local saved_fz = workspace.FlowerZones
	local saved_cache = MOCK_REMOTES.Cache
	local saved_buff_tile = MOCK_REMOTES.GetBuffTile
	local saved_mov = MODS["@s/movement"]
	local saved_walk = MODS["@s/movement/walk"]
	local saved_follow = MODS["@s/tasks/main/30.follow"]
	local saved_hit = MODS["@s/utils/hit"]
	local saved_overlap = MODS["@s/tasks/farm/avoid/31.overlap"]
	local saved_cr = MODS["@s/tasks/farm/check_range"]
	local saved_mc = MODS["@s/movement/pathfinding/mesh_cache"]
	local saved_pf = MODS["@s/movement/pathfinding"]
	local saved_svc = MODS["@s/services"]
	local saved_fname = MockState.FieldName
	local saved_fpos = MockState.FieldPosition
	local saved_fsize = MockState.FieldSize
	local saved_sprink = MockState.Sprinkler
	local saved_sprink_field = MockState.SprinklersField
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_pattern = Config.Values["gather_pattern"]
	local saved_profile = Config.Values["token_profile"]
	local saved_tw = Config.Values["tween_enabled"]
	local saved_twf = Config.Values["tween_farm"]
	local saved_tws = Config.Values["tween_speed"]
	local saved_fol_only = Config.Values["follow_sprinkler_only"]

	local function mkv3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return mkv3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
			__mul = function(a, k) return mkv3(a.X * k, a.Y * k, a.Z * k) end,
		})
	end
	Vector3 = { new = mkv3, zero = mkv3(0, 0, 0) }

	-- 1. 11.sprinklers sets State.Sprinkler centroid; movement/field.Set preserves on same field & clears on switch
	local fpos = mkv3(100, 4, 200)
	local fsize = mkv3(80, 1, 80)
	workspace.FlowerZones = {
		["Sunflower Field"] = { Position = fpos, Size = fsize },
		["Rose Field"] = { Position = mkv3(-325, 20, 130), Size = fsize },
	}
	MockState.FieldName = "Sunflower Field"
	MockState.FieldPosition = fpos
	MockState.FieldSize = fsize
	MockState.Sprinkler = nil
	MockState.SprinklersField = nil
	MockState.Root = make_part(fpos)
	MockState.Humanoid = { Health = 100, WalkSpeed = 50 }
	Config.Set("follow_sprinkler_only", false, true)
	MOCK_REMOTES.Cache = function() return { EquippedSprinkler = "Golden Gushers" } end
	MODS["@s/tasks/main/30.follow"] = { Field = "Sunflower Field" }
	MODS["@s/movement/walk"] = { Jump = function() end, WaitUntilLanded = function() return true end }
	MODS["@s/movement"] = { FarmParticle = function() return true end, Move = function() return true end }
	load_mod("tasks/farm/11.sprinklers", "@s/tasks/farm/11.sprinklers")
	assert(registered_tasks.sprinklers({}) == true)
	-- Golden Gushers offsets: (12,0,-12), (-16,0,-12), (0,0,12) -> centroid (-4/3, 0, -4)
	assert(MockState.Sprinkler ~= nil, "11.sprinklers must populate State.Sprinkler")
	assert(math.abs(MockState.Sprinkler.X - (100 - 4 / 3)) < 1e-4 and math.abs(MockState.Sprinkler.Z - (200 - 4)) < 1e-4,
		"State.Sprinkler must match Golden Gushers centroid, got " .. tostring(MockState.Sprinkler.X) .. "," .. tostring(MockState.Sprinkler.Z))

	local fld_real = load_mod("movement/field", "@s/movement/field_real")
	fld_real.Set("Sunflower Field")
	assert(MockState.Sprinkler ~= nil, "Field.Set on same field must preserve State.Sprinkler")
	fld_real.Set("Rose Field")
	assert(MockState.Sprinkler == nil, "Field.Set switching fields must clear State.Sprinkler")

	-- 2. 25.prioritytoken: order-independent buff urgency scoring + TimerDur=0 guard
	local now_sec = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()
	local items = MODS["@s/listeners/state"].Items
	items.Field = items.Field or {}
	items.TokensIdMap = items.TokensIdMap or {}
	items.Field["Sunflower Field"] = {
		PriorityTokenLoot = {},
		PriorityToken = {},
		BuffToken = {
			[901] = { Name = "Red Boost", Pos = mkv3(124, 4, 200) }, -- lower weight for Blue, 24 studs, urgent
			[902] = { Name = "Blue Boost", Pos = mkv3(108, 4, 200) }, -- higher weight for Blue, 8 studs, slightly less urgent
		},
	}
	items.TokensIdMap[901] = { End = os.clock() + 10 }
	items.TokensIdMap[902] = { End = os.clock() + 10 }
	MOCK_REMOTES.GetBuffTile = function(name)
		if name == "Red Boost" then
			return { TimerDur = 0, TimerStart = now_sec } -- TimerDur=0 must not produce NaN
		elseif name == "Blue Boost" then
			return { TimerDur = 15, TimerStart = now_sec - 13 } -- 2s left (<= 4s)
		end
		return nil
	end
	local picked_tok_id = nil
	MODS["@s/utils/hit"] = function() return false end
	MODS["@s/movement"] = {
		FarmParticle = function(_, _, _, id)
			picked_tok_id = id
			return true
		end,
	}
	MockState.FieldName = "Sunflower Field"
	MockState.Root = make_part(mkv3(100, 4, 200))
	Config.Set("token_profile", "Blue", true)
	Config.Set("tween_enabled", false, true)
	Config.Set("tween_farm", false, true)
	load_mod("tasks/farm/tokens/25.prioritytoken", "@s/tasks/farm/tokens/25.prioritytoken")
	assert(registered_tasks.prioritytoken({}) == true)
	assert(picked_tok_id == 902, "25.prioritytoken must pick higher-scoring Blue Boost (902), not suppress via pairs() order (got " .. tostring(picked_tok_id) .. ")")

	-- 3. 34.flower: with context.Avoid + active gather_pattern, selects safe mesh node closest to pattern target
	local pat = load_mod("movement/patterns", "@s/movement/patterns")
	pat.Reset()
	local expected_pt = pat.GetNextPoint("Diamonds", fpos, fsize, fpos)
	pat.Reset()
	local wp_far = mkv3(expected_pt.X + 40, 4, expected_pt.Z + 40)
	local wp_near = mkv3(expected_pt.X + 1, 4, expected_pt.Z - 1)
	local routed_goal = nil
	MODS["@s/tasks/farm/avoid/31.overlap"] = {}
	MODS["@s/tasks/farm/check_range"] = function() return true end
	MODS["@s/movement/pathfinding/mesh_cache"] = function()
		return {
			PointIds = { 1, 2 },
			Waypoints = { [1] = wp_far, [2] = wp_near },
			Connections = { [1] = {}, [2] = {} },
		}
	end
	MODS["@s/movement/pathfinding"] = {
		GetPath = function(_, target)
			routed_goal = target
			return { { Position = target } }
		end,
	}
	MODS["@s/movement"] = { FarmParticle = function() return true end }
	local svc = {}
	for k, val in pairs(saved_svc) do svc[k] = val end
	svc.WaitWhile = function() return true end
	MODS["@s/services"] = svc
	MockState.FieldPosition = fpos
	MockState.FieldSize = fsize
	MockState.Sprinkler = fpos
	MockState.Root = make_part(mkv3(fpos.X - 50, 4, fpos.Z - 50))
	Config.Set("gather_pattern", "Diamonds", true)
	load_mod("tasks/farm/avoid/34.flower", "@s/tasks/farm/avoid/34.flower")
	assert(registered_tasks.flower({ Avoid = {} }) == true)
	assert(routed_goal and routed_goal.X == wp_near.X and routed_goal.Z == wp_near.Z,
		"34.flower under context.Avoid must route to safe mesh node closest to Diamonds pattern point")

	-- 4. 18.combat: FindBattleToken reads Items.Field["None"] with strict X/Y/Z bounds for King Beetle & Tunnel Bear
	local combat = load_mod("tasks/main/18.combat", "@s/tasks/main/18.combat")
	items.Field["None"] = {
		TokenLink = {
			[1] = mkv3(140, 30, 165), -- wrong Y (surface above cave)
			[2] = mkv3(110, 4, 165), -- outside cave MinX=124
			[3] = mkv3(140, 4, 165), -- valid inside King Beetle Cave
			[4] = mkv3(320, 30, -42), -- wrong Y (surface above White Tunnel)
			[5] = mkv3(320, 6, -10), -- outside tunnel MaxZ=-34
			[6] = mkv3(320, 6, -42), -- valid inside White Tunnel
		},
		BuffToken = {},
	}
	local kb_tok = combat.FindBattleToken(mkv3(145, 4, 165), mkv3(185, 4, 210), "None", combat.KingBeetleBounds)
	assert(kb_tok and kb_tok.X == 140 and kb_tok.Y == 4 and kb_tok.Z == 165,
		"King Beetle FindBattleToken must select only X/Y/Z-bounded token from None bucket")
	local tb_tok = combat.FindBattleToken(mkv3(315, 6, -42), mkv3(365, 6, -42), "None", combat.TunnelBounds)
	assert(tb_tok and tb_tok.X == 320 and tb_tok.Y == 6 and tb_tok.Z == -42,
		"Tunnel Bear FindBattleToken must select only X/Y/Z-bounded token from None bucket")

	items.Field["None"] = nil
	items.Field["Sunflower Field"] = nil
	items.TokensIdMap[901] = nil
	items.TokensIdMap[902] = nil
	workspace.FlowerZones = saved_fz
	MOCK_REMOTES.Cache = saved_cache
	MOCK_REMOTES.GetBuffTile = saved_buff_tile
	MODS["@s/movement"] = saved_mov
	MODS["@s/movement/walk"] = saved_walk
	MODS["@s/tasks/main/30.follow"] = saved_follow
	MODS["@s/utils/hit"] = saved_hit
	MODS["@s/tasks/farm/avoid/31.overlap"] = saved_overlap
	MODS["@s/tasks/farm/check_range"] = saved_cr
	MODS["@s/movement/pathfinding/mesh_cache"] = saved_mc
	MODS["@s/movement/pathfinding"] = saved_pf
	MODS["@s/services"] = saved_svc
	MockState.FieldName = saved_fname
	MockState.FieldPosition = saved_fpos
	MockState.FieldSize = saved_fsize
	MockState.Sprinkler = saved_sprink
	MockState.SprinklersField = saved_sprink_field
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	Config.Set("gather_pattern", saved_pattern, true)
	Config.Set("token_profile", saved_profile, true)
	Config.Set("tween_enabled", saved_tw, true)
	Config.Set("tween_farm", saved_twf, true)
	Config.Set("tween_speed", saved_tws, true)
	Config.Set("follow_sprinkler_only", saved_fol_only, true)
	Vector3 = saved_v3
end)

check("v1.16.0: CombatKite BSS radii, Bee-DPS-range orbit avoid, 3.2-stud mesh cache, Crab 30-stud dodge & Windy kill counter", function()
	local saved_v3 = Vector3
	local saved_ws_find = workspace.FindFirstChild
	local saved_mov = MODS["@s/movement"]
	local saved_cr = MODS["@s/tasks/farm/check_range"]
	local saved_mc = MODS["@s/movement/pathfinding/mesh_cache"]
	local saved_pf = MODS["@s/movement/pathfinding"]
	local saved_overlap = MODS["@s/tasks/farm/avoid/31.overlap"]
	local saved_svc = MODS["@s/services"]
	local saved_fld = MODS["@s/movement/field"]
	local saved_loot = MODS["@s/features/boss_loot"]
	local saved_mats = MODS["@s/features/materials"]
	local saved_mesh = MODS["@s/movement/pathfinding/mesh"]
	local saved_fname = MockState.FieldName
	local saved_fpos = MockState.FieldPosition
	local saved_fsize = MockState.FieldSize
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_active = MockState.Active
	local saved_cancel = MockState.Context.Cancelled
	local saved_avoid_mobs = Config.Values["avoid_mobs"]
	local saved_windy = Config.Values["windy"]
	local saved_windy_deg = Config.Values["windy_degrade"]
	local saved_tw = Config.Values["tween_enabled"]
	local saved_tws = Config.Values["tween_speed"]

	local function mkv3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return mkv3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
			__mul = function(a, k) return mkv3(a.X * k, a.Y * k, a.Z * k) end,
		})
	end
	Vector3 = { new = mkv3, zero = mkv3(0, 0, 0) }

	-- 1. CombatKite specs & real zone.Size bounds
	local ck = load_mod("features/combat_kite", "@s/features/combat_kite")
	assert(ck.GetMobSpec("Ladybug").AvoidR == 15 and ck.GetMobSpec("Werewolf").AvoidR == 22)
	assert(ck.GetMobSpec("Coconut Crab").DangerDist == 30 and ck.GetMobSpec("Coconut Crab").SafeStandoff == 32)
	assert(ck.GetMobSpec("Mondo Chick").AvoidR == 24)
	local bnds = ck.GetFieldBounds({ Position = mkv3(100, 10, 200), Size = mkv3(100, 1, 80) }, 4)
	assert(bnds.MinX == 54 and bnds.MaxX == 146 and bnds.MinZ == 164 and bnds.MaxZ == 236, "GetFieldBounds must use real zone.Size")

	-- 2. Coconut Crab DangerDist=30 triggers radial+tangent evade at 28 studs (was missed at 24 in v1.15.1!)
	local center = mkv3(-260, 70, 470)
	local crab_bnds = ck.GetFieldBounds({ Position = center, Size = mkv3(110, 1, 110) }, 4)
	local p_close = mkv3(center.X, 70, center.Z - 28) -- 28 studs north of crab (< 30 DangerDist)
	local evade_pt = ck.ComputeKiteStep(p_close, center, crab_bnds, ck.GetMobSpec("Coconut Crab"), 0, center, nil, false)
	assert(evade_pt.Z < p_close.Z, "Crab at 28 studs (< DangerDist=30) must trigger outward evade!")

	-- 3. Vicious spike hazard (Items.Avoid[BasePart] = radius) dodges away from spike
	local vic_spike = { Position = mkv3(4, 10, 0), IsA = function(_, c) return c == "BasePart" end }
	local vic_step = ck.ComputeKiteStep(mkv3(0, 10, 0), mkv3(0, 10, 0), nil, ck.GetMobSpec("Vicious"), 0, mkv3(0, 10, 25), { [vic_spike] = 10 }, false)
	assert(vic_step.X < 0, "Vicious kite must dodge away from Items.Avoid impale spike east of player")

	-- 4. 8.mobs sets per-mob AvoidR + AvoidMobTarget; 34.flower holds Bee-DPS-range ring instead of sprinting far
	local items = MODS["@s/listeners/state"].Items
	items.Mob = {}
	local lady_root = { Position = mkv3(0, 4, 0), Parent = {}, IsA = function(_, c) return c == "BasePart" end }
	local lady_target = { Value = MockPlayer, IsA = function(_, c) return c == "ObjectValue" end }
	local lady_mob = {
		Name = "Ladybug (Lvl 1)",
		Parent = {},
		FindFirstChild = function(_, n)
			if n == "Target" then return lady_target elseif n == "HumanoidRootPart" then return lady_root end
			return nil
		end,
	}
	items.Mob[lady_mob] = true
	Config.Set("avoid_mobs", true, true)
	MockState.FieldName = "Mushroom Field"
	MockState.FieldPosition = mkv3(0, 4, 0)
	MockState.FieldSize = mkv3(100, 1, 100)
	MockState.Root = make_part(mkv3(12, 4, 0))
	MODS["@s/movement/field"] = { Find = function() return "Mushroom Field" end, FieldNames = { ["Mushroom Field"] = true } }
	load_mod("tasks/farm/avoid/settings", "@s/tasks/farm/avoid/settings")
	load_mod("tasks/farm/avoid/8.mobs", "@s/tasks/farm/avoid/8.mobs")
	local mob_ctx = {}
	assert(registered_tasks.avoidmobs(mob_ctx) == true)
	assert(mob_ctx.Avoid and mob_ctx.Avoid[lady_root] == 15, "Ladybug must use exact AvoidR=15, got " .. tostring(mob_ctx.Avoid and mob_ctx.Avoid[lady_root]))
	assert(mob_ctx.AvoidMobTarget and mob_ctx.AvoidMobSpec and mob_ctx.AvoidMobSpec.SafeStandoff == 16)

	local wp_far_away = mkv3(55, 4, 0) -- 55 studs away: would drag bees out of attack range!
	local wp_in_ring = mkv3(20, 4, 6) -- ~20.9 studs from mob: inside [16, 28] Bee-DPS ring!
	local routed_wp = nil
	MODS["@s/tasks/farm/avoid/31.overlap"] = {}
	MODS["@s/tasks/farm/check_range"] = function() return true end
	MODS["@s/movement/pathfinding/mesh_cache"] = function()
		return { PointIds = { 1, 2 }, Waypoints = { [1] = wp_far_away, [2] = wp_in_ring }, Connections = { [1] = {}, [2] = {} } }
	end
	MODS["@s/movement/pathfinding"] = { GetPath = function(_, t) routed_wp = t; return { { Position = t } } end }
	MODS["@s/movement"] = { FarmParticle = function() return true end }
	load_mod("tasks/farm/avoid/34.flower", "@s/tasks/farm/avoid/34.flower")
	assert(registered_tasks.flower(mob_ctx) == true)
	assert(routed_wp and routed_wp.X == wp_in_ring.X and routed_wp.Z == wp_in_ring.Z,
		"34.flower under avoidmobs must pick safe node inside Bee-DPS ring, not sprint 55 studs away!")

	-- 5. 4.mondo uses 24 (not 40); 5.snail uses 22 and leaves IgnoreConvert unblocked
	MODS["@s/features/materials"] = { Run = function() end }
	items.Mondo = { FindFirstChild = function(_, n) if n == "HumanoidRootPart" then return { Position = mkv3(0, 176, 0), Parent = {}, IsA = function(_, c) return c == "BasePart" end } end return nil end }
	MockState.FieldName = "Mountain Top Field"
	load_mod("tasks/farm/avoid/4.mondo", "@s/tasks/farm/avoid/4.mondo")
	local mondo_ctx = {}
	registered_tasks.avoidmondo(mondo_ctx)
	local m_rad = nil; for _, r in pairs(mondo_ctx.Avoid or {}) do m_rad = r end
	assert(m_rad == 24, "avoidmondo must use 24 studs (not 40), got " .. tostring(m_rad))

	local snail_root = { Position = mkv3(425, 96, -175), Parent = {}, IsA = function(_, c) return c == "BasePart" end }
	items.StumpSnail = {
		FindFirstChild = function(_, n)
			if n == "HumanoidRootPart" then return snail_root
			elseif n == "Target" then return { Value = MockPlayer, IsA = function(_, c) return c == "ObjectValue" end } end
			return nil
		end,
	}
	load_mod("tasks/farm/avoid/5.snail", "@s/tasks/farm/avoid/5.snail")
	local snail_ctx = {}
	registered_tasks.avoidsnail(snail_ctx)
	assert(snail_ctx.Avoid and snail_ctx.Avoid[snail_root] == 22 and snail_ctx.IgnoreConvert == nil,
		"avoidsnail must use 22 studs and keep Convert unblocked during 30M-HP sessions")

	-- 6. mesh_cache coarse 3.2-stud hysteresis avoids rebuilding when mob shifts 2.0 studs, rebuilds past 3.2 studs
	MODS["@s/movement/pathfinding/mesh"] = function() return {}, {} end
	local mc_real = load_mod("movement/pathfinding/mesh_cache", "@s/movement/pathfinding/mesh_cache_real")
	local part_mov = { Position = mkv3(0, 4, 0) }
	local av = { [part_mov] = 15 }
	local mc_fp, mc_fs = mkv3(0, 4, 0), mkv3(60, 1, 60)
	local m1 = mc_real(mc_fp, mc_fs, av)
	part_mov.Position = mkv3(2.0, 4, 0) -- 2.0 < 3.2 studs -> MUST hit cache!
	local m2 = mc_real(mc_fp, mc_fs, av)
	assert(m1 == m2, "mesh_cache must reuse graph within 3.2-stud moving-mob hysteresis")
	part_mov.Position = mkv3(4.0, 4, 0) -- 4.0 > 3.2 studs -> MUST rebuild!
	local m3 = mc_real(mc_fp, mc_fs, av)
	assert(m3 ~= m1, "mesh_cache must rebuild after mob shifts beyond 3.2 studs")

	-- 7. 19.windy: kills reset consecutive_defeats (never disable after 3 kills!); deaths increment it
	local windy_root = { Position = mkv3(0, 20, 0), Parent = {}, IsA = function(_, c) return c == "BasePart" end }
	local windy_model = { Name = "Windy Bee (Lvl 5)", Parent = {}, FindFirstChild = function(_, n) if n == "HumanoidRootPart" then return windy_root end return nil end, FindFirstChildWhichIsA = function() return windy_root end }
	items.WindyMob = { [windy_model] = true }
	local kill_on_move = true
	MODS["@s/movement"] = {
		Move = function()
			if kill_on_move then windy_model.Parent = nil end
			return true
		end,
		FarmParticle = function() return true end,
	}
	MODS["@s/features/boss_loot"] = { Sweep = function() end }
	local svc = {}; for k, val in pairs(saved_svc) do svc[k] = val end
	svc.RunService = { PreRender = { Wait = function() return 0.05 end }, Heartbeat = { Wait = function() return 0.05 end } }
	MODS["@s/services"] = svc
	Config.Set("windy", true, true)
	Config.Set("windy_degrade", true, true)
	Config.Set("tween_enabled", false, true)
	MockState.Active = true
	MockState.Context.Cancelled = nil
	MockState.Root = make_part(mkv3(20, 20, 0))
	MockState.Humanoid = { Health = 100, WalkSpeed = 40, Move = function() end }
	local wm = load_mod("tasks/main/19.windy", "@s/tasks/main/19.windy")
	wm.ResetCounters()
	for _ = 1, 4 do
		windy_model.Parent = {}
		registered_tasks.windy()
	end
	assert(wm.ShouldFightWindy(5) == true, "4 consecutive Windy kills must NOT trigger windy_degrade!")
	kill_on_move = false
	for _ = 1, 3 do
		windy_model.Parent = {}
		MockState.Humanoid.Health = 0 -- simulate defeat
		registered_tasks.windy()
	end
	assert(wm.ShouldFightWindy(5) == false, "3 consecutive Windy defeats must trigger windy_degrade!")

	-- Restore
	items.Mob = {}
	items.Mondo = nil
	items.StumpSnail = nil
	items.WindyMob = {}
	workspace.FindFirstChild = saved_ws_find
	MODS["@s/movement"] = saved_mov
	MODS["@s/tasks/farm/check_range"] = saved_cr
	MODS["@s/movement/pathfinding/mesh_cache"] = saved_mc
	MODS["@s/movement/pathfinding"] = saved_pf
	MODS["@s/tasks/farm/avoid/31.overlap"] = saved_overlap
	MODS["@s/services"] = saved_svc
	MODS["@s/movement/field"] = saved_fld
	MODS["@s/features/boss_loot"] = saved_loot
	MODS["@s/features/materials"] = saved_mats
	MODS["@s/movement/pathfinding/mesh"] = saved_mesh
	MockState.FieldName = saved_fname
	MockState.FieldPosition = saved_fpos
	MockState.FieldSize = saved_fsize
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	MockState.Active = saved_active
	MockState.Context.Cancelled = saved_cancel
	Config.Set("avoid_mobs", saved_avoid_mobs, true)
	Config.Set("windy", saved_windy, true)
	Config.Set("windy_degrade", saved_windy_deg, true)
	Config.Set("tween_enabled", saved_tw, true)
	Config.Set("tween_speed", saved_tws, true)
	Vector3 = saved_v3
end)

check("v1.16.1: Balloon convert decoupled + bloat fix, overlap sync, nearest face, Bubble TurnGold/expiry & per-item equip backoff", function()
	local saved_v3 = Vector3
	local saved_cf = CFrame
	local saved_ws_find = workspace.FindFirstChild
	local saved_cam = workspace.CurrentCamera
	local saved_cache = MOCK_REMOTES.Cache
	local saved_buff_tile = MOCK_REMOTES.GetBuffTile
	local saved_buff_info = MOCK_REMOTES.GetBuffInfo
	local saved_btn = MOCK_REMOTES.Button
	local saved_ev_item = MOCK_REMOTES.Event.ItemPackageEvent
	local saved_svc = MODS["@s/services"]
	local saved_mov = MODS["@s/movement"]
	local saved_equip = MODS["@s/features/equipment"]
	local saved_mats = MODS["@s/features/materials"]
	local saved_tasks = MODS["@s/core/tasks"]
	local saved_face_mod = MODS["@s/movement/face"]
	local saved_gf = MODS["@s/tasks/farm/get_field"]
	local saved_cr = MODS["@s/tasks/farm/check_range"]
	local saved_hit = MODS["@s/utils/hit"]
	local saved_hc = MockPlayer.Honeycomb
	local saved_sp = MockPlayer.SpawnPos
	local saved_cs = MockPlayer.CoreStats
	local saved_root = MockState.Root
	local saved_char = MockState.Character
	local saved_hum = MockState.Humanoid
	local saved_status = MockState.Status
	local saved_fname = MockState.FieldName
	local saved_fpos = MockState.FieldPosition
	local saved_cancel = MockState.Context.Cancelled
	local saved_cancel2 = MockState.Context.Cancelled2
	local saved_ov_en = MockManager.EnabledTasks.overlap
	local saved_cfg = {}
	for _, k in ipairs({
		"balloons", "marks", "convert_honey", "convert_honey_at", "convert_balloon", "convert_balloon_at",
		"convert_balloon_bag", "convert_balloon_bloat", "convert_honey_mask", "convert_reset", "convert_instant",
		"convert_enzymes", "convert_cool_breeze", "convert_festive_gift", "convert_wait", "convert_field",
		"pop_star", "scorching", "gummy_star", "bubbles", "face_bubbles", "face_gbubbles", "face_balloons",
		"face_gballoons", "face_blooms", "face_center", "face_fires", "face_method", "hide_balloons",
		"tween_enabled", "tween_farm",
	}) do
		saved_cfg[k] = Config.Values[k]
	end

	local function mkv3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return mkv3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b)
				local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
				return setmetatable({ X = dx, Y = dy, Z = dz, Magnitude = math.sqrt(dx * dx + dy * dy + dz * dz) }, getmetatable(a))
			end,
		})
	end
	Vector3 = { new = mkv3, zero = mkv3(0, 0, 0) }
	CFrame = {
		new = function(p) return { Position = p } end,
		lookAt = function(from, to) return { Position = from, Target = to } end,
	}

	-- 1. 1.convert.luau: decoupled from StateConfig.balloons, bloat inversion fixed, {Pollen=0} ignored, Platform targeting
	local btn_calls = 0
	local moved_to = nil
	local hb_count = 0
	local fake_pad = { Position = mkv3(50, 5, 300), IsA = function(_, c) return c == "BasePart" end }
	local fake_platform = { FindFirstChild = function(_, n)
		if n == "Platform" then return fake_pad end
		if n == "PlayerRef" then return { Value = MockPlayer } end
		return nil
	end }
	local fake_phase = { Value = "Idle" }
	MockPlayer.Honeycomb = { Value = { Phase = fake_phase, Platform = { Value = fake_platform } } }
	MockPlayer.SpawnPos = { Value = { Position = mkv3(62, 5, 300) } } -- 12 studs off from Platform!
	MockPlayer.CoreStats = { Pollen = { Value = 0 }, Capacity = { Value = 1000 } }
	MockState.Root = make_part(mkv3(50, 8, 300))
	MockState.Character = { FindFirstChild = function() return nil end }
	MockState.Humanoid = { Health = 100, Move = function() end }
	MockState.Context.Cancelled = nil
	MockState.Context.Cancelled2 = nil
	local mock_hb = {
		Wait = function()
			hb_count += 1
			if hb_count > 1 then
				return false
			end
			return true
		end,
	}
	local svc = {}; for k, val in pairs(saved_svc) do svc[k] = val end
	svc.RunService = { Heartbeat = mock_hb, PreRender = mock_hb }
	svc.WaitWhile = function() return true end
	MODS["@s/services"] = svc
	MODS["@s/movement"] = { Move = function(pos) moved_to = pos; MockState.Root.Position = pos; return true end, FarmParticle = function() return true end }
	MODS["@s/features/materials"] = { Run = function() return true end }
	MODS["@s/features/equipment"] = { Equip = function() return true end }
	MOCK_REMOTES.Button = function(kind) if kind == "Hives" then btn_calls += 1 end return true end
	MOCK_REMOTES.GetBuffInfo = function() return nil end
	local bloat_rem = 0
	MOCK_REMOTES.GetBuffTile = function(name)
		if name == "Bubble Bloat" then
			return { TimerStart = mock_now, TimerDur = bloat_rem }
		end
		return nil
	end
	Config.Set("balloons", false, true)
	Config.Set("convert_honey", false, true)
	Config.Set("convert_honey_at", 100, true)
	Config.Set("convert_balloon", true, true)
	Config.Set("convert_balloon_at", 30, true)
	Config.Set("convert_balloon_bag", false, true)
	Config.Set("convert_balloon_bloat", false, true)
	Config.Set("convert_honey_mask", false, true)
	Config.Set("convert_reset", false, true)
	Config.Set("convert_instant", false, true)
	Config.Set("convert_enzymes", false, true)
	Config.Set("convert_cool_breeze", false, true)
	Config.Set("convert_festive_gift", false, true)
	Config.Set("convert_wait", false, true)
	Config.Set("convert_field", false, true)
	Config.Set("tween_enabled", false, true)
	local active_hb = { Pollen = 50000 }
	local cur_cache = { HiveBalloon = active_hb, PlayerActiveTimes = {} }
	MOCK_REMOTES.Cache = function() return cur_cache end
	load_mod("tasks/farm/1.convert", "@s/tasks/farm/1.convert")

	-- (a) convert_balloon=true with balloons=false MUST convert active HiveBalloon AND target Platform.Position!
	cur_cache = { HiveBalloon = active_hb, PlayerActiveTimes = {} }
	hb_count = 0; btn_calls = 0; moved_to = nil
	registered_tasks.convert({})
	assert(btn_calls == 1 and moved_to and moved_to.X == 50 and moved_to.Z == 300,
		"convert_balloon=true with balloons=false must target Platform (50,300) and press Hives button! btns=" .. tostring(btn_calls))

	-- (b) empty { Pollen = 0 } stub must NOT trigger conversion
	cur_cache = { HiveBalloon = { Pollen = 0 }, PlayerActiveTimes = {} }
	hb_count = 0; btn_calls = 0
	registered_tasks.convert({})
	assert(btn_calls == 0, "Empty { Pollen = 0 } HiveBalloon stub must NOT trigger conversion")

	-- (c) balloons=true with convert_balloon=false must NOT trigger balloon convert
	cur_cache = { HiveBalloon = active_hb, PlayerActiveTimes = {} }
	Config.Set("balloons", true, true)
	Config.Set("convert_balloon", false, true)
	hb_count = 0; btn_calls = 0
	registered_tasks.convert({})
	assert(btn_calls == 0, "balloons=true with convert_balloon=false must NOT trigger balloon convert")

	-- (d) convert_balloon_bag=true + convert_balloon_bloat=true MUST reject low Bloat & accept >=80% MaxDur (9000)
	Config.Set("convert_balloon", true, true)
	Config.Set("convert_balloon_bag", true, true)
	Config.Set("convert_balloon_bloat", true, true)
	MockPlayer.CoreStats = { Pollen = { Value = 1000 }, Capacity = { Value = 1000 } }
	MOCK_REMOTES.GetBuffInfo = function(n) if n == "Balloon Blessing" then return mock_now end return nil end
	bloat_rem = 1000 -- ~11% < 80%
	hb_count = 0; btn_calls = 0
	registered_tasks.convert({})
	assert(btn_calls == 0, "convert_balloon_bag + bloat must NOT convert balloon when Bubble Bloat < 80%!")
	bloat_rem = 7500 -- ~83% >= 80%
	hb_count = 0; btn_calls = 0
	registered_tasks.convert({})
	assert(btn_calls == 1, "convert_balloon_bag + bloat MUST convert balloon when Bubble Bloat >= 80%!")

	-- 2. balloons.luau scans existing FieldBalloons on connect & clears on disconnect
	local items = MODS["@s/listeners/state"].Items
	items.Balloon = {}
	local b_body = { Position = mkv3(10, 8, 10), LocalTransparencyModifier = 0, Parent = {}, IsA = function(_, c) return c == "Part" or c == "BasePart" end }
	local b_name = { Value = MockPlayer.Name, IsA = function(_, c) return c == "StringValue" end }
	local b_inst = { WaitForChild = function(_, n) if n == "PlayerName" then return b_name elseif n == "BalloonBody" then return b_body end return nil end }
	local fb_folder = {
		ChildAdded = signal(),
		ChildRemoved = signal(),
		GetChildren = function() return { b_inst } end,
	}
	workspace.FindFirstChild = function(self, name)
		if name == "Balloons" then return { FindFirstChild = function(_, c) if c == "FieldBalloons" then return fb_folder end return nil end } end
		return saved_ws_find(self, name)
	end
	Config.Set("balloons", true, true)
	Config.Set("hide_balloons", false, true)
	local b_toggle = load_mod("listeners/events/balloons", "@s/listeners/events/balloons_real")
	b_toggle(true)
	assert(items.Balloon[b_inst] ~= nil and items.Balloon[b_inst].Body == b_body, "balloons.luau must scan existing FieldBalloons on connect")
	Config.Set("balloons", false, true)
	Config.Set("face_balloons", false, true)
	Config.Set("face_gballoons", false, true)
	b_toggle(false)
	assert(next(items.Balloon) == nil, "balloons.luau must clear Items.Balloon on disconnect")

	-- 3. 31.overlap.luau safely prunes despawned Balloon.Body without throwing
	local dead_b = { Body = { Parent = nil } }
	items.Balloon = { [b_inst] = dead_b }
	Config.Set("balloons", true, true)
	Config.Set("marks", false, true)
	MockState.FieldName = "Pine Tree Forest"
	load_mod("tasks/farm/avoid/31.overlap", "@s/tasks/farm/avoid/31.overlap")
	assert(registered_tasks.overlap({}) == true and items.Balloon[b_inst] == nil, "31.overlap must prune despawned Balloon.Body")

	-- 4. face.luau faces NEAREST bubble (not farthest!)
	local captured_face = nil
	MODS["@s/core/tasks"] = { Add = function(name, fn) if name == "face" then captured_face = fn end end, Cancel = function() end, Get = function() return nil end }
	MODS["@s/movement/face"] = { ShiftLock = function() return true end }
	MODS["@s/tasks/farm/get_field"] = function() return "Pine Tree Forest" end
	items.Bubble = {
		[1] = { Position = mkv3(50, 4, 0), End = os.clock() + 10 }, -- far (50 studs)
		[2] = { Position = mkv3(12, 4, 0), End = os.clock() + 10 }, -- near (12 studs)
	}
	MockState.Status = "farm"
	MockState.FieldName = "Pine Tree Forest"
	MockState.FieldPosition = mkv3(0, 4, 0)
	MockState.Root = make_part(mkv3(0, 4, 0))
	workspace.CurrentCamera = { CFrame = { Position = mkv3(0, 15, 0) } }
	local face_step = 0
	svc.RunService = { Heartbeat = { Wait = function() face_step += 1; return face_step == 1 end } }
	Config.Set("face_bubbles", true, true)
	Config.Set("face_method", "Shift Lock", true)
	local face_toggle = load_mod("features/face", "@s/features/face_real")
	face_toggle(true)
	assert(captured_face ~= nil)
	captured_face()
	assert(workspace.CurrentCamera.CFrame.Target and workspace.CurrentCamera.CFrame.Target.X == 12,
		"face.luau must face NEAREST bubble (X=12), not farthest (X=50)! got " .. tostring(workspace.CurrentCamera.CFrame.Target and workspace.CurrentCamera.CFrame.Target.X))

	-- 5. 29.bubbles.luau prunes expired ghost bubbles & uses <= 6.5 arrival radius
	local pop_r = nil
	MODS["@s/movement"] = { FarmParticle = function(_, r) pop_r = r; return true end, Move = function() return true end }
	MODS["@s/tasks/farm/check_range"] = function() return true end
	MODS["@s/utils/hit"] = function() return false end
	items.Bubble = {
		[10] = { Position = mkv3(8, 4, 0), End = os.clock() - 1, Radius = 8 }, -- expired ghost
		[11] = { Position = mkv3(14, 4, 0), End = os.clock() + 5, Radius = 7 }, -- live
	}
	Config.Set("bubbles", true, true)
	load_mod("tasks/farm/particles/29.bubbles", "@s/tasks/farm/particles/29.bubbles")
	assert(registered_tasks.bubbles({}) == true)
	assert(items.Bubble[10] == nil and pop_r == 5, "29.bubbles must prune expired bubble & use Radius-2 pop range (5), got " .. tostring(pop_r))

	-- 6. equipment.luau: per-item backoff & dict-keyed ownership
	local saved_shops = MODS["@s/movement/shops"]
	MODS["@s/movement/shops"] = {
		MasterRoomShop = mkv3(-487, 70, 1),
		DiamondMaskShop = mkv3(-337, 132, -390),
		BlueHQ = mkv3(282, 5, 83),
	}
	local equip_calls = 0
	MOCK_REMOTES.Cache = function() return { Accessories = { ["Honey Mask"] = true, ["Diamond Mask"] = true }, Collectors = {} } end
	MOCK_REMOTES.Event.ItemPackageEvent = function(_, data)
		equip_calls += 1
		if data.Type == "Honey Mask" then return false end
		return true
	end
	local eq = load_mod("features/equipment", "@s/features/equipment_real")
	eq.Equip("Honey Mask", true) -- fails -> backs off ONLY Honey Mask
	local calls_after_fail = equip_calls
	eq.Equip("Honey Mask", true) -- skipped due to backoff
	assert(equip_calls == calls_after_fail, "Failed Honey Mask must back off on retry")
	eq.Equip("Diamond Mask", true) -- MUST NOT be locked out!
	assert(equip_calls == calls_after_fail + 1, "Diamond Mask must NOT be locked out by Honey Mask backoff (and dict ownership must work)")
	MODS["@s/movement/shops"] = saved_shops

	-- 7. particles.luau: Bubble Action=nil defaults to Spawn & TurnGold flips Gold=true
	local orig_fx = nil
	local saved_getconn = getconnections
	getconnections = function() return { { Function = function(n, d) orig_fx = { n, d } end } } end
	local saved_hook = hookfunction
	local saved_newc = newcclosure
	local hooked_fx = nil
	hookfunction = function(_, fn) hooked_fx = fn; return function() end end
	newcclosure = function(fn) return fn end
	items.Bubble = {}
	load_mod("listeners/functions/particles", "@s/listeners/functions/particles_real")
	assert(hooked_fx ~= nil)
	hooked_fx("Bubble", { ID = 555, Pos = mkv3(5, 4, 5), Dur = 6, Radius = 8 }) -- Action=nil!
	assert(items.Bubble[555] ~= nil and items.Bubble[555].End ~= nil and not items.Bubble[555].Gold, "Action=nil Bubble must spawn with End")
	hooked_fx("Bubble", { ID = 555, Action = "TurnGold" })
	assert(items.Bubble[555].Gold == true, "TurnGold must upgrade existing bubble to Gold=true")
	getconnections = saved_getconn
	hookfunction = saved_hook
	newcclosure = saved_newc

	-- Restore
	items.Balloon = {}
	items.Bubble = {}
	workspace.FindFirstChild = saved_ws_find
	workspace.CurrentCamera = saved_cam
	MOCK_REMOTES.Cache = saved_cache
	MOCK_REMOTES.GetBuffTile = saved_buff_tile
	MOCK_REMOTES.GetBuffInfo = saved_buff_info
	MOCK_REMOTES.Button = saved_btn
	MOCK_REMOTES.Event.ItemPackageEvent = saved_ev_item
	MODS["@s/services"] = saved_svc
	MODS["@s/movement"] = saved_mov
	MODS["@s/features/equipment"] = saved_equip
	MODS["@s/features/materials"] = saved_mats
	MODS["@s/core/tasks"] = saved_tasks
	MODS["@s/movement/face"] = saved_face_mod
	MODS["@s/tasks/farm/get_field"] = saved_gf
	MODS["@s/tasks/farm/check_range"] = saved_cr
	MODS["@s/utils/hit"] = saved_hit
	MockPlayer.Honeycomb = saved_hc
	MockPlayer.SpawnPos = saved_sp
	MockPlayer.CoreStats = saved_cs
	MockState.Root = saved_root
	MockState.Character = saved_char
	MockState.Humanoid = saved_hum
	MockState.Status = saved_status
	MockState.FieldName = saved_fname
	MockState.FieldPosition = saved_fpos
	MockState.Context.Cancelled = saved_cancel
	MockState.Context.Cancelled2 = saved_cancel2
	MockManager.EnabledTasks.overlap = saved_ov_en
	for k, v in pairs(saved_cfg) do Config.Set(k, v, true) end
	CFrame = saved_cf
	Vector3 = saved_v3
end)

check("v1.17.0: Wave 1 critical dead features, remotes, Red/Duped, telemetry & return semantics", function()
	local saved_v3 = Vector3
	local saved_enum = Enum
	local saved_uis_fn = firesignal
	local saved_getconn = getconnections
	local saved_hook = hookfunction
	local saved_newc = newcclosure
	local saved_ws_find = workspace.FindFirstChild
	local saved_ws_time = workspace.GetServerTimeNow
	local saved_buff_tile = MOCK_REMOTES.GetBuffTile
	local saved_buff_info = MOCK_REMOTES.GetBuffInfo
	local saved_svc = MODS["@s/services"]
	local saved_mov = MODS["@s/movement"]
	local saved_gf = MODS["@s/tasks/farm/get_field"]
	local saved_cr = MODS["@s/tasks/farm/check_range"]
	local saved_hit = MODS["@s/utils/hit"]
	local saved_walk = MODS["@s/movement/walk"]
	local saved_bear = MODS["@s/utils/constants/bear_morph"]
	local saved_smiley_c = MODS["@s/utils/constants/smiley"]
	local saved_cfg = {}
	for _, k in {
		"flames", "scorching", "scorching_score", "xflame", "xflame_tokens",
		"smiley", "smiley_scorching", "smiley_scorching_min", "smiley_marks", "smiley_marks_min",
		"smiley_inspire", "smiley_inspire_min", "smiley_love", "smiley_morph", "smiley_duped",
		"tween_enabled", "tween_farm", "tween_speed", "coconuts", "convert_coconut_stand", "convert_coconut_stand_at",
	} do
		saved_cfg[k] = Config.Values[k]
	end
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_fname = MockState.FieldName
	local saved_fpos = MockState.FieldPosition
	local saved_fsize = MockState.FieldSize
	local saved_cancel = MockState.Context.Cancelled
	local saved_cancel2 = MockState.Context.Cancelled2
	local items = MODS["@s/listeners/state"].Items
	local registered = {}
	local saved_add = MockManager.Add
	MockManager.Add = function(name, fn) registered[name] = fn end

	local function mkv3(x, y, z)
		local v = { X = x, Y = y, Z = z }
		return setmetatable(v, {
			__sub = function(a, b) return mkv3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
			__add = function(a, b) return mkv3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__index = function(self, k)
				if k == "Magnitude" then return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z) end
			end,
		})
	end
	Vector3 = { new = mkv3, zero = mkv3(0, 0, 0) }
	Enum = Enum or {}
	Enum.MouseBehavior = { LockCenter = "LockCenter", Default = "Default" }
	Enum.ControlMode = { MouseLockSwitch = "MouseLockSwitch" }

	-- 1. movement/face.luau ShiftLock returns actual boolean state
	local mb = "Default"
	local click_btn = { IsA = function(_, c) return c == "GuiButton" end, MouseButton1Click = "click" }
	local gui_container = { FindFirstChild = function(_, n) return if n == "ShiftLockButton" then click_btn else nil end }
	local mock_player = {
		UserId = 1,
		PlayerGui = { FindFirstChild = function(_, n) return if n == "BottomLeftControl" then gui_container else nil end },
		CoreStats = { Pollen = { Value = 0 }, Capacity = { Value = 1000 } },
	}
	MODS["@s/services"] = {
		LocalPlayer = mock_player,
		UserInputService = { MouseBehavior = mb },
		RunService = { Heartbeat = { Wait = function() return true end }, PreRender = { Wait = function() return 0.05 end } },
	}
	MODS["@s/movement/walk"] = { Stopped = function() return false end }
	firesignal = function()
		mb = "LockCenter"
		MODS["@s/services"].UserInputService.MouseBehavior = mb
	end
	local face_mod = load_mod("movement/face", "@s/movement/face")
	assert(face_mod.ShiftLock(true) == true, "ShiftLock(true) must return true when lock engages")
	assert(face_mod.ShiftLock(false) == false, "ShiftLock(false) must return false if state did not change")

	-- 2. token_telemetry.luau: passive Collect does NOT inflate AttemptedConfirmed/Attempted
	local tt = load_mod("utils/token_telemetry", "@s/utils/token_telemetry")
	tt.Reset()
	tt.RecordSpawn(101, mkv3(0, 0, 0), 5, "WalkSpeed")
	tt.RecordAttempt(101, mkv3(0, 0, 0), "WalkSpeed")
	tt.RecordCollect(101, "WalkSpeed")
	tt.RecordSpawn(102, mkv3(5, 0, 0), 5, "WalkSpeed")
	-- unattempted passive Token Link pickup
	tt.RecordCollect(102, "WalkSpeed")
	local snap = tt.GetSnapshot()
	assert(snap.WalkSpeed.Attempted == 1 and snap.WalkSpeed.AttemptedConfirmed == 1 and snap.WalkSpeed.Confirmed == 2,
		string.format("Passive collect inflated AttemptedConfirmed: att=%d attConf=%d conf=%d",
			snap.WalkSpeed.Attempted, snap.WalkSpeed.AttemptedConfirmed, snap.WalkSpeed.Confirmed))

	-- 3. 20.dupedbear.luau matches data.Icon (full rbxassetid) & empty bucket returns true
	MODS["@s/utils/constants/bear_morph"] = { ["Brown Bear"] = "rbxassetid://111" }
	MODS["@s/tasks/farm/get_field"] = function() return "Sunflower Field" end
	MODS["@s/tasks/farm/check_range"] = function() return true end
	MODS["@s/utils/hit"] = function() return false end
	local glide_target = nil
	MODS["@s/movement/tween"] = { GlideTo = function(pos) glide_target = pos; return true end }
	MockState.FieldName = "Sunflower Field"
	MockState.FieldPosition = mkv3(0, 0, 0)
	MockState.FieldSize = mkv3(100, 10, 100)
	MockState.Root = { Position = mkv3(0, 0, 0) }
	MockState.Humanoid = { WalkSpeed = 30, Move = function() end }
	MockState.Context.Cancelled = false
	MockState.Context.Cancelled2 = false
	Config.Set("tween_enabled", true, true)
	Config.Set("tween_farm", true, true)
	Config.Set("tween_speed", 60, true)
	MOCK_REMOTES.GetBuffInfo = function() return nil end
	items.DupedBear = {}
	load_mod("tasks/farm/duped/20.dupedbear", "@s/tasks/farm/duped/20.dupedbear")
	assert(registered.dupedbear({}) == true, "Empty dupedbear bucket must return true")
	items.DupedBear[1] = { Position = mkv3(10, 0, 0), Icon = "rbxassetid://111", End = os.clock() + 10 }
	assert(registered.dupedbear({}) == true and glide_target ~= nil and glide_target.X == 10,
		"20.dupedbear must match data.Icon (not IconId) and glide to bear token")

	-- 4. 19.dupedsmiley.luau honors smiley_* keys, scorching condition, and single-count marks
	MODS["@s/utils/constants/smiley"] = {
		{ title = "Scorching", value = "scorching" },
		{ title = "Marks", value = "marks" },
		{ title = "Love", value = "love" },
	}
	Config.Set("smiley", true, true)
	Config.Set("smiley_love", false, true) -- disabled -> must NOT block
	Config.Set("smiley_scorching", true, true)
	Config.Set("smiley_scorching_min", 50, true)
	Config.Set("smiley_marks", true, true)
	Config.Set("smiley_marks_min", 2, true)
	MOCK_REMOTES.GetBuffInfo = function(name)
		if name == "Scorching Star Aura" then return os.time(), 60 end
		return nil
	end
	items.Mark = { [1] = { Position = mkv3(0, 0, 0) } }
	items.PreciseMark = { [1] = true } -- same mark, must NOT double count to 2!
	items.DupedSmiley = { [9] = { Position = mkv3(15, 0, 0), End = os.clock() + 20 } }
	glide_target = nil
	load_mod("tasks/farm/duped/19.dupedsmiley", "@s/tasks/farm/duped/19.dupedsmiley")
	registered.dupedsmiley({})
	assert(glide_target == nil, "19.dupedsmiley must NOT double-count PreciseMark (only 1 real mark < min 2)")
	items.Mark[2] = { Position = mkv3(2, 0, 0) }
	registered.dupedsmiley({})
	assert(glide_target ~= nil and glide_target.X == 15, "19.dupedsmiley must accept scorching>=50 & marks==2 with love disabled")

	-- 5. 30.flames.luau uses Flame Heat remaining duration & particles.luau handles LocalFlames A="N"/"D"
	local fp_target = nil
	local cur_flame_tile = { TimerStart = 982, TimerDur = 20 } -- 2s left (<= 4)
	MODS["@s/movement"] = { FarmParticle = function(pos) fp_target = pos; return true end }
	workspace.GetServerTimeNow = function() return 1000 end
	Config.Set("flames", true, true)
	Config.Set("scorching", false, true)
	MOCK_REMOTES.GetBuffTile = function(name)
		if name == "Flame Heat" then return cur_flame_tile end
		return nil
	end
	local fpos = mkv3(4, 0, 4)
	items.Flame = { [mkv3(6, 0, 0)] = { Active = true, Position = mkv3(6, 0, 0), End = os.clock() + 8 } }
	load_mod("tasks/farm/red/30.flames", "@s/tasks/farm/red/30.flames")
	assert(registered.flames({}) == true and fp_target ~= nil, "30.flames must farm when Flame Heat has <=4s left")
	fp_target = nil
	cur_flame_tile = { TimerStart = 995, TimerDur = 20 } -- 15s left (> 4)
	assert(registered.flames({}) == true and fp_target == nil, "30.flames must skip when Flame Heat has >4s left")

	local hooked_fx = nil
	getconnections = function() return { { Function = function() end } } end
	hookfunction = function(_, fn) hooked_fx = fn; return function() end end
	newcclosure = function(fn) return fn end
	table.clear(items.Flame)
	load_mod("listeners/functions/particles", "@s/listeners/functions/particles_v117")
	assert(hooked_fx ~= nil)
	hooked_fx("LocalFlames", { A = "N", FID = 77, PID = 1, P = fpos, T = 8, D = false })
	assert(items.Flame[fpos] ~= nil, "LocalFlames A='N' must register flame")
	hooked_fx("LocalFlames", { A = "D", FID = 77 })
	assert(items.Flame[fpos] == nil, "LocalFlames A='D' with FID must delete flame cleanly without crashing")

	-- 6. 25.prioritytoken.luau tolerates Dark Heat tile with nil TimerDur
	MOCK_REMOTES.GetBuffTile = function() return { TimerStart = nil, TimerDur = nil } end
	items.Token = {}
	items.BuffToken = { [501] = { Name = "Dark Heat", Pos = mkv3(3, 0, 0), End = os.clock() + 5 } }
	MODS["@s/tasks/farm/tokens/25.prioritytoken"] = nil
	local pt_ok, pt_err = pcall(function()
		load_mod("tasks/farm/tokens/25.prioritytoken", "@s/tasks/farm/tokens/25.prioritytoken")
		if registered.prioritytoken then registered.prioritytoken({}) end
	end)
	assert(pt_ok, "25.prioritytoken crashed on Dark Heat nil TimerDur: " .. tostring(pt_err))

	-- 7. 6.vicious.luau missing WTs folder & 7.aphid.luau stale field invalidation
	workspace.Particles = { FindFirstChild = function() return nil end }
	items.Avoid = {}
	items.Vicious = { Field = "Sunflower Field", Root = { Position = mkv3(5, 0, 5) } }
	load_mod("tasks/farm/avoid/6.vicious", "@s/tasks/farm/avoid/6.vicious")
	assert(registered.avoidvicious({}) == true, "6.vicious must not crash when WTs is missing")
	local aphid_a = { Parent = {} }
	local aphid_b = { Parent = {} }
	items.Aphid = {
		[aphid_a] = { Field = "Sunflower Field", Root = { Position = mkv3(1, 0, 0) } },
		[aphid_b] = { Field = "Pine Tree Forest", Root = { Position = mkv3(99, 0, 0) } },
	}
	load_mod("tasks/farm/avoid/7.aphid", "@s/tasks/farm/avoid/7.aphid")
	local ctx1 = {}
	registered.avoidaphid(ctx1)
	assert(ctx1.Origin and ctx1.Origin.X == 1)
	MockState.FieldName = "Pine Tree Forest"
	local ctx2 = {}
	registered.avoidaphid(ctx2)
	assert(ctx2.Origin and ctx2.Origin.X == 99, "7.aphid must switch away from stale aphid on field change")

	-- 8. 23.coconuts empty bucket returns true & 14.xflamelineup reads Scorching Star Aura
	local saved_route = MODS["@s/tasks/farm/falling/route"]
	MODS["@s/tasks/farm/falling/route"] = function() return true end
	items.Coconut = {}
	load_mod("tasks/farm/falling/23.coconuts", "@s/tasks/farm/falling/23.coconuts")
	assert(registered.coconuts({}) == true, "23.coconuts empty bucket must return true")
	MODS["@s/tasks/farm/falling/route"] = saved_route
	items.XFlame = 20
	items.Scorching = 0
	items.Precise = {}
	MOCK_REMOTES.GetBuffInfo = function(n) if n == "Scorching Star Aura" then return os.time(), 10 end return nil end
	MockManager.EnabledTasks.precise = true
	load_mod("tasks/farm/red/14.xflamelineup", "@s/tasks/farm/red/14.xflamelineup")
	assert(registered.xflamelineup({}) == true, "14.xflamelineup empty bucket must return true")

	-- 9. listeners/functions/rbc_mobs.luau Mega Mechsquito order inside get_existing()
	local rbc_src = FILES["listeners/functions/rbc_mobs"]
	local ge_start = assert(rbc_src:find("const function get_existing()", 1, true))
	local idx_mega = rbc_src:find('"Mega Mechsquito"', ge_start, true)
	local idx_norm = rbc_src:find('"Mechsquito"', ge_start, true)
	assert(idx_mega and idx_norm and idx_mega < idx_norm, "rbc_mobs must check Mega Mechsquito before Mechsquito")

	-- 10. tasks/main/2.menus.luau De Morgan guard & passives.luau idempotent enable
	local menus_src = FILES["tasks/main/2.menus"]
	assert(menus_src:find("if not first and not found_cancel then", 1, true) ~= nil, "2.menus De Morgan fix missing")
	local saved_listeners = MODS["@s/core/listeners"]
	local saved_events = MOCK_REMOTES.Events
	local pass_conn_count, pass_disc_count = 0, 0
	MODS["@s/core/listeners"] = {
		_m = {},
		Get = function(k) return MODS["@s/core/listeners"]._m[k] end,
		Add = function(k, c) pass_conn_count += 1; MODS["@s/core/listeners"]._m[k] = c end,
		Disconnect = function(k) if MODS["@s/core/listeners"]._m[k] then pass_disc_count += 1; MODS["@s/core/listeners"]._m[k] = nil end end,
	}
	MOCK_REMOTES.Events = { PlayerAbilityEvent = { OnClientEvent = { Connect = function() return { Disconnect = function() end } end } } }
	local pass_toggle = load_mod("listeners/events/passives", "@s/listeners/events/passives")
	pass_toggle(true)
	pass_toggle(true)
	assert(pass_conn_count == 1 and pass_disc_count == 0, "passives(true) called twice must not disconnect itself")
	MODS["@s/core/listeners"] = saved_listeners
	MOCK_REMOTES.Events = saved_events

	-- Restore
	items.DupedBear = {}
	items.DupedSmiley = {}
	items.Mark = {}
	items.PreciseMark = {}
	items.Flame = {}
	items.BuffToken = {}
	items.Vicious = nil
	items.Aphid = {}
	items.Coconut = {}
	items.Precise = {}
	items.XFlame = nil
	items.Scorching = nil
	firesignal = saved_uis_fn
	getconnections = saved_getconn
	hookfunction = saved_hook
	newcclosure = saved_newc
	workspace.FindFirstChild = saved_ws_find
	workspace.GetServerTimeNow = saved_ws_time
	workspace.Particles = nil
	MOCK_REMOTES.GetBuffTile = saved_buff_tile
	MOCK_REMOTES.GetBuffInfo = saved_buff_info
	MODS["@s/services"] = saved_svc
	MODS["@s/movement"] = saved_mov
	MODS["@s/tasks/farm/get_field"] = saved_gf
	MODS["@s/tasks/farm/check_range"] = saved_cr
	MODS["@s/utils/hit"] = saved_hit
	MODS["@s/movement/walk"] = saved_walk
	MODS["@s/utils/constants/bear_morph"] = saved_bear
	MODS["@s/utils/constants/smiley"] = saved_smiley_c
	MockManager.Add = saved_add
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	MockState.FieldName = saved_fname
	MockState.FieldPosition = saved_fpos
	MockState.FieldSize = saved_fsize
	MockState.Context.Cancelled = saved_cancel
	MockState.Context.Cancelled2 = saved_cancel2
	for k, v in pairs(saved_cfg) do Config.Set(k, v, true) end
	Vector3 = saved_v3
	Enum = saved_enum
end)

check("v1.17.1: Wave 2 BSS remotes, schemas, stickers, RBC, badges, beequips, hive, amulets, quests & modals", function()
	local saved_v3 = Vector3
	local saved_ws_find = workspace.FindFirstChild
	local saved_ws_time = workspace.GetServerTimeNow
	local saved_svc = MODS["@s/services"]
	local saved_mov = MODS["@s/movement"]
	local saved_buff_tile = MOCK_REMOTES.GetBuffTile
	local saved_buff_info = MOCK_REMOTES.GetBuffInfo
	local saved_btn = MOCK_REMOTES.Button
	local saved_ev_printer = MOCK_REMOTES.Event.StickerPrinterActivate
	local saved_ev_discard = MOCK_REMOTES.Event.StickerDiscard
	local saved_ev_cond = MOCK_REMOTES.Event.NectarCondenser
	local saved_ev_pkg = MOCK_REMOTES.Event.ItemPackageEvent
	local saved_ev_toy = MOCK_REMOTES.Event.ToyEvent
	local saved_ev_cell = MOCK_REMOTES.Event.ConstructHiveCellFromEgg
	local saved_ev_bond = MOCK_REMOTES.Event.GetBondToLevel
	local saved_ev_rbc_end = MOCK_REMOTES.Event.RoboBearRoundEnd
	local saved_ev_rbc_claim = MOCK_REMOTES.Event.RoboBearClaimRewards
	local saved_getcb = getcallbackvalue
	local saved_cache = MOCK_REMOTES.Cache
	local saved_cfg = {}
	for _, k in {
		"printer", "printer_eggs", "stacker_discard", "discard_stickers", "condenser", "condenser_nectars",
		"rbc_buy_pass", "rbc_buy_drives", "rbc_pass_cooldown", "rbc_reroll_bees", "rbc_reroll_bees_max",
		"rbc_quit_at_round", "rbc_disable_at_round_min", "rbc_enabled", "hive_mutations_types", "hive_mutations_min_val",
		"hive_lvl_up", "hive_lvl_up_target", "hive_buy_treats", "hive_lvl_up_buy_all",
		"dapper", "dapper_slots", "beequips_to_buy", "bq_real_pot", "badges_prio", "badges_bl",
		"star_amulet", "star_amulet_double",
	} do
		saved_cfg[k] = Config.Values[k]
	end
	local function mkv3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return mkv3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b) return mkv3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
		})
	end
	Vector3 = { new = mkv3, zero = mkv3(0, 0, 0) }
	MODS["@s/movement"] = { Move = function() return true end }
	local saved_sp = MockPlayer.SpawnPos
	MockPlayer.SpawnPos = { Value = { Position = mkv3(0, 0, 0) } }

	-- 1. stickers.luau: Printer sends display name "Basic Egg", Discard skips IsPlaced(), Condenser checks >=10 vial cap
	local printer_arg, discarded_n, cond_called = nil, 0, false
	MOCK_REMOTES.Event.StickerPrinterActivate = function(a) printer_arg = a end
	MOCK_REMOTES.Event.StickerDiscard = function() discarded_n += 1 end
	MOCK_REMOTES.Event.NectarCondenser = function() cond_called = true end
	MOCK_REMOTES.GetBuffTile = function() return { TimerStart = 1000, TimerDur = 50000 } end
	workspace.GetServerTimeNow = function() return 1000 end
	local stickers = load_mod("features/stickers", "@s/features/stickers")
	Config.Set("printer", true, true)
	Config.Set("printer_eggs", { ["Basic Egg"] = true }, true)
	assert(stickers.TryStickerPrinter({ Eggs = { Basic = 1 }, StatCache = {} }) == true)
	assert(printer_arg == "Basic Egg", "StickerPrinterActivate must send 'Basic Egg', got " .. tostring(printer_arg))

	Config.Set("stacker_discard", true, true)
	Config.Set("discard_stickers", { ["Rubber Duck"] = true }, true)
	local placed_st = { GetTypeName = function() return "Rubber Duck" end, IsPlaced = function() return true end }
	local free_st = { GetTypeName = function() return "Rubber Duck" end, IsPlaced = function() return false end }
	assert(stickers.TryDiscardStickers({ Stickers = { Book = { placed_st, free_st } } }) == 1 and discarded_n == 1,
		"TryDiscardStickers must skip IsPlaced() sticker")

	Config.Set("condenser", true, true)
	Config.Set("condenser_nectars", { Comforting = true }, true)
	assert(stickers.TryNectarCondenser({ Eggs = { ComfortingVial = 10 } }) == false and not cond_called,
		"TryNectarCondenser must skip when >=10 vials owned")
	assert(stickers.TryNectarCondenser({ Eggs = { ComfortingVial = 3 } }) == true and cond_called,
		"TryNectarCondenser must condense when <10 vials owned")

	-- 2. rbc.luau: COG_UPGRADES, Bundle drive purchase, Free Robo Pass Dispenser, Cogs check on reroll
	local pkg_call, toy_call = nil, nil
	MOCK_REMOTES.Event.ItemPackageEvent = function(op, data) pkg_call = { op = op, data = data } end
	MOCK_REMOTES.Event.ToyEvent = function(name) toy_call = name end
	MOCK_REMOTES.Button = function() return "Use Free Robo Pass Dispenser", "Green", false end
	local disp_obj = { FindFirstChild = function(_, n) return if n == "Platform" then { Position = mkv3(0, 0, 0), IsA = function() return true end } else nil end }
	workspace.FindFirstChild = function(_, n)
		if n == "Toys" then return { FindFirstChild = function(_, tn) return if tn == "Free Robo Pass Dispenser" then disp_obj else nil end } end
		return nil
	end
	local rbc = load_mod("features/rbc", "@s/features/rbc")
	assert(rbc.CogUpgrades.RAM == true and rbc.CogUpgrades.Fission == true and rbc.CogUpgrades["Stack Overflow"] == true and rbc.CogUpgrades.Outsource == nil,
		"COG_UPGRADES must match verified BSS CogsPerRound upgrades")
	Config.Set("rbc_buy_pass", true, true)
	Config.Set("rbc_buy_drives", { Blue = true }, true)
	assert(rbc.TryBuyDrivesAndPass({ Eggs = { RoboPass = 0, BlueDrive = 0 } }) == true and toy_call == "Free Robo Pass Dispenser",
		"RoboPass must use Free Robo Pass Dispenser toy")
	assert(rbc.TryBuyDrivesAndPass({ Eggs = { RoboPass = 1, BlueDrive = 0 } }) == true
		and pkg_call and pkg_call.data.Category == "Bundle" and pkg_call.data.Type == "Robo Bear Blue Drive",
		"Drives must purchase Category='Bundle' 'Robo Bear Blue Drive'")
	Config.Set("rbc_reroll_bees", true, true)
	Config.Set("rbc_reroll_bees_max", 2, true)
	local idx_low, reroll_low = rbc.PickBestBeeIndex({ { Type = "Basic" } }, 0, { Eggs = { Cog = 1 } })
	assert(not reroll_low and idx_low == 1, "PickBestBeeIndex must not reroll when Cogs < reroll cost")

	-- 3. 27.badges.luau: BSS NextTier/LastTier/GoalAmount/CurrentAmount & Hive Combo
	local badges_mod_tbl = {
		GetSetData = function(name)
			if name == "Pine Tree" then return { LastTier = 2, NextTier = 3, CurrentAmount = 900000, GoalAmount = 1000000 } end
			if name == "Sunflower" then return { LastTier = 5, NextTier = nil, CurrentAmount = 999, GoalAmount = 999 } end
			return { LastTier = 0, NextTier = 1, CurrentAmount = 0, GoalAmount = 10000 }
		end,
	}
	assert(FILES["tasks/main/27.badges"]:find('"Hive Combo"', 1, true) ~= nil and FILES["tasks/main/27.badges"]:find('"Ticket"', 1, true) == nil,
		"27.badges must replace bogus Ticket badge with Hive Combo")
	assert(FILES["tasks/main/27.badges"]:find("GoalAmount", 1, true) ~= nil and FILES["tasks/main/27.badges"]:find("CurrentAmount", 1, true) ~= nil,
		"27.badges must use BSS GoalAmount/CurrentAmount keys")

	-- 4. hive.luau: Energy/AbilityRate mul mutations & bond_mul
	local fed_qty = nil
	MOCK_REMOTES.Event.GetBondToLevel = function() return 200, 2 end -- 200 / (10 * 2) = 10 treats
	MOCK_REMOTES.Event.ConstructHiveCellFromEgg = function(_, _, _, q) fed_qty = q end
	local hive = load_mod("features/hive", "@s/features/hive")
	Config.Set("hive_mutations_types", { Energy = true }, true)
	Config.Set("hive_mutations_min_val", 15, true)
	assert(hive.MatchesMutationTarget({ Mutas = { Energy = 1.20 } }) == true, "Energy=1.20 must match >=15% mutation")
	Config.Set("hive_mutations_types", { AbilityRate = true }, true)
	Config.Set("hive_mutations_min_val", 4, true)
	assert(hive.MatchesMutationTarget({ Mutas = { AbilityRate = 1.05 } }) == true, "AbilityRate=1.05 must match >=4% mutation")
	Config.Set("hive_lvl_up", true, true)
	Config.Set("hive_lvl_up_target", 10, true)
	hive.StepLevelUpHive({ Honeycomb = { x1 = { y1 = { Type = "Basic", Lvl = 5 } } }, Eggs = { Treat = 50 } })
	assert(fed_qty == 10, "StepLevelUpHive must apply GetBondToLevel bond_mul (expected 10, got " .. tostring(fed_qty) .. ")")

	-- 5. amulets.luau: BaseConversionRate="Convert Amount", BeeAttack, PollenConversion Params
	local amulets = load_mod("features/amulets", "@s/features/amulets")
	local stats = amulets.ParseBSSMods({
		Mods = {
			{ Type = "BaseConversionRate", Value = 150 },
			{ Type = "BeeAttack", Value = 2 },
			{ Type = "PollenConversion", Value = 0.12, Params = { Color = "Blue" } },
		},
	})
	assert(stats["Convert Amount"] == 150 and stats["Bee Attack"] == 2 and stats["Instant Blue Conversion"] == 0.12,
		"amulets ParseBSSMods must map BaseConversionRate/BeeAttack/PollenConversion Params")

	-- 6. beequips.luau: Dapper Bundle 1..max_slot, CycleLimit & quality overlay dedupe
	local bq_src = FILES["features/beequips"]
	assert(bq_src:find("Dapper Bundle {slot_idx}", 1, true) ~= nil and bq_src:find("info.CycleLimit", 1, true) ~= nil,
		"beequips must iterate Dapper Bundle 1..max_slot and respect CycleLimit")
	assert(bq_src:find('gsub("%s*%(%d+%.%d+%)$", "")', 1, true) ~= nil, "beequips must dedupe trailing quality overlay")

	-- 7. 24.star_amulet.luau uses getcallbackvalue instead of reading write-only OnClientInvoke
	assert(FILES["tasks/main/24.star_amulet"]:find("getcallbackvalue", 1, true) ~= nil,
		"24.star_amulet must use getcallbackvalue")

	-- 8. 12.rbc.luau quit sets Phase="End" instead of immediate ClaimRewards
	assert(FILES["tasks/main/12.rbc"]:find('live.Phase = "End"', 1, true) ~= nil,
		"12.rbc quit_at_round must wait for Phase='End'")

	-- 9. quests.luau guards nil Tag/MonsterType & 20.quests.luau Craft remaining count
	local q_src = FILES["features/quests"]
	assert(q_src:find("CRAFT_RECIPES", 1, true) ~= nil and q_src:find('quest_type == "Level"', 1, true) ~= nil,
		"quests.luau must include Level task and CRAFT_RECIPES fallback")
	local q20_src = FILES["tasks/main/20.quests"]
	assert(q20_src:find("q.Progress[3] - q.Progress[2]", 1, true) ~= nil and q20_src:find("normalize_npc_name", 1, true) ~= nil,
		"20.quests must compute Craft remaining count and normalize suffixed NPC names")

	-- 10. utils/config.luau LoadSecrets before ImportJSON
	local cfg_src = FILES["utils/config"]
	local load_fn_idx = assert(cfg_src:find("const function LoadConfig(", 1, true))
	local sec_idx = assert(cfg_src:find("Config.LoadSecrets()", load_fn_idx, true))
	local imp_idx = assert(cfg_src:find("ImportJSON(raw, name)", load_fn_idx, true))
	assert(sec_idx < imp_idx, "LoadConfig must call LoadSecrets() before ImportJSON()")

	-- Restore
	workspace.FindFirstChild = saved_ws_find
	workspace.GetServerTimeNow = saved_ws_time
	MOCK_REMOTES.GetBuffTile = saved_buff_tile
	MOCK_REMOTES.GetBuffInfo = saved_buff_info
	MOCK_REMOTES.Button = saved_btn
	MOCK_REMOTES.Event.StickerPrinterActivate = saved_ev_printer
	MOCK_REMOTES.Event.StickerDiscard = saved_ev_discard
	MOCK_REMOTES.Event.NectarCondenser = saved_ev_cond
	MOCK_REMOTES.Event.ItemPackageEvent = saved_ev_pkg
	MOCK_REMOTES.Event.ToyEvent = saved_ev_toy
	MOCK_REMOTES.Event.ConstructHiveCellFromEgg = saved_ev_cell
	MOCK_REMOTES.Event.GetBondToLevel = saved_ev_bond
	MOCK_REMOTES.Event.RoboBearRoundEnd = saved_ev_rbc_end
	MOCK_REMOTES.Event.RoboBearClaimRewards = saved_ev_rbc_claim
	MOCK_REMOTES.Cache = saved_cache
	MODS["@s/services"] = saved_svc
	MODS["@s/movement"] = saved_mov
	getcallbackvalue = saved_getcb
	MockPlayer.SpawnPos = saved_sp
	for k, v in pairs(saved_cfg) do Config.Set(k, v, true) end
	Vector3 = saved_v3
end)

check("v1.17.2: Wave 3 clocks, planters FieldDeg, movement/scheduler hardening, UI sync, WS gen & webhook ResetStats", function()
	-- 1. route_rules.luau removes permanent decorations_destroyed latch
	local rr_src = FILES["movement/pathfinding/route_rules"]
	assert(rr_src:find("decorations_destroyed", 1, true) == nil, "route_rules must not permanently latch hide_decorations")
	local rr = load_mod("movement/pathfinding/route_rules", "@s/movement/pathfinding/route_rules")
	local prev_hd = Config.Values.hide_decorations
	Config.Set("hide_decorations", true, true)
	local b1 = rr({ DecorationsDestroyed = { { From = 1, To = 2 } } }, {})
	assert(b1 and b1.Edges and b1.Edges[1] and b1.Edges[1][2] == true, "DecorationsDestroyed must block when hide_decorations=true")
	Config.Set("hide_decorations", false, true)
	local b2 = rr({ DecorationsDestroyed = { { From = 1, To = 2 } } }, {})
	assert(not (b2 and b2.Edges and b2.Edges[1] and b2.Edges[1][2]), "DecorationsDestroyed must unblock when hide_decorations=false")
	Config.Set("hide_decorations", prev_hd, true)

	-- 2. Clock normalization across Wave 3 modules
	for _, k in { "movement/init", "tasks/farm/red/16.precisemaintain", "tasks/farm/falling/9.combo", "tasks/farm/plane/26.clouds", "tasks/farm/tokens/25.prioritytoken" } do
		assert(FILES[k]:find("GetServerTimeNow", 1, true) ~= nil, k .. " must use workspace:GetServerTimeNow()")
	end

	-- 3. 22.planters.luau uses FieldDeg instead of nonexistent PlanterDegradation
	local p_src = FILES["tasks/main/22.planters"]
	assert(p_src:find("PlanterDegradation", 1, true) == nil and p_src:find("cache.FieldDeg", 1, true) ~= nil,
		"22.planters must use FieldDeg instead of PlanterDegradation")

	-- 4. movement/walk.luau MoveTowardFor returns false on timeout & Stopped uses Health<=0
	local w_src = FILES["movement/walk"]
	assert(w_src:find("humanoid.Health <= 0", 1, true) ~= nil, "walk.Stopped must check Health <= 0")
	assert(w_src:find("if duration <= 0 then\n\t\t\treturn false", 1, true) ~= nil, "MoveTowardFor must return false on timeout")

	-- 5. jump.luau guards NaN .Unit on zero distance
	assert(FILES["movement/pathfinding/paths/jump"]:find("if distance > 1e-4 then", 1, true) ~= nil,
		"jump.luau must guard zero distance before normalizing direction")

	-- 6. core/manager.luau includes badges & sprouts in TASK_INTERRUPT_CATEGORY
	local mgr_src = FILES["core/manager"]
	assert(mgr_src:find('badges = "Toys"', 1, true) ~= nil and mgr_src:find('sprouts = "Toys"', 1, true) ~= nil,
		"manager.luau must categorize badges & sprouts under Toys")

	-- 7. core/tasks.luau guards State.Notify & tasks/init.luau guards EXCLUSIVE_FARM_TASKS fallback with Cancelled
	assert(FILES["core/tasks"]:find("assert(State.Notify)", 1, true) == nil, "core/tasks must not assert(State.Notify)")
	assert(FILES["tasks/init"]:find("if not Context.Cancelled then\n\t\t\t\t\t\t\t\t\trun_fallback()", 1, true) ~= nil,
		"tasks/init must guard EXCLUSIVE_FARM_TASKS run_fallback with not Context.Cancelled")

	-- 8. websocket.luau exports SendFollowState & generation guard; webhook.luau exports ResetStats
	local ws_src = FILES["integrations/websocket"]
	assert(ws_src:find("SendFollowState = SendFollowState", 1, true) ~= nil and ws_src:find("generation == my_gen", 1, true) ~= nil,
		"websocket.luau must export SendFollowState and enforce monotonic generation")
	local wh_src = FILES["integrations/webhook"]
	assert(wh_src:find("ResetStats = ResetStats", 1, true) ~= nil, "webhook.luau must export ResetStats")
	assert(FILES["tasks/tabs/1.home"]:find("ResetStats", 1, true) ~= nil, "1.home reset_stats must call webhook.ResetStats()")

	-- 9. 9.settings.luau syncs hide_balloons & non-destructive hide_decorations in ApplyInitial/RestoreVisuals
	local s9 = FILES["ui_config_actions/9.settings"]
	assert(s9:find("apply_hide_decorations", 1, true) ~= nil and s9:find("sync_hide_balloons()", 1, true) ~= nil,
		"9.settings must wire non-destructive hide_decorations and sync_hide_balloons in ApplyInitial")

	-- 10. 11.sprinklers.luau guards StateFollow.Field ~= nil & token_telemetry prune_active increments Expired
	assert(FILES["tasks/farm/11.sprinklers"]:find("StateFollow.Field ~= nil", 1, true) ~= nil,
		"11.sprinklers must require StateFollow.Field ~= nil")
	assert(FILES["utils/token_telemetry"]:find("stats[rec.Mode].Expired += 1", 1, true) ~= nil,
		"token_telemetry prune_active must increment Expired")
	assert(FILES["listeners/functions/marks"]:find('name == "Destroy"', 1, true) ~= nil,
		"marks.luau must handle Destroy alongside AnimDestroy")
	assert(FILES["tasks/farm/plane/26.clouds"]:find("not data.Plane.Parent", 1, true) ~= nil
		and FILES["tasks/farm/plane/28.fuzzbombs"]:find("not data.Plane.Parent", 1, true) ~= nil,
		"clouds and fuzzbombs must guard despawned Plane.Parent")
end)

check("v1.17.3: Configurable token_hold_ms dwell (Tween HoldAt, WalkSpeed hold, duped tokens, early exit)", function()
	local saved_v3 = Vector3
	local saved_rp = RaycastParams
	local saved_enum = Enum
	local saved_mov_t = MODS["@s/movement/tween"]
	local saved_svc = MODS["@s/services"]
	local saved_root = MockState.Root
	local saved_hum = MockState.Humanoid
	local saved_fpos = MockState.FieldPosition
	local saved_cancel = MockState.Context.Cancelled
	local saved_cancel2 = MockState.Context.Cancelled2
	local saved_tw = Config.Values.tween_enabled
	local saved_tf = Config.Values.tween_farm
	local saved_ms = Config.Values.token_hold_ms

	local function mkv3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, {
			__add = function(a, b) return mkv3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b) return mkv3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
			__index = function(s, k) if k == "Magnitude" then return math.sqrt(s.X * s.X + s.Y * s.Y + s.Z * s.Z) end end,
		})
	end
	Vector3 = { new = mkv3, zero = mkv3(0, 0, 0) }
	RaycastParams = { new = function() return {} end }
	Enum = Enum or {}
	Enum.RaycastFilterType = Enum.RaycastFilterType or { Include = 1 }
	local seen_hold_dur = nil
	MODS["@s/movement/tween"] = {
		TweenTo = function() return true end,
		GlideTo = function() return true end,
		HoldAt = function(_, dur, is_done)
			seen_hold_dur = dur
			return is_done()
		end,
		ReleaseGlide = function() end,
	}
	local items = MODS["@s/listeners/state"].Items
	items.TokensIdMap = items.TokensIdMap or {}
	local tb = { [777] = mkv3(10, 4, 0) }
	items.TokensIdMap[777] = { End = os.clock() + 10, Bucket1 = tb }
	MockState.Root = { Position = mkv3(10, 4, 0) }
	MockState.Humanoid = { WalkSpeed = 50, Health = 100, Move = function() end }
	MockState.FieldPosition = mkv3(0, 1, 0)
	MockState.Context.Cancelled = false
	MockState.Context.Cancelled2 = false
	Config.Set("tween_enabled", true, true)
	Config.Set("tween_farm", true, true)
	Config.Set("token_hold_ms", 450, true)

	local mov = load_mod("movement/init", "@s/movement/init_v1173")
	assert(mov.FarmParticle(mkv3(10, 4, 0), 4, tb, 777, true) == false)
	assert(seen_hold_dur ~= nil and math.abs(seen_hold_dur - 0.45) < 1e-6,
		"Tween HoldAt must honor token_hold_ms=450 (got " .. tostring(seen_hold_dur) .. ")")

	-- Duped tokens also read token_hold_ms
	for _, dk in { "tasks/farm/duped/19.dupedsmiley", "tasks/farm/duped/20.dupedbear", "tasks/farm/duped/22.dupedtokens" } do
		assert(FILES[dk]:find('ConfigValues["token_hold_ms"]', 1, true) ~= nil, dk .. " must use token_hold_ms")
	end

	-- Cleanup
	tb[777] = nil
	items.TokensIdMap[777] = nil
	MODS["@s/movement/tween"] = saved_mov_t
	MODS["@s/services"] = saved_svc
	MockState.Root = saved_root
	MockState.Humanoid = saved_hum
	MockState.FieldPosition = saved_fpos
	MockState.Context.Cancelled = saved_cancel
	MockState.Context.Cancelled2 = saved_cancel2
	Config.Set("tween_enabled", saved_tw, true)
	Config.Set("tween_farm", saved_tf, true)
	Config.Set("token_hold_ms", saved_ms, true)
	Vector3 = saved_v3
	RaycastParams = saved_rp
	Enum = saved_enum
end)

check("v1.17.4: 1.convert falls back to WalkTo when tween_farm=false & uses Balloon Blessing TimerDur", function()
	local c_src = FILES["tasks/farm/1.convert"]
	assert(c_src:find('ConfigValues["tween_enabled"] == true and ConfigValues["tween_farm"] == true', 1, true) ~= nil,
		"1.convert must gate GlideTo on both tween_enabled and tween_farm")
	assert(c_src:find('GetBuffTile("Balloon Blessing")', 1, true) ~= nil,
		"1.convert must read Balloon Blessing TimerDur via GetBuffTile")
	assert(c_src:find("dist={dist_xz}", 1, true) ~= nil,
		"1.convert error log must report dist, phase, and hb")
end)

-- Use fresh module bindings for these scenarios and restore every shared fixture,
-- including keys whose original value was nil.
local function isolated(name, run)
	check(name, function()
		local saved = {}
		for _, t in { MODS, MockState, MockState.Context, MockPlayer, MOCK_REMOTES, MOCK_REMOTES.Event,
			registered_tasks, MockManager.EnabledTasks, Config.Values, VFS, mock_quests_state, workspace } do
			saved[t] = table.clone(t)
		end
		local vec, cf, rp, enum, del, exists = Vector3, CFrame, RaycastParams, Enum, delfile, isfile
		local ok, err = pcall(run)
		for t, old in saved do
			table.clear(t)
			for k, v in old do t[k] = v end
		end
		Vector3, CFrame, RaycastParams, Enum, delfile, isfile = vec, cf, rp, enum, del, exists
		assert(ok, tostring(err))
	end)
end

isolated("v1.18.0: blessing boundary, instant and aura precedence, hive bounds, session and cancellation", function()
	local v = Vector3.new
	local cfg = Config.Values
	local phase = { Value = "Idle" }
	local pad = { Position = v(0, 5, 0), IsA = function(_, name) return name == "BasePart" end }
	local owner = { Value = MockPlayer }
	local model = { FindFirstChild = function(_, n) return if n == "Platform" then pad elseif n == "PlayerRef" then owner else nil end }
	MockPlayer.Honeycomb = { Value = { Phase = phase, Platform = { Value = model } } }
	MockPlayer.CoreStats = { Pollen = { Value = 72 }, Capacity = { Value = 1000 } }
	local cache = { HiveBalloon = { Pollen = 500 }, Eggs = { ["Micro-Converter"] = 1 }, PlayerActiveTimes = {} }
	local rem, aura = 3301, true
	local pos = v(0, 8, 0)
	local pressed, used, steps, walks = 0, 0, 0, 0
	local cancel, drain
	MockState.Root = { Position = pos }
	MockState.Character = { PrimaryPart = MockState.Root }
	MockState.Humanoid = { Health = 100 }
	MockState.Console = { Status = function() end, Error = function() end }
	MockState.Context.Cancelled, MockState.Context.Cancelled2, MockState.Context.IgnoreConvert = nil, nil, nil
	MOCK_REMOTES.Cache = function() return cache end
	MOCK_REMOTES.GetBuffTile = function(name)
		if name == "Balloon Blessing" then return { TimerStart = mock_now - 3900 + rem, TimerDur = 3900 } end
		if name == "Festive Blessing" then return { TimerStart = mock_now - 5, TimerDur = if aura then 15 else 1 } end
	end
	MOCK_REMOTES.GetBuffInfo = function(name) return if name == "Festive Blessing" then mock_now - 5 else nil end
	MOCK_REMOTES.Event.PlayerActivesCommand = function() used += 1 end
	MOCK_REMOTES.Button = function(kind, _, plr, platform)
		assert(kind == "Hives" and platform == model and plr == MockPlayer)
		pressed += 1
		if drain then
			phase.Value = if phase.Value == "Idle" then "Making" else "Idle"
			MockPlayer.CoreStats.Pollen.Value = 0
		end
	end
	local svc = table.clone(MODS["@s/services"])
	svc.RunService = { Heartbeat = { Wait = function()
		steps += 1
		return steps <= (if drain then 2 else 1)
	end } }
	svc.WaitWhile = function() return true end
	MODS["@s/services"] = svc
	MODS["@s/movement"] = { Move = function()
		MockState.Root.Position = pos
		if cancel then MockState.Context[cancel] = true end
		return true
	end }
	MODS["@s/movement/walk"] = { WalkTo = function() walks += 1 end }
	MODS["@s/features/materials"] = { Run = function() end }
	cfg.convert_honey, cfg.convert_honey_at, cfg.convert_instant = true, 1, true
	cfg.convert_allowed_instants = { ["Micro Converter"] = true }
	cfg.convert_balloon, cfg.convert_balloon_at, cfg.convert_balloon_bag = true, 55, false
	cfg.convert_honey_mask, cfg.convert_reset, cfg.convert_enzymes, cfg.convert_cool_breeze = false, false, false, false
	cfg.convert_field, cfg.convert_wait, cfg.convert_festive_gift, cfg.tween_farm = false, false, false, false
	cfg.convert_snowflake, cfg.convert_coconut_stand = false, false
	load_mod("tasks/farm/1.convert", "@test/convert")
	local function trip()
		steps, pressed, used, walks = 0, 0, 0, 0
		registered_tasks.convert(MockState.Context)
		return pressed
	end
	assert(trip() == 0 and used == 0, "55:01 and active aura")
	rem = 3300
	cache.PlayerActiveTimes.Coconut = mock_now
	assert(trip() == 1 and used == 0, "55:00 must win over cooldown and active blessing")
	cache.PlayerActiveTimes.Coconut = nil
	rem, aura = 3086, false
	assert(trip() == 1 and used == 0, "51:26 must win over Micro-Converter")
	rem = 3301
	assert(trip() == 0 and used == 1, "expired aura cannot suppress bag action")
	cfg.convert_balloon_bag, cfg.convert_balloon_bloat = true, false
	assert(trip() == 1 and used == 0, "explicit bag override must win over instant items")
	cfg.convert_balloon_bag = false
	cfg.convert_instant, drain = false, true
	assert(trip() == 2 and phase.Value == "Idle", "stop our bag-only trip while balloon is early")
	drain, rem = false, 3000
	pos = v(10, 5, 0)
	assert(trip() == 1 and walks == 1, "inclusive XZ and lower Y boundaries")
	for _, invalid in { v(10.1, 5, 0), v(0, 4.99, 0), v(0, 45, 0) } do
		pos = invalid
		assert(trip() == 0 and walks == 1, "must recheck failed approach")
	end
	pos = v(0, 8, 0)
	for _, key in { "IgnoreConvert", "Cancelled", "Cancelled2" } do
		cancel = key
		assert(trip() == 0, "cancelled during Move: " .. key)
		MockState.Context[key] = nil
	end
	cancel, owner.Value = nil, {}
	assert(trip() == 0, "never operate another player's platform")
end)

isolated("v1.18.0: tracked glide follows Y, WalkSpeed damps horizontal slide and counts sustained contact", function()
	local v = Vector3.new
	Vector3 = { new = v, zero = v(0, 0, 0) }
	RaycastParams, Enum = { new = function() return {} end }, { RaycastFilterType = { Include = 1 } }
	local root = { Position = v(0, 7, 0), AssemblyLinearVelocity = v(95, 2, -12) }
	MockState.Root, MockState.FieldPosition = root, v(0, 4, 0)
	MockState.Context.Cancelled, MockState.Context.Cancelled2 = false, false
	MockState.Humanoid = { Health = 100, WalkSpeed = 100, Move = function() end }
	local target = v(10, 10, 0)
	local bucket = { [1] = target }
	local map = { [1] = { End = os.clock() + 10 } }
	MODS["@s/listeners/state"] = { Items = { TokensIdMap = map } }
	local timeouts, holds, frames = 0, 0, 0
	MODS["@s/utils/token_telemetry"] = {
		RecordAttempt = function() end, RecordSweep = function() end,
		RecordTimeout = function() timeouts += 1 return 1 end,
	}
	local svc = table.clone(MODS["@s/services"])
	svc.RunService = { PreRender = { Wait = function()
		frames += 1
		assert(frames <= 12)
		if frames == 1 then
			assert(root.AssemblyLinearVelocity.X == 0 and root.AssemblyLinearVelocity.Z == 0 and root.AssemblyLinearVelocity.Y == 2)
			root.Position = v(14, 10, 0)
		else root.Position = target end
		return 0.1
	end } }
	MODS["@s/services"] = svc
	MODS["@s/movement/tween"] = {
		GlideTo = function(goal, _, _, _, lock)
			assert(lock == false and goal.Y == 11)
			root.Position = goal
			return true
		end,
		HoldAt = function(goal, seconds, done)
			assert(seconds == 0.5 and goal.Y == 11)
			holds += 1
			bucket[1], map[1] = nil, nil
			return done()
		end,
	}
	Config.Values.tween_enabled, Config.Values.tween_farm, Config.Values.token_hold_ms = true, true, 500
	local mov = load_mod("movement/init", "@test/contact")
	assert(not mov.FarmParticle(target, 4, bucket, 1, true) and holds == 1 and timeouts == 0)
	Config.Values.tween_enabled = false
	bucket[1], map[1] = target, { End = os.clock() + 10 }
	root.Position = target
	assert(not mov.FarmParticle(target, 4, bucket, 1, true))
	assert(frames == 7 and timeouts == 1 and bucket[1], "drift must not consume the 500 ms contact window")
end)

isolated("v1.18.0: profile case matching, rename rollback, failed file probes and private listeners", function()
	local real_delete = delfile
	delfile = function(path)
		if path == "atlas/Original.json" then error("locked") end
		real_delete(path)
	end
	local real_exists = isfile
	isfile = function(path)
		if path == "atlas/BadProbe.json" then error("denied") end
		return real_exists(path)
	end
	local auto = load_mod("utils/autoload", "@s/utils/autoload")
	local utils = load_mod("utils/config", "@test/config")
	assert(not auto.Add(MockPlayer.Name:upper()))
	assert(auto.Add("TestFriend") and not auto.Add("testfriend"))
	assert(auto.Select("TESTFRIEND") and MockState.SelectedProfile.Username == "TestFriend")
	assert(utils.CreateConfig("Original") and auto.Set())
	assert(not utils.RenameConfig("Original", "Copy"), "Rename should fail on locked source")
	assert(VFS["atlas/Original.json"] and not VFS["atlas/Copy.json"])
	assert(auto.Select("testfriend") and MockState.SelectedProfile.Autoload == "Original")
	assert(not utils.CreateConfig("BadProbe") and not VFS["atlas/BadProbe.json"])
	isfile = real_exists
	local seen = {}
	local unsubscribe = Config.Subscribe("webhook_url", function(val) table.insert(seen, val) end)
	VFS["atlas/_secrets.json"] = '{"webhook_url":"PRIVATE_TEST"}'
	assert(Config.LoadSecrets() and Config.LoadSecrets())
	VFS["atlas/_secrets.json"] = "{}"
	assert(Config.LoadSecrets())
	unsubscribe()
	assert(#seen == 2 and seen[1] == "PRIVATE_TEST" and seen[2] == "")
end)

isolated("v1.18.0: quest donations require item eligibility and use outstanding quantity, equipped tools skipped", function()
	local svc = table.clone(MODS["@s/services"])
	svc.ReplicatedStorage = table.clone(svc.ReplicatedStorage)
	svc.ReplicatedStorage.EggTypes = "@test/eggs"
	MODS["@s/services"] = svc
	MODS["@test/eggs"] = { Get = function(id) return { DonatableToWindShrine = id == "HardWax" } end }
	local pad = { Position = Vector3.new(0, 1, 0), IsA = function() return true end }
	local shrine = { FindFirstChild = function() return pad end }
	workspace.FindFirstChild = function() return { FindFirstChild = function() return shrine end } end
	MOCK_REMOTES.StatTools = {}
	local donations, equips = {}, 0
	MOCK_REMOTES.Event.WindShrineDonation = function(k, n) table.insert(donations, { k, n }) end
	MOCK_REMOTES.Event.WindShrineTrigger = function() end
	MODS["@s/movement"] = { Move = function() return true end }
	MODS["@s/features/equipment"] = { Equip = function() equips += 1 end }
	MockState.Active, MockState.Context.Cancelled = true, nil
	local wind = load_mod("features/wind_shrine", "@s/features/wind_shrine")
	local cache = { Eggs = { Treat = 50, HardWax = 8 }, EquippedCollector = "Tide Popper" }
	assert(not wind.Donate(cache, "Treat", 2) and #donations == 0)
	local priority = {
		{ Type = "Tool", Tool = "Tide Popper" },
		{ Type = "Donate", Item = "HardWax", Progress = { 0.4, 4, 10 } },
	}
	MODS["@s/features/quests"] = { State = { Priority = priority } }
	Config.Values.quest_tools, Config.Values.quest_windshrine = true, true
	local quests = load_mod("tasks/main/20.quests", "@test/quest")
	assert(quests.TryPriorityQuests(cache) and equips == 0)
	assert(#donations == 1 and donations[1][1] == "HardWax" and donations[1][2] == 6)
	assert(wind.Donate(cache, "HardWax", 30, true) and donations[2][2] == 8)
end)

isolated("v1.18.0: material exclusions and full objective planters respect field and type", function()
	local calls, buff = {}, "Super Smoothie"
	MOCK_REMOTES.GetBuffInfo = function(n) return if n == buff then mock_now else nil end
	MOCK_REMOTES.Event.PlayerActivesCommand = function(d) table.insert(calls, d.Name) end
	local mats = load_mod("features/materials", "@test/materials")
	local cfg = Config.Values
	cfg.materials = true
	for _, key in { "glue", "enzymes", "purplepotion" } do
		cfg["materials_" .. key] = true
		cfg["materials_" .. key .. "_after_interval"] = true
	end
	local cache = { Eggs = { Enzymes = 2, Glue = 2, PurplePotion = 2 } }
	mats.Run(nil, nil, cache)
	assert(#calls == 0)
	buff, cfg.materials_purplepotion = "Purple Potion", false
	mats.Run(nil, nil, cache)
	assert(#calls == 1 and calls[1] == "Enzymes")
	local objective = { Field = "Test", Planter = "Plastic Planter" }
	MODS["@s/features/quests"] = { State = { Planters = { objective } } }
	MODS["@s/movement/field"] = { Find = function() return "Test" end }
	local planters = load_mod("tasks/main/22.planters", "@test/planters")
	cfg.quest_enabled, cfg.quest_planters, cfg.planters_rewards_enabled = true, true, false
	local p = { Pos = Vector3.new(1, 2, 3), Type = "Plastic", GrowthPercent = 0.99 }
	assert(not planters.ShouldHarvest(p, "Manual"))
	p.GrowthPercent = 1
	assert(planters.ShouldHarvest(p, "Manual") and planters.ShouldHarvest(p, "Cycles"))
	p.Type = "Candy"
	assert(not planters.ShouldHarvest(p, "Manual"))
end)

isolated("v1.18.0: precise avoidance precedes selection, off-field marks and unrelated groups ignored", function()
	local v, cfg = Vector3.new, Config.Values
	MockState.FieldName, MockState.Root, MockState.Humanoid = "Test", { Position = v(0, 5, 0) }, { WalkSpeed = 50 }
	MockPlayer.CoreStats = { Pollen = { Value = 100 }, Capacity = { Value = 100 } }
	local items = { Precise = {}, PreciseCollected = {}, PreciseGroup = { 1, 1, 1 }, PreciseMark = {}, Mark = {} }
	MODS["@s/listeners/state"] = { Items = items }
	MODS["@s/movement/field"] = { Find = function(p) return if p.X > 40 then "Elsewhere" else "Test" end }
	MODS["@s/tasks/farm/check_range"] = function() return true end
	MODS["@s/utils/hit"] = function(avoid) return next(avoid) ~= nil end
	MOCK_REMOTES.GetBuffInfo = function(n) if n == "Precision" then return mock_now, 10 end end
	local svc = table.clone(MODS["@s/services"])
	svc.RunService = { Heartbeat = { Wait = function() return true end } }
	local waits, visits = 0, {}
	svc.WaitWhile = function() waits += 1 end
	MODS["@s/services"] = svc
	MODS["@s/core/manager"] = { Add = MockManager.Add, EnabledTasks = {}, Priorities = { preciseavoid = 1 } }
	MODS["@s/movement"] = { FarmParticle = function(pos, _, _, id)
		table.insert(visits, pos.X)
		items.PreciseCollected[id] = true
		return true
	end }
	MODS["@s/movement/pathfinding/mesh_cache"] = function() end
	MODS["@s/movement/pathfinding"] = {}
	cfg.precise, cfg.precise_mark, cfg.scorching = true, true, false
	cfg.convert_precise_stand, cfg.convert_precise_stand_at = true, 90
	for i = 1, 3 do
		items.Precise[i] = { Position = v(i * 5, 5, 0), End = os.clock() + 5, Mark = i == 1, Field = "Test" }
	end
	load_mod("tasks/farm/red/15.preciseavoid", "@test/preciseavoid")
	local ctx = {}
	assert(registered_tasks.preciseavoid(ctx) and ctx.Avoid and not ctx.Precise)
	cfg.precise_mark_stand = true
	items.PreciseMark[9], items.Mark[9] = true, { Position = v(50, 5, 0) }
	items.Precise[2].Field, items.PreciseGroup[3] = "Elsewhere", 2
	load_mod("tasks/farm/red/18.precise", "@test/precise")
	assert(registered_tasks.precise({ Precise = { Action = "Collect", ID = 1, Pos = items.Precise[1].Position } }))
	assert(#visits == 1 and visits[1] == 5 and waits == 0)
end)

print("PASS_UNITS: original suite and regression checks passed")
