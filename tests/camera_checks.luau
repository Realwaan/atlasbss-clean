-- The camera mock models yaw in degrees, including shortest-arc interpolation.
check("Tween camera limits third-person turns and leaves other views unchanged", function()
	local services = MODS["@s/services"]
	local state = MODS["@s/state"]
	local cfg = MODS["@s/core/config"]
	local oldEnum, oldCamera = Enum, workspace.CurrentCamera
	local oldRun, oldInput, oldVR = services.RunService, services.UserInputService, services.VRService
	local firstTask, secondTask = state.Task1, state.Task2
	state.Task1, state.Task2 = nil, nil
	Enum = {
		RenderPriority = { First = { Value = 0 }, Last = { Value = 2000 } },
		CameraType = { Custom = 1, Follow = 2, Scriptable = 3 },
		UserInputType = { MouseButton2 = 2 },
	}
	local bound, priorities = {}, {}
	services.RunService = {
		BindToRenderStep = function(_, name, priority, fn)
			assert(not priorities[name] and not bound[priority])
			bound[priority], priorities[name] = fn, priority
		end,
		UnbindFromRenderStep = function(_, name)
			bound[priorities[name]], priorities[name] = nil, nil
		end,
	}
	local manual = false
	services.UserInputService = { IsMouseButtonPressed = function() return manual end }
	services.VRService = { VREnabled = false }
	local function delta(a, b) return (b - a + 180) % 360 - 180 end
	local function position(z)
		return setmetatable({Z = z}, {__sub = function(a,b) return { Magnitude = math.abs(a.Z - b.Z) } end})
	end
	local function view(yaw, pos)
		local frame = {yaw = yaw, Position = pos or position(10)}
		frame.Rotation = frame
		function frame:AngleBetween(other) return math.rad(math.abs(delta(self.yaw, other.yaw))) end
		function frame:Lerp(other, t) return view(self.yaw + delta(self.yaw, other.yaw) * t) end
		return setmetatable(frame, {__add = function(a, p) return view(a.yaw, p) end})
	end
	local camera = {CameraType = 1, CameraSubject = {}, Focus = view(0, position(0)), CFrame = view(0)}
	workspace.CurrentCamera = camera
	local enable = load_mod("library/features/camera_comfort", "@s/library/features/camera_comfort")
	local settings = load_mod("ui_config_actions/9.settings", "@s/ui_config_actions/9.settings")
	assert(cfg.Defaults.camera_comfort == false and cfg.Defaults.camera_turn_rate == 150)
	cfg.RunAction("camera_comfort", true)
	enable(true)
	assert(bound[0] and bound[2000])

	local function step(yaw, dt, travel)
		bound[0]()
		local requested = view(yaw)
		camera.CFrame = requested
		state.TweenCameraFrame = travel
		bound[2000](dt)
		assert(camera.CFrame.Position == requested.Position and not state.TweenCameraFrame)
		return camera.CFrame.yaw
	end
	cfg.Values.camera_turn_rate = 120
	for _, fps in {30, 60, 144} do
		camera.CameraSubject = {}
		assert(step(0, 1/fps, false) == 0)
		for n = 1, fps/2 do
			assert(math.abs(step(150, 1/fps, true) - n * 120/fps) < 1e-5)
		end
		bound[0]()
		assert(camera.CFrame.yaw == 150, "the controller inherited a filtered frame")
	end
	assert(step(179, 1/60, false) == 179)
	local crossing = step(-179, 1/60, true)
	assert(crossing > 179 and crossing < 180)
	for _ = 1, 60 do step(-179, 1/60, false) end
	assert(math.abs(delta(camera.CFrame.yaw, -179)) < 0.01)
	assert(step(0, 1/60, false) == 0)
	cfg.Values.camera_turn_rate = 60
	assert(math.abs(step(90, 1, true) - 3) < 1e-5, "stall jumped past the turn cap")
	assert(step(-30, 1/60, false) == -30, "filter intercepted walking")
	state.Task1 = {Name = "combat"}
	assert(step(120, 1/60, true) == 120)
	state.Task1 = nil
	for _, mode in {"manual", "firstPerson", "cutscene", "vr"} do
		step(0, 1/60, false)
		manual = mode == "manual"
		camera.Focus.Position = position(if mode == "firstPerson" then 10 else 0)
		camera.CameraType = if mode == "cutscene" then 3 else 1
		services.VRService.VREnabled = mode == "vr"
		assert(step(115, 1/60, true) == 115, mode)
		manual, camera.CameraType, services.VRService.VREnabled = false, 1, false
		camera.Focus.Position = position(0)
	end
	step(0, 1/60, false)
	assert(step(90, 1/60, true) < 2)
	camera.CFrame = view(85)
	bound[0]()
	assert(camera.CFrame.yaw == 85, "overwrote another camera controller")
	camera.CameraSubject = {}
	assert(step(120, 1/60, true) == 120)
	assert(step(0, 1/60, true) > 118)
	cfg.RunAction("camera_comfort", false)
	assert(not next(bound) and camera.CFrame.yaw == 0)
	enable(true)
	settings.RestoreVisuals()
	assert(not next(bound))
	Enum, workspace.CurrentCamera = oldEnum, oldCamera
	services.RunService, services.UserInputService, services.VRService = oldRun, oldInput, oldVR
	state.Task1, state.Task2 = firstTask, secondTask
	cfg.Values.camera_turn_rate = cfg.Defaults.camera_turn_rate
end)
