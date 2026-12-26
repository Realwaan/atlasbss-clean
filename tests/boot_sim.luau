-- Strict Roblox Instance mock boot simulator for dist/script.luau.
-- Verifies full production bundle boots end-to-end with 0 warnings against real BSS remote names.
local init_errors = {}
function warn(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring(select(i, ...))
	end
	table.insert(init_errors, table.concat(parts, " "))
end

local function sig()
	local c = {}
	return {
		Connect = function(_, fn)
			c[fn] = true
			return { Disconnect = function() c[fn] = nil end }
		end,
		Once = function(_, fn)
			c[fn] = true
			return { Disconnect = function() c[fn] = nil end }
		end,
		Fire = function(_, ...)
			for fn in pairs(c) do fn(...) end
		end,
	}
end

Vector2 = { new = function(x, y) return { X = x or 0, Y = y or 0 } end }
Vector3 = {
	new = function(x, y, z)
		local vx, vy, vz = x or 0, y or 0, z or 0
		return setmetatable({
			X = vx, Y = vy, Z = vz,
			Magnitude = math.sqrt(vx * vx + vy * vy + vz * vz),
			Unit = { X = 0, Y = 0, Z = 1 },
		}, {
			__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
			__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
			__mul = function(a, b) return Vector3.new(a.X * b, a.Y * b, a.Z * b) end,
		})
	end,
}
UDim = { new = function(s, o) return { Scale = s or 0, Offset = o or 0 } end }
UDim2 = {
	new = function(a, b, c, d)
		return { X = { Scale = a or 0, Offset = b or 0 }, Y = { Scale = c or 0, Offset = d or 0 } }
	end,
	fromOffset = function(x, y) return UDim2.new(0, x, 0, y) end,
	fromScale = function(x, y) return UDim2.new(x, 0, y, 0) end,
}
Color3 = {
	new = function(r, g, b)
		return {
			R = r or 0, G = g or 0, B = b or 0,
			ToHSV = function() return 0, 0, 1 end,
			ToHex = function() return "ffffff" end,
		}
	end,
	fromRGB = function(r, g, b) return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end,
	fromHSV = function() return Color3.new(1, 1, 1) end,
	fromHex = function() return Color3.new(1, 1, 1) end,
}
ColorSequence = { new = function() return {} end }
ColorSequenceKeypoint = { new = function() return {} end }
TweenInfo = { new = function() return {} end }
NumberSequence = { new = function() return {} end }
NumberRange = { new = function() return {} end }
RaycastParams = { new = function() return {} end }
OverlapParams = { new = function() return {} end }
CFrame = {
	new = function(x, y, z) return { Position = Vector3.new(x or 0, y or 0, z or 0) } end,
	lookAt = function(p) return { Position = p } end,
}
Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function() return 0 end }) end })

