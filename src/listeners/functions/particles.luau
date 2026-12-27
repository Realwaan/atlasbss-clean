const Types = require("@s/types")
const Manager = require("@s/core/manager")
const Listeners = require("@s/core/listeners")
const StateConfig = require("@s/core/config").State
const Player = require("@s/services").LocalPlayer

const State = require("@s/state")
const Context = State.Context

const Field = require("@s/movement/field")
const FieldNames = Field.FieldNames
const FindField = Field.Find

const StateHooks = require("@s/listeners/state")
const Hooks = StateHooks.List
const Items = StateHooks.Items

const EnabledTasks = Manager.EnabledTasks
const CancelTask1 = Manager.CancelTask1
const CancelTask2 = Manager.CancelTask2

const Showers = Items.Shower
const Bubbles = Items.Bubble
const CogSaws = Items.CogSaw
const Flames = Items.Flame

const CrabCoconuts = Items.CrabCoconut
const ComboCoconuts = Items.ComboCoconut
const Coconuts = Items.Coconut

const Precise = Items.Precise
const PreciseGroup = Items.PreciseGroup

const Fields = Items.Field
const PetalsIdMap = Items.PetalsIdMap
const server_time = workspace.ServerTime
const clock = os.clock

const Events = require("@s/remotes").Events
const conns = if type(getconnections) == "function" and Events and Events.LocalFX
	then getconnections(Events.LocalFX.OnClientEvent)
	else nil
const func = if type(conns) == "table" and conns[1] then conns[1].Function else nil
const flame_id_to_pos: { [any]: Vector3? } = {}
local original: (...unknown) -> ...unknown

const petal_collected_ev = (Events :: any).PetalCollected
if petal_collected_ev and petal_collected_ev.OnClientEvent then
	Listeners.Add(
		"petal_collected",
		petal_collected_ev.OnClientEvent:Connect(function(petal_id: number)
			if petal_id == nil or not PetalsIdMap then
				return
			end
			const ref = PetalsIdMap[petal_id]
			if ref then
				PetalsIdMap[petal_id] = nil
				ref.Bucket[ref.Key] = nil
			end
		end)
	)
end

const FAST_IGNORED: { read [string]: boolean? } = {
	AquaWave = true,
	BeamShot = true,
	BubbleBloatCollect = true,
	CCRocket = true,
	CCRocketCrosshairs = true,
	CCRocketCrosshairsOld = true,
	DiamondDrain = true,
	EggShield = true,
	FallingCoal = true,
	FallingSnowflake = true,
	FieldRectPulses = true,
	GoldenRake = true,
	GummyStar = true,
	Gummyball = true,
	HoneyHammer = true,
	InspireStar = true,
	JellyBeanToss = true,
	KickableCoconut = true,
	KickedComboCoconut = true,
	MechsquitoShot = true,
	OrbExplode = true,
	PartyPopper = true,
	PetalShuriken = true,
	PopStar = true,
	PorcelainDipperAbility = true,
	RectPulse = true,
	RingPulse = true,
	ScorchingStar = true,
	SnowballThrow = true,
	SnowflakeBreeze = true,
	SpotlightBeam = true,
	StarShowerGuide = true,
	StickerTokenBeam = true,
	SweepArch = true,
	WaterRipple = true,
}
--FieldStar = true,
--IceCube = true,

const function is_hidden(name: string): boolean
	return StateConfig.hide_particles and not StateConfig.hide_particles_bl[name]
end

