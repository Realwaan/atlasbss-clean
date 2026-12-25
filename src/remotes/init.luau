const Types = require("@s/types")
const Services = require("@s/services")
const SecureCall = require("@s/remotes/secure_call")

const ReplicatedStorage = Services.ReplicatedStorage
const Activatables = ReplicatedStorage.Activatables

const Events = ReplicatedStorage.Events
const ClientCall = require(Events).ClientCall

const ClientStatCache = require(ReplicatedStorage.ClientStatCache)
const StatTools2 = require(ReplicatedStorage.StatTools)

const BuffTile = require(ReplicatedStorage.Gui.TileDisplay.BuffTile)
const ClientMonsterTools = require(ReplicatedStorage.ClientMonsterTools)
const LocalPlanters = require(ReplicatedStorage.LocalPlanters).CheckForNearbyHarvestablePlanters
const IsBeesmas = Services.ReplicatedFirst.IsBeesmas.Value

const CameraTools = require(ReplicatedStorage.CameraTools)
const LocalFlyingEntity = require(ReplicatedStorage.LocalFlyingEntity).new

const Quests = require(ReplicatedStorage.Quests)

const HealthIssues: { string } = {}

const function record_issue(msg: string)
	table.insert(HealthIssues, msg)
end

const function safe_upvalue(fn: any, idx: number, label: string): any
	if type(fn) ~= "function" or type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
		record_issue(`{label}: upvalue source unavailable`)
		return {}
	end
	const ok, val = pcall(debug.getupvalue, fn, idx)
	if ok and type(val) == "table" then
		return val
	end
	record_issue(`{label}: upvalue #{idx} missing or shifted (game update?)`)
	return {}
end

const activatables_fns = {
	Hives = require(Activatables.Hives),
	NPCs = require(Activatables.NPCs),
	Shops = require(Activatables.Shops),
	Toys = require(Activatables.Toys),
}

const Button: Types.ButtonFn = function(kind: string, text: boolean?, ...: unknown): ...unknown
	const action = if text then "ButtonText" else "ButtonEffect"
	return SecureCall(activatables_fns[kind][action], Activatables, ...)
end :: any

const function Cache(): Types.ClientStatCache
	const ok, val = pcall(debug.getupvalue, ClientStatCache.Get, 1)
	if ok and type(val) == "table" then
		return val
	end
	return SecureCall(ClientStatCache.Get, ReplicatedStorage.ClientStatCache, ClientStatCache)
end

const StatTools: Types.StatTools = setmetatable({}, {
	__index = function(_, name: string)
		return function(data: Types.ClientStatCache?, ...: unknown): ...unknown
			const fn = (StatTools2 :: any)[name]
			return SecureCall(fn, ReplicatedStorage.ClientStatCache, data or Cache(), ...)
		end
	end,
}) :: any

const Event: Types.Events = setmetatable({}, {
	__index = function(_, name: string)
		return function(...: unknown): ...unknown
			return SecureCall(ClientCall, ReplicatedStorage.ClientStatTools, name, ...)
		end
	end,
}) :: any

local buffs_cache: { [string]: any }? = nil
local buffs_permanent_cache: { [string]: any }? = nil

const function resolve_buff_tables(): ({ [string]: any }?, { [string]: any }?)
	if not buffs_cache then
		const ok1, u1 = pcall(debug.getupvalue, BuffTile.GetBuffTile, 1)
		if ok1 and type(u1) == "table" and type(u1.TilesByTag) == "table" then
			buffs_cache = u1.TilesByTag
		end
	end
	if not buffs_permanent_cache then
		const ok2, u2 = pcall(debug.getupvalue, BuffTile.GetBuffTile, 2)
		if ok2 and type(u2) == "table" and type(u2.TilesByTag) == "table" then
			buffs_permanent_cache = u2.TilesByTag
		end
	end
	return buffs_cache, buffs_permanent_cache
end

const function GetBuffTile(name: string, permanent: boolean?): Types.BuffTile?
	const regular, perm = resolve_buff_tables()
	if permanent then
		if perm and perm[name] then
			return perm[name]
		end
	elseif regular and regular[name] then
		return regular[name]
	end
	-- Public API fallback if upvalue indices shift in a future BSS update
	if type(BuffTile.GetBuffTile) == "function" then
		const ok, tile = pcall(BuffTile.GetBuffTile, name)
		if ok and tile then
			return tile
		end
	end
	return nil
end

const function GetBuffInfo(name: string, permanent: boolean?): (number?, number?)
	const tile = GetBuffTile(name, permanent)
	if tile then
		return tile.TimerStart, tile.Combo
	end
	return nil, nil
end

const function IsPlayerFrozen(): boolean
	return CameraTools.PlayerFrozen
end

const function GetMobCooldown(mob: string): number?
	const ok, cooldown = pcall(
		SecureCall,
		ClientMonsterTools.GetSpawnerCooldown,
		ReplicatedStorage.ClientScripts.Listeners.MonsterListener,
		mob
	)

	if not ok or type(cooldown) ~= "number" then
		return nil
	end

	const last = Cache().MonsterTimes[mob]
	if type(last) ~= "number" then
		return 0
	end

	const remaining = cooldown - (workspace:GetServerTimeNow() - last)
	return if remaining > 0 then remaining else 0