local function make_inst(cls, name, children, props)
	local obj = {
		ClassName = cls,
		Name = name or cls,
		_children = children or {},
		ChildAdded = sig(), ChildRemoved = sig(),
		DescendantAdded = sig(), DescendantRemoving = sig(),
		Destroying = sig(), Activated = sig(),
		Focused = sig(), FocusLost = sig(),
		MouseEnter = sig(), MouseLeave = sig(),
		DragStart = sig(), DragContinue = sig(), DragEnd = sig(),
		Changed = sig(),
		Visible = true, Enabled = true, Text = "",
		AbsoluteSize = { X = 1280, Y = 720 },
		AbsolutePosition = { X = 0, Y = 0 },
		AbsoluteCanvasSize = { X = 200, Y = 400 },
		AbsoluteWindowSize = { X = 200, Y = 200 },
		CanvasPosition = { X = 0, Y = 0 },
		Padding = { Scale = 0, Offset = 0 },
		PaddingTop = { Scale = 0, Offset = 0 },
		PaddingBottom = { Scale = 0, Offset = 0 },
		PaddingLeft = { Scale = 0, Offset = 0 },
		PaddingRight = { Scale = 0, Offset = 0 },
		AbsoluteContentSize = { X = 0, Y = 0 },
		Size = if cls == "Part" or cls == "BasePart" or cls == "MeshPart"
			then Vector3.new(10, 10, 10)
			else UDim2.new(0, 100, 0, 20),
		Position = Vector3.new(0, 5, 0),
		AssemblyLinearVelocity = Vector3.new(0, 0, 0),
		CFrame = { Position = Vector3.new(0, 5, 0) },
	}
	if props then
		for k, v in pairs(props) do obj[k] = v end
	end
	local methods = {}
	function methods:FindFirstChild(n)
		for _, ch in ipairs(self._children) do if ch.Name == n then return ch end end
		return nil
	end
	function methods:FindFirstChildOfClass(c)
		for _, ch in ipairs(self._children) do if ch.ClassName == c then return ch end end
		return nil
	end
	function methods:FindFirstChildWhichIsA(c) return self:FindFirstChildOfClass(c) end
	function methods:WaitForChild(n) return self:FindFirstChild(n) end
	function methods:GetFullName() return self.Name end
	function methods:GetChildren() return self._children end
	function methods:GetDescendants() return self._children end
	function methods:IsA(c)
		return self.ClassName == c or c == "Instance" or c == "GuiObject" or c == "BasePart"
			or (c == "LuaSourceContainer" and self.ClassName == "ModuleScript")
	end
	function methods:GetPropertyChangedSignal() return sig() end
	function methods:Destroy() self.Destroying:Fire() end
	function methods:Clone()
		local copy = make_inst(self.ClassName, self.Name)
		for _, ch in ipairs(self._children) do ch:Clone().Parent = copy end
		return copy
	end
	function methods:IsFocused() return false end
	return setmetatable(obj, {
		__index = function(self, k)
			if methods[k] then return methods[k] end
			if k == "Parent" then return rawget(self, "_parent") end
			for _, ch in ipairs(self._children) do if ch.Name == k then return ch end end
			error(k .. " is not a valid member of " .. self.ClassName .. " '" .. self.Name .. "'", 2)
		end,
		__newindex = function(self, k, v)
			if k == "Parent" then
				rawset(self, "_parent", v)
				if type(v) == "table" and v._children then table.insert(v._children, self) end
				return
			end
			rawset(self, k, v)
		end,
	})
end

Instance = { new = function(cls) return make_inst(cls, cls) end }
typeof = function(v) return if type(v) == "table" and v.ClassName then "Instance" else type(v) end
task = { spawn = function() end, delay = function() end, defer = function() end, cancel = function() end, wait = function() end }
_G = {}

local VFS = { ["atlas/"] = true }
function isfolder(p) return VFS[p .. "/"] == true end
function makefolder(p) VFS[p .. "/"] = true end
function isfile(p) return VFS[p] ~= nil end
function writefile(p, s) VFS[p] = s end
function readfile(p) return VFS[p] end
function delfile(p) VFS[p] = nil end
function listfiles() return {} end
function getconnections() return { { Function = function() end } } end
function isfunctionhooked() return false end
function hookfunction(f) return f end
function restorefunction() end
function newcclosure(f) return f end
function getrenv() return getfenv(1) end
function getsenv() return getfenv(1) end
function getthreadidentity() return 8 end
function setthreadidentity() end
function gethui() return make_inst("ScreenGui", "HUI") end
function cloneref(x) return x end
function clonefunction(f) return f end
function request() return { Success = true, StatusCode = 204, Body = "" } end

local orig_debug = debug
local upvals = {}
debug = setmetatable({
	getupvalue = function(fn, idx)
		if upvals[fn] and upvals[fn][idx] ~= nil then return upvals[fn][idx] end
		return {}
	end,
	getupvalues = function(fn) return upvals[fn] or {} end,
	setupvalue = function() end,
	getinfo = function() return {} end,
}, { __index = orig_debug })

local fake_mods = {}
local function make_mod(name, ret, children)
	local m = make_inst("ModuleScript", name, children)
	fake_mods[m] = ret
	return m
end