const function on_event(name: string, t: unknown): ...unknown
	if FAST_IGNORED[name] or (name == "StarSaw" and is_hidden("Star Saw")) then
		return
	end

	if name == "FallingStar" or name == "BeesmasLightsFallingStar" then
		const data = t :: Types.ShowerEventData

		if data.Target == Player and StateConfig.showers then
			const now = clock()
			Showers[data.Pos] = {
				Start = now,
				End = now + 2,
			}

			EnabledTasks.showers = true
			CancelTask2("showers")
		end

		if is_hidden("Showers") then
			return
		end
	elseif name == "PluckedPetal" then
		const data = t :: Types.PetalEventData

		if (StateConfig.petals or StateConfig.blooms or StateConfig.quest_petals) and data and data.GoalPos then
			const zone = if data.ZoneName and Fields[data.ZoneName] then data.ZoneName else FindField(data.GoalPos)
			if zone and FieldNames[zone] and Fields[zone] then
				const bucket = Fields[zone] :: Types.FieldBucket
				const now = clock()
				const dur = if type(data.Duration) == "number" and data.Duration > 0 then data.Duration else 2
				const key: any = if data.ID ~= nil then data.ID else data.GoalPos

				bucket.Petal[key] = {
					Pos = data.GoalPos,
					Start = now,
					End = now + dur,
					Duration = dur,
					ID = data.ID,
				}
				if data.ID ~= nil and PetalsIdMap then
					PetalsIdMap[data.ID] = {
						Bucket = bucket.Petal,
						Key = key,
					}
				end

				EnabledTasks.petals = true
				CancelTask2("petals")
			end
		end

		if is_hidden("Petals") then
			return
		end
	elseif name == "Bubble" then
		const data = t :: Types.BubbleEventData
		const action = data.Action or "Spawn"

		if action == "Pop" then
			Bubbles[data.ID] = nil
		elseif action == "TurnGold" then
			const existing = Bubbles[data.ID]
			if existing then
				existing.Gold = true
			end
		elseif
			action == "Spawn"
			and (StateConfig.bubbles or StateConfig.pop_star or StateConfig.face_bubbles or StateConfig.face_gbubbles)
		then
			const dur = if type((data :: any).Dur) == "number" and (data :: any).Dur > 0 then (data :: any).Dur else 4
			const radius = if type((data :: any).Radius) == "number" and (data :: any).Radius > 0
				then (data :: any).Radius
				else 8
			Bubbles[data.ID] = {
				Position = data.Pos,
				Gold = data.Gold,
				End = clock() + dur,
				Radius = radius,
			}

			EnabledTasks.bubbles = true
			CancelTask2("bubbles")
		end

		if is_hidden("Bubbles") then
			return
		end
	elseif name == "CogSawProjectile" then
		const data = t :: Types.CogSawEventData

		const cog_saw = {
			Start = data.Pos1,
			EndPos = data.Pos2,
			End = clock() + (data.EndTime - server_time.Value),
		}

		CogSaws[cog_saw] = true
		const t1 = State.Task1

		if State.Status == "farm" and t1 and t1.Name == "rbc" then
			Context.Cancelled2 = true
		end
		-- Keep the avoidance data even when the visual is hidden.
		if is_hidden("Cog Saw Projectiles") then return end
	elseif name == "FallingCoconut" then
		const data = t :: Types.CoconutEventData
		const radius = data.Radius

		if data.Target == Player or data.Combo then
			if radius == 20 then
				const now = clock()
				CrabCoconuts[data.Pos] = {
					Start = now,
					End = now + data.FallDuration,
				}

				if State.Status == "farm" then
					Context.Cancelled2 = true
				end
			elseif radius == 13 and data.Friendly then
				if data.Points and StateConfig.combo then
					ComboCoconuts[data.Pos] = {
						End = clock() + data.Dur,
						Points = data.Points,
					}

					EnabledTasks.combo = true
					CancelTask2("combo")
				elseif StateConfig.coconuts or StateConfig.convert_coconut_stand then
					const now = clock()
					Coconuts[data.Pos] = {
						Start = now,
						End = now + data.Dur,
					}

					EnabledTasks.coconuts = true
					CancelTask2("coconuts")
				end
			end
		end

		if radius ~= 20 and is_hidden(data.Combo and "Combo Coconuts" or "Coconuts") then
			return
		end
	elseif name == "PrecisionPopUp" then
		const data = t :: Types.TargetEventData

		if data.Player ~= Player or is_hidden("Precise Targets") then
			return
		end
	elseif name == "LocalTargetPracticeBeam" then
		const data = t :: Types.TargetEventData
		const action = data.Action

		if action == "Make" then
			if
				data.Player == Player
				and (
					StateConfig.precise
					or StateConfig.precise_mark
					or StateConfig.convert_precise_stand
					or StateConfig.xflame
				)
			then
				local pos = data.Pos
				local field = FindField(pos)

				if field then
					local id = data.ID
					PreciseGroup[id] = data.FEID

					Precise[id] = {
						Field = field,
						Position = pos,
						End = clock() + 2.5,
						Mark = data.Mark,
					}

					EnabledTasks.precise = true
					EnabledTasks.preciseavoid = true
					EnabledTasks.precisemaintain = true
					CancelTask2("preciseavoid")
				end
			end

			if data.Player ~= Player or is_hidden("Precise Targets") then
				return
			end
		elseif action == "Touch" then
			const target = Precise[data.ID]
			if target then
				target.Touched = true
			end

			if is_hidden("Precise Targets") then
				return
			end
		elseif action == "TurnPurple" and is_hidden("Precise Targets") then
			return
		end
	elseif name == "LocalFlames" then
		const data = t :: Types.FlameEventData
		const action = (data :: any).A
		const fid = (data :: any).FID

		if action == "D" then
			if fid ~= nil then
				const old_pos = flame_id_to_pos[fid]
				if old_pos then
					flame_id_to_pos[fid] = nil
					Flames[old_pos] = nil
				end
			end
		elseif (action == nil or action == "N") and data.PID == Player.UserId and type(data.T) == "number" and (StateConfig.flames or StateConfig.scorching or StateConfig.face_fires) then
			const id = data.P
			if id then
				const flame = Flames[id]
				const end_time = clock() + math.min(data.T, 12)
				if fid ~= nil then
					flame_id_to_pos[fid] = id
				end

				if not flame then
					Flames[id] = {
						Active = true,
						Position = id,

						Dark = data.D,
						End = end_time,
					}

					EnabledTasks.flames = true
					if StateConfig.scorching then
						EnabledTasks.xflame = true
						CancelTask2("xflame")
					end
					CancelTask2("flames")
				else
					flame.Active = true
					flame.Dark = data.D
					flame.End = end_time
				end
			end
		end

		if is_hidden("Flames") then
			return
		end
	elseif name == "PuffshroomSporeThrow" then
		if not StateConfig.puffs_enabled then
			return
		end
		const spore_data = t :: { Start: Vector3?, End: Vector3? }
		if spore_data and typeof(spore_data.Start) == "Vector3" and typeof(spore_data.End) == "Vector3" then
			const start_v = spore_data.Start
			const end_v = spore_data.End
			const dx, dy, dz = end_v.X - start_v.X, end_v.Y - start_v.Y, end_v.Z - start_v.Z
			const dist = math.sqrt(dx * dx + dy * dy + dz * dz)
			const flight_sec = math.pow(math.max(1, dist), 0.7) / 6 + 0.35
			Items.PuffshroomSpore[end_v] = {
				End = clock() + flight_sec + 4,
				Field = nil,
			}
			EnabledTasks.puffshrooms = true
			CancelTask1("puffshrooms")
		end
	elseif name == "MythicMeteor" then
		--todo meteors
		--[[ local meteor = {
			Position = instance.Pos,
			Size = Vector2.new(instance.Radius, 0),
		}

		items.meteor[meteor] = true
		task.delay(instance.FallDuration, function()
			if items then
				items.meteor[meteor] = nil
			end
		end) ]]
	elseif name == "Triangulate" then
		--todo triangulate
	end

	return original(name, t)
end

if func then
	original = hookfunction(func, newcclosure(on_event))
	Hooks[func] = true
end
return true