end

const function IsMobReady(mob: string): boolean
	const remaining = GetMobCooldown(mob)
	return remaining ~= nil and remaining <= 0
end

const function QuestProgress(
	tasks: index<Types.Quest, "Tasks">,
	data: Types.ClientStatCache,
	start_values: { number },
	name: string
): { [number]: { number } }
	return SecureCall(
		Quests.GetProgression,
		ReplicatedStorage.Quests,
		Quests.GetProgression,
		tasks,
		data,
		start_values,
		name
	)
end

const function CreateLocalFlyingEntity(
	id: number,
	pos: Vector3?,
	facing: Vector3?,
	data: Types.EntityData
): Types.Entity
	return SecureCall(LocalFlyingEntity, ReplicatedStorage.LocalFlyingEntity, id, pos, facing, data)
end

const function IsHiveViewActive(): boolean
	if not ReplicatedStorage or type(ReplicatedStorage.FindFirstChild) ~= "function" then
		return false
	end
	const ok, found = pcall(ReplicatedStorage.FindFirstChild, ReplicatedStorage, "HiveView")
	return ok and found ~= nil
end

const EXPECTED_FOLDERS = { "FlowerZones", "Toys", "MonsterSpawners", "Honeycombs" }
const EXPECTED_TOYS = { "Wealth Clock", "Sprout Summoner", "Field Booster" }
const EXPECTED_SPAWNERS = { "Commando Chick", "CoconutCrab", "TunnelBear", "King Beetle Cave", "StumpSnail" }

const function CheckCompatibility(): { string }
	const issues: { string } = table.clone(HealthIssues)

	const regular, perm = resolve_buff_tables()
	if not regular and not perm then
		table.insert(issues, "BuffTile.GetBuffTile upvalues not yet mounted (using public fallback)")
	end

	for _, folder_name in EXPECTED_FOLDERS do
		if not workspace:FindFirstChild(folder_name) then
			table.insert(issues, `workspace.{folder_name} not found (game layout changed?)`)
		end
	end

	const toys_folder = workspace:FindFirstChild("Toys")
	if toys_folder then
		for _, toy_name in EXPECTED_TOYS do
			if not toys_folder:FindFirstChild(toy_name) then
				table.insert(issues, `workspace.Toys['{toy_name}'] missing (toy renamed?)`)
			end
		end
	end

	const spawners = workspace:FindFirstChild("MonsterSpawners")
	if spawners then
		for _, mob_name in EXPECTED_SPAWNERS do
			if not spawners:FindFirstChild(mob_name) then
				table.insert(issues, `workspace.MonsterSpawners['{mob_name}'] missing (spawner renamed?)`)
			end
		end
	end

	return issues
end

return {
	SecureCall = SecureCall,
	IsBeesmas = IsBeesmas,
	Events = Events,

	Button = Button,
	Cache = Cache,
	StatTools = StatTools,
	Event = Event,

	GetBuffInfo = GetBuffInfo,
	GetBuffTile = GetBuffTile,

	IsPlayerFrozen = IsPlayerFrozen,
	GetMobCooldown = GetMobCooldown,
	IsMobReady = IsMobReady,

	HealthIssues = HealthIssues,
	CheckCompatibility = CheckCompatibility,
	IsHiveViewActive = IsHiveViewActive,

	--for rbc mobs
	LocalAnimation = ReplicatedStorage.LocalAnimation,
	CreateLocalFlyingEntity = CreateLocalFlyingEntity,
	FlyingEntitiesByID = safe_upvalue(LocalFlyingEntity, 1, "LocalFlyingEntity.new"),

	--for planters upvalue
	LocalPlanters = LocalPlanters,

	--for autodig
	ClickManager = ReplicatedStorage.ClickManager,
	LocalCollect = require(ReplicatedStorage.Collectors.LocalCollect),

	--for .PlayerFrozen and .DisablePlayerMovement()
	CameraTools = require(ReplicatedStorage.CameraTools),

	--for getting scene upvalue
	CameraCutScenes = require(ReplicatedStorage.CameraTools.CameraCutScenes).ZoomDisplay,

	--for getting game upvalue
	MemoryMatchManager = require(ReplicatedStorage.MemoryMatchManager).SetActiveGame,
	MemoryMatchGameTypes = require(ReplicatedStorage.MemoryMatchGameTypes),

	--for stickers
	StickerTypes = safe_upvalue(require(ReplicatedStorage.Stickers.StickerTypes).GetTypes, 1, "StickerTypes.GetTypes") :: Types.Stickers,

	--for quests
	Collectors = safe_upvalue(require(ReplicatedStorage.Collectors).SyncStats, 1, "Collectors.SyncStats") :: Types.Collectors,
	NPCData = safe_upvalue(require(ReplicatedStorage.NPCs).Get, 1, "NPCs.Get") :: Types.Npcs,
	QuestData = safe_upvalue(Quests.Get, 1, "Quests.Get") :: Types.Quests,
	QuestProgress = QuestProgress,
}