local event_names = {
	"DupedTokenCreate", "DupedTokenDestroy", "DupedTokenCharge", "DupedTokenUncharge",
	"StationEvent", "FlyingEntityMove", "FlyingEntityMoveToPart", "FlyingEntityCreate", "FlyingEntityDestroy",
	"RoboBearRoundStart", "RoboBearRoundEnd", "RoboBearBeeSelect", "RoboBearUpgradeSelect",
	"RoboBearQuestSelect", "RoboBearChallengeEnd", "PlayerAbilityEvent", "CollectibleEvent",
	"ServerOfferReward", "YesNoPromptPopUp", "LocalFX", "PoppablePlant_Spawn", "PoppablePlant_Remove",
	"PoppablePlant_Update", "PoppablePlant_InitPlants", "PetalCollected", "ReceiveAlert", "ServerMonsterEvent",
}
local ev_children = {}
for _, en in ipairs(event_names) do
	table.insert(ev_children, make_inst("RemoteEvent", en, {}, { OnClientEvent = sig() }))
end

local fn_lp = function() end; upvals[fn_lp] = { [1] = {} }
local fn_csc = function() end; upvals[fn_csc] = { [1] = { ToyTimes = {}, MonsterTimes = {}, Eggs = {}, Quests = { Active = {} }, Honeycomb = {}, Stickers = { Book = {} } } }
local fn_bt = function() end; upvals[fn_bt] = { [1] = { TilesByTag = {} }, [2] = { TilesByTag = {} } }
local fn_fe = function() end; upvals[fn_fe] = { [1] = {} }
local fn_st = function() end; upvals[fn_st] = { [1] = {} }
local fn_col = function() end; upvals[fn_col] = { [1] = {} }
local fn_npc = function() end; upvals[fn_npc] = { [1] = {} }
local fn_q = function() end; upvals[fn_q] = { [1] = {} }
local fn_la = function() end; upvals[fn_la] = { [1] = {} }

local rs = make_inst("ReplicatedStorage", "ReplicatedStorage", {
	make_mod("Events", { ClientCall = function() end }, ev_children),
	make_inst("Folder", "Activatables", {
		make_mod("Hives", { ButtonText = function() return "" end, ButtonEffect = function() end }),
		make_mod("NPCs", { ButtonText = function() return "" end, ButtonEffect = function() end }),
		make_mod("Shops", { ButtonText = function() return "" end, ButtonEffect = function() end }),
		make_mod("Toys", { ButtonText = function() return "" end, ButtonEffect = function() end }),
	}),
	make_mod("ClientStatCache", { Get = fn_csc }),
	make_mod("ClientStatTools", {}),
	make_mod("StatTools", { CountBees = function() return 40 end }),
	make_mod("ClientMonsterTools", { GetSpawnerCooldown = function() return 60 end }),
	make_mod("LocalPlanters", { CheckForNearbyHarvestablePlanters = fn_lp }),
	make_mod("CameraTools", { PlayerFrozen = false }, { make_mod("CameraCutScenes", { ZoomDisplay = function() end }) }),
	make_mod("LocalFlyingEntity", { new = fn_fe }),
	make_mod("Quests", { Get = fn_q, GetProgression = function() return {} end }),
	make_mod("ClickManager", {}),
	make_mod("MemoryMatchManager", { SetActiveGame = function() end }),
	make_mod("MemoryMatchGameTypes", { Basic = { Pool = {} }, BadgeGuild = { Pool = {} }, Night = { Pool = {} }, ["35Zone"] = { Pool = {} }, Winter = { Pool = {} } }),
	make_mod("NPCs", { Get = fn_npc }),
	make_mod("Collectors", { SyncStats = fn_col }, { make_mod("LocalCollect", { Run = function() end, GetCollectorCooldown = function() return 1 end }) }),
	make_inst("Folder", "Stickers", { make_mod("StickerTypes", { GetTypes = fn_st }), make_mod("StickerFile", { FromData = function(x) return x end }) }),
	make_mod("StickerStack", { IsOffCooldown = function() return true end, GetDonatableStickerFiles = function() return {} end }),
	make_mod("RBCUpgrades", { GetUpgrades = function() return {} end }),
	make_inst("Folder", "LocalAnimation", {
		make_mod("LocalCogmowers", { Init = fn_la }),
		make_mod("LocalCogturrets", { Init = fn_la }),
		make_mod("LocalMechsquitos", { Init = fn_la }),
		make_mod("LocalMegaMechsquitos", { Init = fn_la }),
	}),
	make_inst("Folder", "ClientScripts", { make_inst("Folder", "Listeners", { make_mod("MonsterListener", {}) }) }),
	make_inst("Folder", "Gui", {
		make_inst("Folder", "TileDisplay", { make_mod("BuffTile", { GetBuffTile = fn_bt }) }),
		make_inst("Folder", "MemoryMatchGui", { make_mod("MemoryMatchGuiTile", {}) }),
		make_mod("RewardsPopUp", { Close = function() end }),
		make_mod("WindShrineGui", {}),
		make_mod("RoboBearGui", {}),
	}),
	make_inst("Folder", "ShopTools", { make_mod("CyclingShopTools", { GetCache = function() return {} end }) }),
	make_mod("Badges", {}),
	make_mod("ItemPackages", {
		PlayerHas = function() return false end,
		CanPurchase = function() return true end,
		GetCost = function() return nil end,
	}),
	make_mod("LocalNectarCondenser", {}),
	make_mod("HoneycombTools", {}),
	make_mod("LocalPuffshrooms", {}),
	make_inst("Folder", "EggTypes", {}),
})

