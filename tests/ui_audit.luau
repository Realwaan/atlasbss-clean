-- Runs after regressions.luau, with no real Roblox, file or network access.
-- Exercise the production widget code but isolate all actions from gameplay.
local function audit_ui()
	local failures = {}
	local function expect(value, reason)
		if not value then table.insert(failures, reason) end
	end
	local function load(path)
		return load_mod(path, "@s/" .. path)
	end
	local cfg = load("core/config")
	cfg.GenerateDefaults(tabs)
	local uiState = MODS["@s/state"]
	uiState.Notify = function() end
	local configUtils = load("utils/config")
	local function event()
		local e = signal()
		function e:Once(fn)
			local c
			c = self:Connect(function(...)
				c:Disconnect()
				fn(...)
			end)
			return c
		end
		return e
	end
	local function noop() end
	local function xy(x, y) return { X = x, Y = y } end
	Vector2 = { new = xy }
	UDim2 = {
		new = function(x, dx, y, dy)
			return xy({ Scale = x or 0, Offset = dx or 0 }, { Scale = y or 0, Offset = dy or 0 })
		end,
		fromOffset = function(x, y) return UDim2.new(0, x, 0, y) end,
		fromScale = function(x, y) return UDim2.new(x, 0, y, 0) end,
	}
	Enum = setmetatable({}, { __index = function() return {} end })
	-- Only grayscale values are used for the color picker input/output check.
	local function gray(v)
		return {
			R = v, G = v, B = v,
			ToHSV = function() return 0, 0, v end,
			ToHex = function() return string.rep(string.format("%02x", math.round(v * 255)), 3) end,
		}
	end
	Color3 = {
		new = function(v) return gray(v or 0) end,
		fromRGB = function(v) return gray(v / 255) end,
		fromHSV = function(_, _, v) return gray(v) end,
		fromHex = function(hex)
			assert(hex:match("^#?%x%x%x%x%x%x$"))
			return gray(tonumber(hex:sub(-2), 16) / 255)
		end,
	}
	ColorSequence = { new = noop }
	local methods = {}
	local mt = {
		__index = function(obj, key)
			if key == "Parent" then return obj._parent end
			if methods[key] then return methods[key] end
			for _, child in obj._children do
				if child.Name == key then return child end
			end
		end,
		__newindex = function(obj, key, value)
			if key ~= "Parent" then rawset(obj, key, value) return end
			local old = obj._parent
			if old then table.remove(old._children, table.find(old._children, obj)) end
			rawset(obj, "_parent", value)
			if value then table.insert(value._children, obj) end
		end,
	}
	local eventNames = {"Destroying", "Activated", "Focused", "FocusLost", "DragStart", "DragContinue", "MouseEnter", "MouseLeave"}
	Instance = { new = function(class)
		local obj = {
			_children = {}, _signals = {}, Name = class, ClassName = class, Visible = true, Text = "",
			AbsolutePosition = xy(0, 0), AbsoluteSize = xy(200, 20), CanvasPosition = xy(0, 0),
		}
		for _, name in eventNames do obj[name] = event() end
		return setmetatable(obj, mt)
	end }
	function methods:Clone()
		local copy = Instance.new(self.ClassName)
		for key, value in self do
			if key:sub(1, 1) ~= "_" and not table.find(eventNames, key) then copy[key] = value end
		end
		for _, child in self._children do child:Clone().Parent = copy end
		return copy
	end
	function methods:GetChildren() return table.clone(self._children) end
	function methods:FindFirstChildOfClass(class)
		for _, child in self._children do
			if child.ClassName == class then return child end
		end
		return nil
	end
	function methods:IsA(class) return class == self.ClassName or class == "GuiObject" end
	function methods:IsFocused() return false end
	function methods:GetPropertyChangedSignal(key)
		self._signals[key] = self._signals[key] or event()
		return self._signals[key]
	end
	function methods:Destroy()
		self.Destroying:Fire()
		for _, child in self:GetChildren() do child:Destroy() end
		self.Parent = nil
	end
	local services = MODS["@s/services"]
	services.TextService = { GetTextSize = function() return xy(100, 20) end }
	services.UserInputService = { GetMouseLocation = function() return xy(10, 10) end }
	services.GuiService = { GetGuiInset = function() return xy(0, 0) end }
	services.TweenService = { Create = function(_, obj, _, props)
		local done = event()
		return { Completed = done, Play = function()
			for key, value in props do obj[key] = value end
			done:Fire()
		end }
	end }
	MODS["@s/library/utils"] = {
		AddCorner = noop, AddListLayout = noop, AddPadding = noop, BindMainColor = noop, OriginalColor = gray(1),
	}
	local modal
	MODS["@s/library/elements/modal"] = function()
		local box = Instance.new("Frame")
		Instance.new("TextBox").Parent = box
		modal = { Instance = box, Box = box, Bar = Instance.new("Frame") }
		return modal
	end
	MODS["@s/library/elements/button_bar"] = function() return Instance.new("TextButton") end
	MODS["@s/library/elements/space"] = noop
	local confirm = load("library/features/confirm")
	local showIf = load("library/show_if")
	local oldCache = MOCK_REMOTES.Cache
	local groups = {3982592}
	MOCK_REMOTES.Cache = function() return { Groups = groups } end
	local widgets = {}
	for _, name in {"button", "label", "slider", "switch", "dropdown", "textbox", "colorpicker"} do
		widgets[name] = load("library/elements/" .. name)
	end

	-- Check that the confirmation belongs to the selected target, even after an immediate switch.
	local selected = "Alpha"
	local confirmDelete = confirm("Delete", function() return "Delete " .. selected end)
	assert(not confirmDelete())
	selected = "Beta"
	expect(not confirmDelete(), "confirmation accepted a different target")
	expect(confirmDelete(), "second click on the new target did not confirm")
	local oldWidget, newWidget = Instance.new("Frame"), Instance.new("Frame")
	local refreshed = false
	cfg.BindUpdate(oldWidget, "replacement", noop)
	cfg.BindUpdate(newWidget, "replacement", function() refreshed = true end)
	oldWidget:Destroy()
	cfg.Set("replacement", true, true)
	expect(refreshed, "destroying the old widget erased its replacement's binding")
	newWidget:Destroy()
	local called = 0
	local disconnect
	disconnect = cfg.Subscribe("listener_test", function() disconnect() end)
	cfg.Subscribe("listener_test", function() called += 1 end)
	cfg.Set("listener_test", true, true)
	expect(called == 1, "one listener unsubscribing skipped the next listener")

	local originalTitle = "Untouched"
	cfg.Set("window_title", originalTitle, true)
	for _, payload in {'[1]', '["wrong"]', '{"unexpected":true}', '{"dashboard_key":"ignored"}', '{"window_title":false}', '{"window_title":null}'} do
		local ok = configUtils.ImportJSON(payload)
		expect(not ok and cfg.Values.window_title == originalTitle, "invalid paste replaced active settings: " .. payload)
		cfg.Set("window_title", originalTitle, true)
	end
	expect(configUtils.ImportJSON("{}") and cfg.Values.window_title == "", "explicit empty object did not reset defaults")
	local savedSecrets = VFS["atlas/_secrets.json"]
	local decoder = MockHttp.JSONDecode
	local corrupt = '{"webhook_url":"PRIVATE_FIXTURE"'
	VFS["atlas/_secrets.json"] = corrupt
	local attemptedDecode = false
	MockHttp.JSONDecode = function(self, raw)
		if raw == corrupt then
			attemptedDecode = true
			error("bad input " .. raw)
		end
		return decoder(self, raw)
	end
	local loaded, message = cfg.LoadSecrets()
	assert(attemptedDecode and not loaded and message and not message:find("PRIVATE_FIXTURE", 1, true))
	assert(not cfg.Set("webhook_url", "INVALID_UPDATE") and not cfg.SaveSecrets())
	cfg.Set("window_title", "Still usable")
	assert(cfg.SaveConfig(true, true) and VFS["atlas/default.json"]:find("Still usable", 1, true))
	expect(VFS["atlas/_secrets.json"] == corrupt, "failed secrets load followed by destructive overwrite")
	MockHttp.JSONDecode = decoder
	VFS["atlas/_secrets.json"] = savedSecrets
	assert(cfg.LoadSecrets() and cfg.SaveConfig(true, true))
	cfg.Set("webhook_url", "STALE_FIXTURE", true)
	VFS["atlas/_secrets.json"] = "{}"
	assert(cfg.LoadSecrets())
	expect(cfg.Values.webhook_url == "", "removed private settings retained previous values")
	VFS["atlas/_secrets.json"] = savedSecrets
	assert(cfg.LoadSecrets())
	local parent = Instance.new("Frame")
	local gate = Instance.new("Frame")
	showIf.Bind(gate, { Id = "mobile_toggle" })
	assert(not gate.Visible)
	cfg.Set("mobile_toggle", true, true)
	assert(gate.Visible)
	gate:Destroy()
	assert(#cfg.GetEvents("mobile_toggle").Listeners == 0)
	cfg.Set("mobile_toggle", false, true)

	-- Modal backing settings. The five board variants are fixed fixtures, not live reward pools.
	MOCK_REMOTES.MemoryMatchGameTypes = { Basic = {}, BadgeGuild = {}, Night = {}, ["35Zone"] = {}, Winter = {} }
	load("utils/constants/smiley")
	load("utils/constants/duped_tokens")
	load("utils/constants/priority_tokens")
	load("utils/constants/bees")
	load("features/materials")
	local modals = {}
	for _, name in {"smiley", "duped_tokens", "materials", "memory_match", "stickers", "priority_tokens", "bear_priority", "planters_rewards", "amulet", "beequips", "hive", "rbc"} do
		table.insert(modals, load("ui_modals/schema/" .. name))
	end
	cfg.GenerateDefaults(modals)

	-- Rebuild schemas with the same dependencies as a populated UI.
	local field = MODS["@s/movement/field"]
	field.AllFields = { "Dandelion Field", "Rose Field", "Pine Tree Forest" }
	field.List = function() return field.AllFields end
	field.ListRed = function() return { "Rose Field" } end
	field.ListBlue = function() return { "Pine Tree Forest" } end
	field.ListWhite = function() return { "Dandelion Field" } end
	MOCK_REMOTES.IsBeesmas = false
	local production = {}
	for i = 1, 10 do
		for key in FILES do
			if key:match("^ui_schema/" .. i .. "%.") then table.insert(production, load(key)) end
		end
	end
	assert(#production == 10)
	cfg.Set("cannon", true, true)
	local count, incomplete = 0, 0
	local function exercise(item, isModal)
		local kind, id, title = item.Kind, item.ID, item.Title
		local create, opt, default = widgets[kind], item.Options or {}, cfg.Defaults[id]
		local callbacks, last = 0, nil
		local function changed(key, value)
			assert(key == id, id)
			callbacks += 1
			last = value
		end
		local row
		if kind == "switch" then
			row = create(parent, title, id, default, changed, opt)
			row.TextButton.Activated:Fire()
			if opt.Confirm then
				assert(callbacks == 0)
				row.TextButton.Activated:Fire()
			end
			assert(callbacks == 1 and last == (not default), id)
			cfg.GetUpdateEvent(id)(default)
			assert((row.TextButton.Text ~= "") == default)
			if opt.Settings then
				local gear = 0
				cfg.OnChange(opt.Settings, function() gear += 1 end)
				row:GetChildren()[#row:GetChildren()].Activated:Fire()
				assert(gear == 1)
				print("WIDGET", "Gear", "button", opt.Settings, title, "dispatch")
			end
		elseif kind == "slider" then
			row = create(parent, title, id, item.Min, item.Max, default, changed, opt)
			local control = if opt.Indent then row.Frame else row
			local drag = control.Drag.UIDragDetector
			drag.DragStart:Fire()
			drag.DragContinue:Fire(xy(if default == item.Max then 0 else 200, 0))
			assert(callbacks == 1 and last == (if default == item.Max then item.Min else item.Max), id)
			control.TextBox.Text = "bad input"
			control.TextBox.FocusLost:Fire()
			assert(callbacks == 1 and control.TextBox.Text == tostring(last), id)
			control.TextBox.Text = tostring(item.Max + 10)
			control.TextBox.FocusLost:Fire()
			assert(tonumber(control.Value.Text) == item.Max)
		elseif kind == "textbox" then
			row = create(parent, title, id, default, changed, opt)
			local box = (if opt.Indent then row.Frame else row).TextBox
			box.Focused:Fire()
			box.Text = if opt.Number then "1.25" else "sample"
			box.FocusLost:Fire()
			assert(last == (if opt.Number then 1.25 else "sample"))
			if cfg.ExcludedFromExport[id] or opt.Clear then assert(not box.Text:find("sample")) end
			if opt.Number then
				box.Focused:Fire()
				box.Text = "1e999"
				box.FocusLost:Fire()
				assert(callbacks == 1)
			end
		elseif kind == "label" then
			row = create(parent, item.Text, id, opt)
			cfg.GetUpdateEvent(id)("Updated")
			assert(row.Text == "Updated")
		elseif kind == "button" then
			cfg.OnChange(id, function() callbacks += 1 end)
			row = create(parent, title, id, opt)
			row.Activated:Fire()
			if opt.Confirm then
				assert(callbacks == 0)
				row.Activated:Fire()
			end
			assert(callbacks == 1)
		elseif kind == "dropdown" then
			if isModal then
				local updates = 0
				local off = cfg.Subscribe(id, function() updates += 1 end)
				cfg.Set(id, { Sample = true }, true)
				assert(cfg.Values[id].Sample and updates == 1)
				cfg.Set(id, default, true)
				off()
				return "state only"
			end
			local notified = false
			uiState.Notify = function() notified = true end
			row = create(parent, title, id, item.Values, default, changed, opt)
			row.TextButton.Activated:Fire()
			local list = row.Frame.ScrollingFrame
			local button
			for _, choice in list:GetChildren() do
				if choice:IsA("TextButton") and choice.Name ~= default then button = choice break end
			end
			if button then
				local name = button.Name
				if row.Frame.TextBox.Visible then
					local search = row.Frame.TextBox
					search.Text = name:upper()
					search:GetPropertyChangedSignal("Text"):Fire()
					assert(button.Visible)
				end
				button.Activated:Fire()
				assert(callbacks == 1)
				if opt.Multiple or opt.Blacklist then
					assert(type(last) == "table" and last[name] ~= default[name])
					button.Activated:Fire()
					assert(callbacks == 2 and last[name] == default[name])
				else
					assert(last == name and not list.Visible)
				end
			end
			if not list.Visible and not button then assert(notified, id) end
			uiState.Notify = noop
			cfg.Events[id].DropdownClose()
			assert(not list.Visible)
			row:Destroy()
			expect(not cfg.GetUpdateEvent(id) and not cfg.Events[id].DropdownClose, "stale dropdown callbacks " .. id)
			return if button then "selection" else "no alternative"
		elseif kind == "colorpicker" then
			row = create({}, parent, title, id, default, changed, opt)
			row.Activated:Fire()
			local edited = false
			for _, child in modal.Box:GetChildren() do
				if child.TextBox and child.TextBox.Text:find("Hex") then
					child.TextBox.Focused:Fire()
					child.TextBox.Text = "#808080"
					child.TextBox.FocusLost:Fire()
					edited = true
				end
			end
			assert(edited and last == "#808080")
			row.Activated:Fire()
		else
			error("Untested widget kind " .. kind)
		end
		row:Destroy()
		expect(not cfg.GetUpdateEvent(id), "stale widget callback " .. id)
		return if kind == "button" then "dispatch" elseif kind == "label" then "update" else "input"
	end
	local function visit(tab, group, isModal)
		for _, item in group.Children or {} do
			if item.Children then
				visit(tab, item, isModal)
			elseif item.ID then
				local ok, result = pcall(exercise, item, isModal)
				assert(ok, item.ID .. " " .. tostring(result))
				count += 1
				if result == "no alternative" or result == "state only" then incomplete += 1 end
				print("WIDGET", if isModal then "Modal" else tab.Title, item.Kind, item.ID, item.Title or item.Text, result)
			end
		end
	end
	for _, tab in production do visit(tab, tab, false) end
	for _, tab in modals do visit(tab, tab, true) end
	groups = nil
	local changed = false
	local restricted = widgets.switch(parent, "Group", "test_group", false, function() changed = true end, {Group = true})
	expect(pcall(function() restricted.TextButton.Activated:Fire() end) and not changed, "missing group data broke switch")
	restricted:Destroy()
	MOCK_REMOTES.Cache = oldCache
	-- Run the real schema renderer and search logic over the production tabs.
	-- Use actual tab buttons, the search field and result rows, with a simplified folder layout.
	local resultRows = {}
	services.UserInputService.InputBegan = event()
	MODS["@s/library/features/search/highlight"] = noop
	local prefabs = load("library/features/search/prefabs")
	MODS["@s/library/features/search/prefabs"] = {
		CreateContents = prefabs.CreateContents,
		CloneResult = function()
			local result = prefabs.CloneResult()
			table.insert(resultRows, result)
			return result
		end,
	}
	MODS["@s/library/utils"].AddListLayout = function() return {} end
	load("library/elements/tab")
	MODS["@s/library/elements/folder"] = function()
		return {
			Box = Instance.new("Frame"), SetOpen = noop, IsHidden = function() return false end,
			SetFiltered = noop, OnAvailabilityChanged = noop, SetLayout = noop,
		}
	end
	local ui = {Tabs = {}, TabButtons = Instance.new("Frame"), Main = Instance.new("Frame")}
	uiState.SelectedTab, uiState.Desktop = nil, true
	local search = load("library/features/search/init")(ui)
	local items = load("library/render_schema")(ui, production)
	assert(#ui.Tabs == 11 and uiState.SelectedTab.Name == "Home")
	local function checkPage(index)
		assert(uiState.SelectedTab.Index == index)
		for i, page in ui.Tabs do
			assert(page.Left.Visible == (i == index))
			if page.Right then assert(page.Right.Visible == (i == index and uiState.Desktop)) end
		end
	end
	for _, desktop in {true, false} do
		uiState.Desktop = desktop
		for i, tab in production do
			local button = ui.Tabs[i + 1].Button
			button.MouseEnter:Fire()
			button.Activated:Fire()
			button.MouseLeave:Fire()
			assert(uiState.SelectedTab.Name == tab.Title)
			checkPage(i + 1)
		end
	end
	uiState.Desktop = true
	ui.Tabs[2].Button.Activated:Fire()
	ui.Tabs[10].Button.Activated:Fire()
	assert(uiState.SelectedTab.Name == "Settings")
	checkPage(10)
	print("[PASS] All ten tab buttons select one page in both layouts, including Home to Settings")
	local searchBox = search.TextBox
	searchBox.ReleaseFocus = noop
	searchBox.CaptureFocus = noop
	expect(searchBox.PlaceholderText == "Search by name, section or ID", "search input has no useful prompt")
	search.SetItems(items)
	search.Toggle()
	checkPage(1)
	search.Close()
	checkPage(10)
	search.Toggle()
	checkPage(1)
	local function query(term)
		searchBox.Text = term
		searchBox:GetPropertyChangedSignal("Text"):Fire()
	end
	query("User Interface")
	local foundTitle = false
	for _, row in resultRows do
		if row.Visible and row.Title.Text == "Window Title" and row.Path.Text:find("User Interface", 1, true) then
			foundTitle = true
		end
	end
	expect(foundTitle, "User Interface search missed Window Title")
	query("  WINDOW_TITLE  ")
	assert(resultRows[1].Visible and resultRows[1].Title.Text == "Window Title")
	resultRows[1].Activated:Fire()
	assert(uiState.SelectedTab.Name == "Settings")
	checkPage(10)
	search.Toggle()
	for _, key in {"webhook_url", "webhook_graph_url", "webhook_disconnect_id", "dashboard_key"} do
		cfg.Set(key, "SENSITIVE_FIXTURE", true)
		query(key)
		assert(#resultRows > 0 and resultRows[1].Visible, key)
		expect(not resultRows[1].Value.Text:find("SENSITIVE_FIXTURE"), "search displayed private field " .. key)
	end
	query("window_scale")
	searchBox.FocusLost:Fire(true)
	assert(uiState.SelectedTab.Name == "Settings")
	query("no such entry")
	for _, row in resultRows do assert(not row.Visible) end
	assert(#failures == 0, tostring(#failures) .. " UI failures: " .. table.concat(failures, ", ", 1, math.min(12, #failures)))
	print("[PASS] Production tab rendering, search navigation and private setting redaction")
	print("[PASS] Checked " .. count .. " production and modal IDs (" .. incomplete .. " limited checks), plus gear actions")
end

audit_ui()
print("PASS_UI")