local screen_gui = make_inst("ScreenGui", "ScreenGui", {
	make_inst("Frame", "Alerts"),
	make_inst("Frame", "NPC", {
		make_inst("Frame", "OptionFrame"),
		make_inst("TextButton", "ButtonOverlay", {}, { MouseButton1Click = sig() }),
	}),
	make_inst("Frame", "MinigameLayer"),
})
local lp = make_inst("Player", "Tester", {
	make_inst("Folder", "PlayerGui", {
		make_inst("ScreenGui", "LoadingScreenGui", { make_inst("TextLabel", "LoadingMessage", {}, { Visible = false }) }),
		make_inst("Folder", "Camera", { make_inst("Folder", "Controllers", { make_mod("NPC", {}) }) }),
		screen_gui,
	}),
	make_inst("Folder", "CoreStats", {
		make_inst("NumberValue", "Honey", {}, { Value = 1000 }),
		make_inst("NumberValue", "Pollen", {}, { Value = 0 }),
		make_inst("NumberValue", "Capacity", {}, { Value = 10000 }),
	}),
	make_inst("ObjectValue", "Honeycomb", {}, {
		Value = make_inst("Model", "Hive1", {
			make_inst("StringValue", "Phase", {}, { Value = "Idle" }),
			make_inst("ObjectValue", "Platform", {}, { Value = make_inst("Part", "Plat") }),
		}),
	}),
	make_inst("CFrameValue", "SpawnPos", {}, { Value = { Position = Vector3.new(0, 5, 0) } }),
}, {
	UserId = 1,
	Character = make_inst("Model", "Char", {
		make_inst("Part", "HumanoidRootPart"),
		make_inst("Humanoid", "Humanoid", {}, {
			Health = 100, WalkSpeed = 28, JumpPower = 50, JumpHeight = 7.2, UseJumpPower = true,
			Died = sig(), StateChanged = sig(), MoveToFinished = sig(),
		}),
	}),
	CharacterAdded = sig(),
	Idled = sig(),
})

local zones = {}
for _, fn in ipairs({
	"Sunflower Field", "Dandelion Field", "Mushroom Field", "Blue Flower Field", "Clover Field",
	"Strawberry Field", "Spider Field", "Bamboo Field", "Pineapple Patch", "Stump Field",
	"Cactus Field", "Pumpkin Patch", "Pine Tree Forest", "Rose Field", "Mountain Top Field",
	"Coconut Field", "Pepper Patch",
}) do
	table.insert(zones, make_inst("Part", fn))
end

workspace = make_inst("Workspace", "Workspace", {
	make_inst("Folder", "FlowerZones", zones),
	make_inst("Folder", "Toys", {
		make_inst("Model", "Wealth Clock"),
		make_inst("Model", "Sprout Summoner"),
		make_inst("Model", "Field Booster"),
		make_inst("Model", "Supreme Star Amulet Generator"),
	}),
	make_inst("Folder", "MonsterSpawners", {
		make_inst("Part", "Commando Chick"), make_inst("Part", "CoconutCrab"),
		make_inst("Part", "TunnelBear"), make_inst("Part", "King Beetle Cave"), make_inst("Part", "StumpSnail"),
	}),
	make_inst("Folder", "Honeycombs"),
	make_inst("Folder", "Monsters"),
	make_inst("Folder", "Particles"),
	make_inst("Folder", "Flowers"),
	make_inst("Folder", "Clouds"),
	make_inst("Folder", "Sprouts"),
	make_inst("Folder", "NPCs"),
	make_inst("Folder", "Map", { make_inst("Folder", "Gates"), make_inst("Folder", "Ground") }),
	make_inst("Folder", "Gates"),
	make_inst("Folder", "Cave"),
	make_inst("Folder", "Platforms", { make_inst("Folder", "NightPlatforms") }),
	make_inst("Folder", "Shops"),
	make_inst("Folder", "Decorations"),
	make_inst("Folder", "FieldDecos"),
	make_inst("Folder", "Collectibles"),
	make_inst("Folder", "Balloons", { make_inst("Folder", "FieldBalloons") }),
	make_inst("Folder", "Happenings", { make_inst("Folder", "Puffshrooms") }),
	make_inst("NumberValue", "ServerTime", {}, { Value = 1000 }),
}, { CurrentCamera = make_inst("Camera", "Cam"), Gravity = 196.2, GetServerTimeNow = function() return 1000 end })

local services = {
	VRService = { VREnabled = false },
	ReplicatedStorage = rs,
	ReplicatedFirst = make_inst("ReplicatedFirst", "ReplicatedFirst", { make_inst("BoolValue", "IsBeesmas", {}, { Value = false }) }),
	Players = make_inst("Players", "Players", {}, { LocalPlayer = lp, GetPlayers = function() return { lp } end, PlayerAdded = sig(), PlayerRemoving = sig() }),
	CoreGui = make_inst("CoreGui", "CoreGui"),
	RunService = make_inst("RunService", "RunService", {}, { Heartbeat = sig(), PreRender = sig(), RenderStepped = sig(), Set3dRenderingEnabled = function() end }),
	UserInputService = make_inst("UserInputService", "UserInputService", {}, { InputBegan = sig(), InputEnded = sig(), InputChanged = sig(), GetMouseLocation = function() return Vector2.new(0, 0) end }),
	TweenService = make_inst("TweenService", "TweenService", {}, { Create = function() return { Play = function() end, Cancel = function() end, Completed = sig() } end }),
	HttpService = make_inst("HttpService", "HttpService", {}, { JSONEncode = function() return "{}" end, JSONDecode = function() return {} end, GenerateGUID = function() return "1234" end }),
	TextService = make_inst("TextService", "TextService", {}, { GetTextSize = function() return Vector2.new(50, 20) end }),
	GuiService = make_inst("GuiService", "GuiService", {}, { ErrorMessageChanged = sig(), GetGuiInset = function() return Vector2.new(0, 0) end, GetErrorMessage = function() return "" end }),
	StarterGui = make_inst("StarterGui", "StarterGui", {}, { SetCore = function() end }),
	VirtualUser = make_inst("VirtualUser", "VirtualUser", {}, { ClickButton2 = function() end }),
	Lighting = make_inst("Lighting", "Lighting", {}, { ClockTime = 12 }),
	TeleportService = make_inst("TeleportService", "TeleportService"),
	CollectionService = make_inst("CollectionService", "CollectionService"),
	PathfindingService = make_inst("PathfindingService", "PathfindingService"),
	VirtualInputManager = make_inst("VirtualInputManager", "VirtualInputManager"),
}

game = {
	PlaceId = 1537690962,
	IsLoaded = function() return true end,
	GetFullName = function() return "game" end,
	GetService = function(_, s) return assert(services[s], "Missing service " .. s) end,
}

function require(m)
	if fake_mods[m] ~= nil then return fake_mods[m] end
	error("Unknown require: " .. tostring(m))
end
