return {
	{
		Version = "v1.18.0 (Atlas Clean — Balloon Timing and Token Contact)",
		Changes = {
			"Due hive balloons take priority over instant items and farm buffs. Hive trips recheck ownership, height, distance and cancellation.",
			"WalkSpeed brakes during token contact and recenters after drift. Tween follows token height on slopes. The default hold remains 500 ms.",
			"Protected profile renames and private setting updates. Added particle controls, nearby combo detours and Auto Toys dependency hints.",
			"Checked shrine eligibility and quest quantities, material overrides, mature quest and reward planters, precise groups and flame paths.",
			"Switch directly between amulet, beequip and RBC filter modes. Item quest reminders show progress in Console. Homepage is marked inactive.",
		},
	},
	{
		Version = "v1.17.5 (Atlas Clean — Extended Token Hold Dwell)",
		Changes = {
			"Raised token_hold_ms default 300 -> 500 ms and max 1000 -> 2000 ms across Settings -> Movement, movement/init.luau (Tween HoldAt & WalkSpeed hold), and duped/{19,20,22}.luau (still exits immediately on Collect/Destroy)",
		},
	},
	{
		Version = "v1.17.4 (Atlas Clean — Hive Balloon Convert nearHive & TimerDur Fix)",
		Changes = {
			"Fixed 1.convert.luau calling GlideTo when tween_enabled=true and tween_farm=false (GlideTo silently returned false, leaving player 10-12 studs from hive outside BSS's 10-stud nearHive radius); now falls back to WalkTo(..., 4) whenever still >8 XZ studs from Platform",
			"Fixed 1.convert.luau Balloon Blessing check to read real GetBuffTile('Balloon Blessing').TimerDur (fallback 3600) instead of hardcoded 3600",
			"Added dist/phase/hb context to 'Failed to press convert button' Console error for immediate live diagnosis",
		},
	},
	{
		Version = "v1.17.3 (Atlas Clean — Configurable Token Hold Dwell)",
		Changes = {
			"Added Settings -> Movement slider 'Token Hold Dwell (ms)' (token_hold_ms, 50-1000 ms, default 300 ms) replacing hardcoded 180 ms Tween / 100-180 ms WalkSpeed / 100 ms duped-token hold timeouts",
			"FarmParticle HoldAt (Tween) and WalkSpeed hold loop both wait up to token_hold_ms for server CollectibleEvent('Collect')/Destroy confirmation and exit immediately once confirmed (zero wasted wait on fast ping)",
			"Wired token_hold_ms across duped/{19.dupedsmiley,20.dupedbear,22.dupedtokens}.luau",
		},
	},
	{
		Version = "v1.17.2 (Atlas Clean — Full-Codebase Audit Wave 3: Clocks, Planters, Movement & UI Hardening)",
		Changes = {
			"Normalized os.time() -> workspace:GetServerTimeNow() across movement/init.luau, 13.xflame, 15.preciseavoid, 16.precisemaintain, 9.combo, 26.clouds, and 25.prioritytoken",
			"Fixed 22.planters.luau (FieldDeg instead of nonexistent PlanterDegradation, defaulted planters_method comparison, FieldNames gate on Manual/Cycles plans); guarded materials.luau PlayerActiveTimes & pcall before timestamp update",
			"Hardened movement & scheduler: jump.luau NaN .Unit guard; walk.luau MoveTowardFor timeout returns false & Health<=0; manager.luau badges/sprouts interrupt categories; tasks/init.luau Cancelled guard on EXCLUSIVE_FARM_TASKS fallback; core/tasks.luau Notify guard; field.luau patterns.Reset() on field switch",
			"Hardened farm/particles/telemetry: 11.sprinklers follow_sprinkler_only guard; 18.precise Avoid filter & mark bucket on stand; 33.leaves Parent guard & 3s deadline; events/particles initial scan & 0.5s WarningDisk clear; marks Destroy event; duped math.max(0,...); 22.dupedtokens skip instead of orphan; 26.clouds/28.fuzzbombs Plane.Parent guard; 9.combo CheckRange + soonest End; token_telemetry prune_active Expired+=1",
			"Hardened UI/settings/WS/webhook: non-destructive hide_decorations via LocalTransparencyModifier + LosFilter.Reset() (removed permanent route_rules latch); ApplyInitial/RestoreVisuals sync hide_balloons & hide_decorations; removed dup OnChange('hide_blooms') & re-enables guiding; websocket generation guard + SendFollowState(); webhook ResetStats()",
		},
	},
	{
		Version = "v1.17.1 (Atlas Clean — Full-Codebase Audit Wave 2: BSS Remotes, Schemas & Modals)",
		Changes = {
			"Fixed stickers.luau: StickerPrinterActivate now sends pool display name ('Basic Egg'); TryDiscardStickers snapshots Book and skips IsPlaced() hive stickers; TryNectarCondenser checks < 10 vial cap",
			"Fixed rbc.luau & 12.rbc.luau: Drives purchased via Category='Bundle' ('Robo Bear <Color> Drive'); RoboPass routed to Free Robo Pass Dispenser toy with last_pass_buy set after Move(); updated COG_UPGRADES (RAM/Fission/Stack Overflow, removed Outsource); Cogs check before bee reroll; ApplyRoundBoosts checks inventory & Cloud Boost; rbc_quit_at_round transitions to Phase='End' before claiming",
			"Fixed 24.star_amulet.luau reading write-only OnClientInvoke (now uses guarded getcallbackvalue); fixed 27.badges.luau BSS GetSetData keys (NextTier/LastTier/GoalAmount/CurrentAmount) & replaced Ticket with Hive Combo",
			"Fixed beequips.luau Dapper Bundle 1..max_slot iteration, Packs[1].Type/DisplayName/CycleLimit, and duplicate quality overlay; fixed hive.luau Energy/AbilityRate mul mutations, Context.Cancelled on buy, GetBondToLevel bond_mul & 100-Treat buy chunk; fixed amulets.luau BeeAttack/BeeAttackMultiplier, BaseConversionRate='Convert Amount' & PollenConversion Params",
			"Fixed quests.luau & 20.quests.luau type guards, Level task, Craft remaining count + recipe fallback, Tunnel Bear routing, NPC name normalization, and claim loop continue; guarded 13.sprouts.luau fresh-account tables; wired quest_puffs/quest_ants boot+OnChange; fixed memory_match/stickers/changelogs/duped_tokens modals & config.luau LoadSecrets() before ImportJSON()",
		},
	},
	{
		Version = "v1.17.0 (Atlas Clean — Full-Codebase Audit Wave 1: Critical Dead Features & Crashes)",
		Changes = {
			"Fixed movement/face.luau ShiftLock() always returning false (unblocks Diamond1/2/3 path handlers); guarded getconnections(...)[1].Function in monsters, tokens, particles, blooms, duped, and marks with lazy retry inside toggle functions",
			"Fixed rbc_mobs.luau matching Mechsquito before Mega Mechsquito; fixed secure_call.luau restoring only replaced upvalues via pairs(snapshot) (preserves mutated non-script upvalues & nil holes); fixed FarmParticle expiry clearing entry.Bucket1[id] alongside Bucket2",
			"Fixed token_telemetry.luau AttemptedConfirmed (excludes passive/Token Link Collects from AttemptedConfirmed/Attempted ratio) and updated Diagnostics Probe #14",
			"Fixed Red/Duped/Passives/Menus: 2.menus.luau De Morgan cancel/Present guard; enabled interrupt task for Scorching/Pop/Gummy Star + xflame/xflamelineup/precisemaintain wiring; 20.dupedbear.luau data.Icon lookup; 19.dupedsmiley.luau smiley_* keys, scorching condition & single-count marks; 30.flames.luau Flame Heat remaining duration + particles.luau LocalFlames A='N'/'D' & FID map; guarded Dark Heat nil TimerDur & WTs folder; invalidated stale current_aphid across field switch; removed dead combococonutfield CancelTask1 branch",
			"Fixed fallback/cancel return semantics across 15.preciseavoid, 14.xflamelineup, 19.dupedsmiley, 20.dupedbear, 22.dupedtokens, 23.coconuts, 13.xflame, 18.precise, and falling/farm stuck exit",
		},
	},
	{
		Version = "v1.16.1 (Atlas Clean — Blue Hive & Balloon Convert Root-Cause Pack)",
		Changes = {
			"Fixed 1.convert.luau: decoupled convert_balloon from StateConfig.balloons; fixed inverted should_convert_balloon_with_bag() (now checks Bubble Bloat MaxDur=9000 via TimerStart/TimerDur w/ GUI fallback); ignored empty { Pollen = 0 } HiveBalloon stubs; preserved balloon_session loop until balloon empties; targeted Platform.Position (<=8 XZ studs for BSS nearHive); guarded whirligig/reset when already at hive & Cancelled2 on exit wait",
			"Fixed dead Farm Under Balloons / Marks overlap: added OnChange('balloons') & sync_overlap_task() in ui_config_actions/2.farming.luau, added full startup hook sync in tasks/tabs/2.farming.luau (Balloons, Face, Marks, Blooms, Duped, Alerts, Passives, overlap), added existing FieldBalloons scan + hide_balloons toggle in balloons.luau/9.settings.luau, and guarded despawned Balloon.Body in 31.overlap.luau",
			"Fixed face.luau inverted comparator (was facing FARTHEST bubble/balloon/bloom/flame instead of NEAREST), guarded despawned Balloon.Body, and throttled ShiftLock retries",
			"Fixed LocalFX/Bubble handling in particles.luau (Action=nil defaults to Spawn, handles TurnGold, tracks Dur/Radius), pruned expired ghost bubbles in hooks.luau & 29.bubbles.luau (dynamic pop range 4..6.5), and switched equipment.luau to per-item backoff + array/dict ownership",
		},
	},
	{
		Version = "v1.16.0 (Atlas Clean — Boss Fights & Bee-DPS-Range Mob Avoid Overhaul)",
		Changes = {
			"Added shared src/features/combat_kite.luau sized directly from BSS MonsterTypes (AttackRadius, WalkSpeed, LungePower) with real zone.Size bounds, hazard dodge, lunge evade, Bee-DPS-range orbit tether, and shared smooth Tween/WalkSpeed StepMove",
			"Fixed avoid-mobs ('waiting for bees to follow'): 8.mobs.luau uses per-mob AvoidR instead of flat 22; 34.flower.luau orbits inside [SafeStandoff, BeeMaxRange] with live proximity abort between waypoints; mesh_cache.luau hysteresis raised 1.5 -> 3.2 studs; 4.mondo.luau 40 -> 24; 5.snail.luau 25 -> 22 + keeps Convert unblocked",
			"Upgraded Coconut Crab (DangerDist=30 / SafeStandoff=32 outside AtkR=25, real Coconut Field bounds, Natro 24s wave center-pull), Mondo Chick & Snowbear (4s tight reactive loops with real field bounds + FindBattleToken, zero per-tick Move churn), Bug Run (live mob tracking + Tween/WalkSpeed parity + SafeStandoff outside AtkR=10..14), and Robo Party (11-stud orbit)",
			"Upgraded Vicious Bee (dodges Items.Avoid impale spikes, Tween/WalkSpeed parity) & fixed Windy Bee bug where kills incremented consecutive_defeats (now resets to 0 on kill, increments only on timeout/death)",
		},
	},
	{
		Version = "v1.15.1 (Atlas Clean — v1.15.0 Bugfix Pack)",
		Changes = {
			"Wired real State.Sprinkler centroid in 11.sprinklers.luau (and cleared on field switch in movement/field.luau) so gather_pattern anchors on your placed sprinkler instead of always falling back to field center",
			"Fixed 25.prioritytoken.luau buff-order suppression: replaced arbitrary pairs() nearest_time skip with order-independent buff urgency boost in TokenScorer",
			"Threaded persistent mondo_yaw & snowbear_yaw in 18.combat.luau for smooth v1.14.0 yaw turning, and fixed FindBattleToken to query Items.Field[\"None\"] with X/Y/Z bounds for King Beetle Cave and White Tunnel (skipped during wall-slip)",
			"Updated 34.flower.luau so active gather_pattern routes to the closest safe mesh node even when context.Avoid is active",
		},
	},
	{
		Version = "v1.15.0 (Atlas Clean — Natro/Revolution Upgrade: A* Recovery, Token Chain AI, Boss Overhaul & Gather Patterns)",
		Changes = {
			"1. No-reset A* path recovery: ephemeral 60s edge failure penalties (+18s in search.luau, route_rules.luau), always-on node IDs, escalating sidestep -> back-out+jump escape, and relaxed +4Y LOS retry before resetting character on nil path",
			"2. Token Chain AI (utils/token_scorer.luau + token_profile Auto/Blue/Red/White): reachability gate (skips tokens where eta + 0.25s > remaining), hive-color buff weights, urgency multipliers, and 2-step 18-stud neighbor cluster scoring wired across 24.tokenlink, 25.prioritytoken, and 32.token",
			"3. Boss Combat Overhaul (18.combat.luau): Coconut Crab falling-coconut & body dodge + 15m cap/30m retry; Mondo Chick 4 modes (Kill/Tag/Buff/Guid) + live body evade; Snowbear reactive kite + battle tokens; King Beetle Amulet-first loot check; Stump Snail max session timer (snail_max_mins); dynamic nearest-spawner Bug Run",
			"4. Deterministic Idle Gather Patterns (movement/patterns.luau + gather_pattern Random/CornerXSnake/Diamonds/Figure8/Stationary): anchored to State.Sprinkler/field center and clamped strictly inside field bounds (zero OCR/vision cost)",
		},
	},
	{
		Version = "v1.14.3 (Atlas Clean — Swept-Touch Telemetry, Contact Fix & Smooth Tween Camera)",
		Changes = {
			"Added bounded O(1) utils/token_telemetry.luau tracking WalkSpeed vs Tween independently: unique ID dedupe, 3D swept-segment contact check (<5.0 stud BSS sphere), strict CollectibleEvent('Collect')-only confirmation (0% false client reports), late-confirm migration, explicit Destroy / silent End expiry, GhostTouches (swept & uncollected), DupEvents, and read-only Totals.Collectibles delta",
			"Fixed insufficient token contact without slowing down: full 100% WalkSpeed outside 4.5 studs, fast 3.0..4.5-stud entry trim (floor 55 studs/s), tighter 3.0 XZ / 4.2 3D core-sphere arrival gate, ping-aware dwell (Player:GetNetworkPing(), clamped 0.10–0.18s), 0.35s soft-backoff retry (drops token only after 2 misses or End expiry so in-flight Collects never get abandoned), and expiry-aware boost (<=2.5s left within 45 studs) in 24/25/32 token scanners",
			"Included Smooth Tween Camera setting (camera_comfort / camera_turn_rate) for gentler third-person turns during Tween travel",
			"Note: BSS server validation (CollectiblesServer.RegisterCollect) and privateUpdate() are server-only and cannot be changed client-side; telemetry audits client-observable pickup events",
			"Wired telemetry into listeners/functions/tokens.luau, movement/init.luau (FarmParticle), 24/25/32 token expiry pruning, and Diagnostics Probe #14 (Run BSS Self-Test / Copy Diagnostics Report)",
		},
	},
	{
		Version = "v1.14.2 (Atlas Clean — Fix Quest Path Loop-Back Around Field Obstacles)",
		Changes = {
			"Added FieldDecos, Toys, NPCs, and standalone Decorations BaseParts to LosFilter so pathfinding stops snapping across or collinear-merging straight through giant mushrooms/field obstacles (e.g. Mushroom Field -> Red Cannon -> Mountain Top Field)",
			"Changed Pathfind retries (attempt >= 1) to walk raw unsmoothed waypoints (instead of re-entering the same merged shortcut), added an alternating perpendicular 7-stud un-wedge step when stuck near the same spot, tightened attempt-0 merge cap (26..48 studs), and added a 0.35s backoff on exhausted retries",
			"Hardened cannon.luau (duration=0 landings such as Mountain Top Field) to wait for touchdown and verify landing within 30 studs instead of falsely reporting success",
		},
	},
	{
		Version = "v1.14.1 (Atlas Clean — High-Throughput WalkSpeed Token Collection)",
		Changes = {
			"Fixed over-braking & slow token expiry from v1.14.0: WalkSpeed <= 65 runs at full 100% speed; above 65 WS only trims in the final 3..6 studs with a 58 studs/s floor (instead of crawling at 20 studs/s over 14 studs)",
			"Widened WalkSpeed pickup gate to 3.5 XZ / 4.6 3D (still strictly inside BSS <5.0 sphere), cut confirm hold from 0.25s to 0.08s, recenter only if drifted past 3.5 XZ, and removed post-token dead-stop Move(0,0,0) so momentum chains seamlessly between tokens",
			"Purged expired ghost tokens (TokensIdMap.End <= os.clock()) in FarmParticle and token scanners (24.tokenlink / 25.prioritytoken / 32.token) so the bot never wastes time walking to expired tokens",
			"Applied matching fast high-WS trim (3..6 studs, 58 studs/s floor) to falling/farm.luau and duped/{19,20,22} (3.0-stud arrival, 0.10s hold)",
		},
	},
	{
		Version = "v1.14.0 (Atlas Clean — Smooth Tween Turning & Accurate WalkSpeed Tokens)",
		Changes = {
			"Added exponential shortest-arc body yaw turning (WrapAngle / LookYaw / StepYaw, TURN_RATE=10 rad/s) & display-locked PreRender cadence in movement/tween.luau so gliding, long-range TweenTo (native quaternion slerp), and boss stepping turn smoothly instead of sliding sideways/backwards",
			"Added continuous heading/velocity blending across consecutive GlideTo token hops (STEER_RATE=14, tightening to 100% inside 6 studs so tokens never get orbited) and preserved HoldAt arrival yaw",
			"Added ShiftLock & BodyGyro arbitration (ShouldAutoRotate) so face_bubbles/face_blooms/face_fires and manual ShiftLock never fight auto-rotation",
			"Wired shared smooth yaw + WaitVisualStep into 18.combat.luau (King Beetle diamond & Tunnel Bear kite)",
			"Fixed missed tokens on high Custom WalkSpeed: proportional Humanoid:Move deceleration inside brake distance, tight 2.5 XZ / 4.2 3D arrival gate, 0.25s server-confirm hold with momentum recentering (never deletes bucket[id] prematurely or detours to 34.flower), live re-steered arrival on duped tokens (19/20/22), and uninflated catch radius + hold recentering in falling/farm.luau",
		},
	},
	{
		Version = "v1.13.9 (Atlas Clean — Fix Follow Player)",
		Changes = {
			"Fixed empty Follow Player dropdown in ui_schema/2.farming.luau: added live Values callback listing sorted server players (excluding LocalPlayer)",
			"Fixed dead follow task activation in 30.follow.luau, ui_config_actions/2.farming.luau, and tasks/tabs/2.farming.luau: Manager.EnabledTasks.follow was never set anywhere when selecting a player or loading a saved config",
			"Fixed player lookup & stale state in 30.follow.luau: resolves via Players:FindFirstChild / DisplayName (with workspace fallback), clears stale Field/Following when switching target or setting 'None' or when the target leaves, safely checks follow_fields_bl, and cancels setfield immediately on selection",
		},
	},
	{
		Version = "v1.13.8 (Atlas Clean — Reactive Tunnel Bear Kite & Safe-Speed King Beetle Dodge)",
		Changes = {
			"Fixed Tunnel Bear combat in 18.combat.luau: enters safely at west drop-in (284, 6, -46) instead of walking straight into Tunnel Bear at (507, 5, -45), probes east only until Tunnel Bear spawns, kites live on every frame at a 34-stud standoff (19 studs outside AttackRadius=15) for up to 145s, and performs a wall-hug + jump slip-past bypass when cornered near either end",
			"Upgraded King Beetle combat to frame-by-frame reactive avoidance: immediately detects King Beetle within 24 studs mid-leg and blends away-push (75%) + diamond tangent (25%) inside cave bounds (X=134..225, Z=162..227) instead of waiting for the next corner",
			"Capped combat boss tween speed to 36 studs/s (BOSS_MAX_TWEEN_SPEED) with upright velocity-zeroed stepping so bees keep attack lock and bosses can never lunge through high-speed straight-line tweens (CanCollide stays enabled in caves/tunnel to prevent wall clipping)",
		},
	},
	{
		Version = "v1.13.7 (Atlas Clean — Continuous Flat In-Field Glide)",
		Changes = {
			"Added GlideTo + ReleaseGlide in movement/tween.luau: replaces start-stop TweenService:Create + per-token noclip toggling with continuous Heartbeat CFrame gliding at constant speed, upright yaw lock, zero object churn, and cached noclip with 0.35s idle auto-restore (also released immediately on disable/RestoreVisuals)",
			"Locked in-field glide height flat to FieldPosition.Y + 3.0 across normal field tokens (ResolveTweenY & resolve_glide_y only dip if a token sits >3.5 studs below field plane) and removed vertical mid-hold dipping during token confirm dwell (0.18s max, instant exit on server Collect)",
			"Switched all in-field tween callers (FarmParticle with live dynamic_target tracking for clouds/fuzzbombs, falling/farm.luau, duped/{19,20,22}, 21.petals.luau, 25.toys.luau, 1.convert.luau) to GlideTo while keeping TweenTo for long-range travel",
		},
	},
	{
		Version = "v1.13.6 (Atlas Clean — Boss Loot Collection & King Beetle Diamond Pattern)",
		Changes = {
			"Added shared BossLoot.Sweep (features/boss_loot.luau): waits for BSS server loot waves (Condensed/Line/FieldScatter), matches 3D <5-stud pickup height, uses TweenTo+HoldAt or precise WalkTo+confirm dwell, skips unreachable tokens after 2 attempts so one stuck token never blocks the pile, and enforces cave bounds",
			"Wired BossLoot.Sweep across every boss & bug: King Beetle (cave-bounded X=124..235 Z=151..237 so Blue Flower/Clover tokens are never chased through walls), Tunnel Bear (85-stud Line sweep), Coconut Crab (65-stud FieldScatter), Mondo Chick (active sweep + returning 'farm' so SetField/Quests never drag player off Mountain Top), Vicious Bee, Windy Bee, Snowbear, Robo Party, and Bug Run",
			"Fixed King Beetle arena coordinates from wall-clipped (187, 4, 140) to verified cave center (180, 4, 194) from navmesh nodes 199..278 (X=121..238, Z=149..240, Y=2) and replaced random/wall-bouncing circle path with deterministic 4-vertex counter-clockwise diamond pattern (15-21 studs wall clearance, >=23.5 studs center clearance vs AttackRadius=17, momentum turning via next_target, boss-clearance reversal with 1s hysteresis)",
		},
	},
	{
		Version = "v1.13.5 (Atlas Clean — Accurate Petal & Bloom Collection)",
		Changes = {
			"Fixed critical Blooms schema bug in listeners/functions/blooms.luau: BSS PoppablePlant_Spawn sends `data.Pos` (not `data.Position`), plus hooked `PoppablePlant_InitPlants` and seeded existing `workspace.Happenings.PoppablePlants` models",
			"Fixed Blooms hook activation in ui_config_actions/{2.farming,9.settings}.luau: turning on Farm Blooms, Farm Near Blooms, Face Blooms, or Hide Blooms (and saved-config startup) now properly activates the PoppablePlant hooks",
			"Rebuilt falling Petal collection (listeners/functions/particles.luau + 21.petals.luau): tracks exact `{ Pos, Start, End, Duration, ID }`, listens to BSS `Events.PetalCollected` for instant collection confirmation, schedules by soonest catchable landing time instead of deleting petals 25 studs in the air, holds dead-center on `GoalPos` until caught/landed, and chains petal-to-petal cleanly",
			"Improved 27.blooms.luau: live `PoppablePlants` fallback, dead-model cleanup, tightened anchor range (`16` studs) and auto-approach when outside range so pollen collection reliably pops Blooms",
		},
	},
	{
		Version = "v1.13.4 (Atlas Clean — Accurate Tween Token Collection)",
		Changes = {
			"Fixed TweenTo (movement/tween.luau): tight in-field skip (0.75 vs 4 studs) & arrival (2.5 vs 12 studs) radii, upright yaw-preserving CFrame (no rotation snapping), Stepped noclip/zero-velocity enforcement against Humanoid collision reset, exact post-tween CFrame pin, early should_abort cancellation, and HoldAt dwell helper",
			"Fixed FarmParticle (movement/init.luau): matches BSS's exact 3D <5-stud server Collectible sphere (resolve_tween_y prevents floor clipping & hovering), confirms server CollectibleEvent('Collect'/'Destroy') via HoldAt (up to 0.28s, exits immediately on collect) instead of deleting tokens locally and bolting away, and returns false on tracked token pickup so run_fallback() chains token-to-token without detouring to random 34.flower spots",
			"Added CollectibleEvent 'Destroy' cleanup in listeners/functions/tokens.luau so expired tokens never linger as ghost tween targets",
			"Wired in-field tween_farm accuracy into falling showers/coconuts (falling/farm.luau), duped tokens/bear/smiley, toy loot sweeps (25.toys.luau), and Festive Gift pickup (1.convert.luau)",
		},
	},
	{
		Version = "v1.13.3 (Atlas Clean — Fix Quest / SetField Ping-Pong Scheduler Bug)",
		Changes = {
			"Fixed critical scheduler bug in tasks/init.luau: previously when 20.quests (or combat/planters/toys/badges/follow) returned 'farm', the main Queue loop continued straight into 39.setfield and overwrote State.FieldName back to the default field on every single tick, causing infinite ping-pong",
			"Added Context.FarmClaimed deferred farm-turn ownership in tasks/init.luau (rbc/puffshrooms/guiding break immediately; quests/combat/planters/toys/badges/follow claim the single farming turn while still letting discrete Planters/Toys/Hive/Progression maintenance run unstarved before farming the winning field)",
			"Fixed 25.toys.luau boost_field returning true on the second tick (which previously let 39.setfield kick the character out of a boosted/Winds field)",
		},
	},
	{
		Version = "v1.13.2 (Atlas Clean — Gummy Bear / Glue Dispenser Lair Entry Fix)",
		Changes = {
			"Fixed MoveToGlueDispenser in movement/init.luau: actively jumps and climbs onto the Gummy Bee statue part (up to 4 attempts) instead of jumping in place beneath it, waits out Gumdrops 2s cooldown before jumping, and adds a live PlayerGui.ScreenGui.Alerts fallback listener",
			"Fixed Gumdrops waste bug: enforces BSS's strict 2s GummyBeeTouchTime window (1.75s guard) and aborts without firing Gumdrops if 'The Gummy Bee wants Gumdrops' never triggered",
			"Extended Gummy Lair routing in Move() to cover Gummy Bear, Gummy Boots, and any destination at Y > 10000 (not only Glue Dispenser / Gummy Mask / Gummyballer), and widened alerts.luau ReceiveAlert match to substring 'The Gummy Bee wants'",
		},
	},
	{
		Version = "v1.13.1 (Atlas Clean — Auto Progression & Auto Quest Priority Fixes)",
		Changes = {
			"Fixed Auto Progression (features/progression.luau): wired real BSS ReplicatedStorage.ItemPackages (PlayerHas, GetCost, CanPurchase/CheckRequirements), array+dict ownership detection across Accessories/Backpacks/Collectors, real cache.UnlockedCells slot count, fixed AceShop -> BadgeBearersGuild & Coconut Canister RefreshingVial, exact itemToPack Purchase + Auto-Equip payload, and 60s failed-purchase backoff eliminating infinite shop loops",
			"Overhauled Auto Quest prioritization (features/quests.luau + 20.quests.luau): attached NPC & ProgressRatio to all task buckets, fixed substring bear rank matching for Beesmas bears ('Bee Bear 2025/2026'), sorted Priority queue by Xmas -> Bear Rank -> Progress, integrated Rage into farm field scoring so it is never overwritten, and added multi-quest field overlap, color-to-field synergy, completion-proximity, and sticky hysteresis scoring",
			"Added cache-busting (?t=os.time()) and local-override warning to dist/loader.luau so stale local or CDN copies never silently mask updates",
		},
	},
	{
		Version = "v1.13.0 (Atlas Clean — Navmesh Packing & Runtime Hot-Path Optimization)",
		Changes = {
			"Packed 3,459-node navmesh waypoints & 22,153 connection edges with lossless VLQ-64 delta + symmetric/directed split encoding (scripts/pack_navmesh.py --verify): 460 KB -> 42.7 KB (-90.7%), cutting dist/script.luau by ~390 KB (-30%) and navmesh cold load by ~12.8x",
			"Rebuilt KD-tree in movement/pathfinding/nearest.luau as a SoA leaf-bucket (LEAF_MAX=6) iterative tree with in-place 3-way nth_element and inline scalar math (~3x faster lookups, ~2x faster build) + scalarized find_nodes.luau fallback",
			"Eliminated per-frame Vector3/.Unit allocations and redundant math.sqrt/WalkSpeed recomputations across PreRender & Heartbeat loops in walk.luau, movement/init.luau, listeners/{hooks,tokens,particles,flowers}, 1.convert.luau, 25.toys.luau, flame/token/duped farm loops, and combat tasks",
			"Reduced background polling & GC churn across features/tasks: O(1) precomputed x/y keys in utils/hive_cells.luau (~4.8x faster hive scans), readiness-before-smoking reorder + 3s idle poll throttle in 22.planters.luau, shared lazy Cache() + idle claim/priority throttling in 20.quests.luau, and O(1) dispatch/early-exits across stickers, beequips, badges, hive, rbc, wind_shrine, materials, and webhook",
		},
	},
	{
		Version = "v1.12.1 (Atlas Clean — P0/P1 Performance & Movement Pack)",
		Changes = {
			"Replaced h=0 Dijkstra with admissible multi-cannon Bellman-Ford heuristic + inline scalar math in search.luau (6-10x faster routing, <1ms/route on 3,459-node map, exact optimality) + soft +4.0s penalty on infeasible mandatory jumps",
			"Added 1.5-stud position-delta hysteresis in mesh_cache.luau and static per-field grid reuse in mesh.luau, eliminating per-frame avoid-mesh rebuild thrashing around moving mobs",
			"Shared single lazy workspace.Decorations RaycastParams filter (los_filter.luau) across find_nodes.luau and pathfinding/init.luau",
			"Upgraded falling/farm.luau to progress-based WalkSpeed stuck detection + capture radius scaling, added dynamic early-arrival glide drop in cannon.luau & diamond.luau, and gated stray debug print in 9.combo.luau",
			"Collapsed Puffshroom scanning in 14.puffshrooms.luau to a single GetDescendants() pass with weak Model->TextLabel caching (1s TTL)",
		},
	},
	{
		Version = "v1.12.0 (Atlas Clean — WalkSpeed-Dependent A* Pathfinding)",
		Changes = {
			"Added pure kinematics module (movement/pathfinding/kinematics.luau) and shared cannon time table (paths/cannon_costs.luau) adapting A* to live Humanoid.WalkSpeed, JumpPower/JumpHeight, and Gravity",
			"Upgraded A* search (search.luau) to minimum-time routing (walk time vs real Red Cannon/Portal travel times) and ballistic JumpLinks feasibility gating so wide shortcuts are skipped when Haste drops",
			"Added collinear corridor smoothing (LOS-checked) and bounded mid-route local re-path recovery (up to 2 attempts) in pathfinding/init.luau + smooth Jump1 settle ramp replacing the hardcoded WalkSpeed > 55 cliff",
			"Upgraded walk.luau WalkTo & MoveTowardFor with WalkSpeed-scaled passthrough arrival radius, overshoot plane detection (eliminating U-turn jitter on straight corridors), dynamic edge timeouts, and speed-normalized stuck-hop recovery",
			"Scaled custom Jump/MultiJump timeouts, TunnelBearDrop, Night Memory Match moon-step hold duration, KingBeetle settle delay, and FarmParticle stuck detection to live WalkSpeed",
		},
	},
	{
		Version = "v1.11.0 (Atlas Clean — UX Polish, Probe #13 & Boot-Sim CI)",
		Changes = {
			"Wired options.Bee slot validation in library/elements/switch.luau (prevents enabling Hive automation without a valid 5x10 slot)",
			"Upgraded Planters Print Timers to show both active planters and Monthly Swirled/Caustic Wax readiness + added throttled Console reason logs when planters sit idle",
			"Tracked session Total Sprouts in 13.sprouts.luau and surfaced it in periodic Discord Webhook status embeds",
			"Added BSS Self-Test Probe #13 (Live Schema Contracts: ServerOfferReward, Supreme Star Amulet Generator, StickerStack, RBCUpgrades) and integrated full dist/script.luau live-boot simulation into tests/run_tests.py",
		},
	},
	{
		Version = "v1.10.0 (Atlas Clean — End-to-End Gameplay Depth)",
		Changes = {
			"Completed Quests priority dispatcher (20.quests.luau + features/quests.luau): executes Craft (idle Blender via BlenderCommand), Mob, Toy, Memory Match, Wind Shrine Donate, and Rage token quests + fixed quest_feed_bees gating",
			"Enforced Gather Interrupt Whitelist (toys_interrupt / toys_int_wl) in core/manager.luau and RBC-only Booster & Sticker Stacker suppression (rbc_booster_srbc / rbc_stacker_rbc) in 25.toys.luau",
			"Wired Star Saw combat usage (starsaw / starsaw_wl) in 18.combat.luau, raycast Festive Gift pickup during hive convert (1.convert.luau), and post-activation loot token sweep for drop toys",
			"Hardened Puffshrooms with boss-field safety (skips live Stump Snail / Coconut Crab / Mondo Chick) + PuffshroomSporeThrow landing tracking, and added Windy Bee hidden cloud wakeup",
		},
	},
	{
		Version = "v1.9.0 (Atlas Clean — Live-BSS Schema Overhaul)",
		Changes = {
			"Fixed Honeycomb cell schema (utils/hive_cells.luau): reads real BSS x{col}.y{row} keys, cell.Type, cell.Traits ('Gifted'/'Radioactive'), cell.Mutas, and exact BeeStats.LevelBondReqs (1..25) across Hive automation, 5x10 Slot Picker, Hive Honey calculator, and Quests",
			"Fixed Amulet parser (features/amulets.luau): parses real BSS StatModifier objects (PollenBonus Color/Zone/Tag, BaseProductionRate, BeeAbilityRate, CriticalChance, PollenConversion) and PlayerAbility passives + ModsDescription text fallback",
			"Fixed Supreme Star Amulet roller (tasks/main/24.star_amulet.luau): triggers workspace.Toys['Supreme Star Amulet Generator'] via ToyEvent and intercepts YesNoPromptPopUp for 500B Double Passive confirmation",
			"Fixed StickerFile bit-packed inventory (StickerStack.GetDonatableStickerFiles + StickerFile.FromData) and BeequipFile discard payload (T/Q/W/IDs, Storage+Inbox, Permanent protection, BeequipIDs)",
			"Fixed RBC live drafting (listeners/events/rbc.luau + features/rbc.luau + 12.rbc.luau): captures live RoboBear{Bee,Upgrade,Quest}Select events, resolves {col,row} bee coordinates, reads cache.Eggs.Cog, skips 'None' upgrade slots, scores real Tasks + Reward, and populated all 69 real BSS RBCUpgrades",
		},
	},
	{
		Version = "v1.8.1 (Atlas Clean — Live BSS Hotfix)",
		Changes = {
			"Fixed live Amulet listener in features/amulets.luau to hook BSS's actual Events.ServerOfferReward remote (array payload with Category=='Amulet') and auto-close RewardsPopUp after ClientAcceptAmulet / ClientRejectAmulet",
			"Verified full end-to-end production bundle boot simulation against all 205 real BSS ReplicatedStorage.Events remotes with 0 init warnings",
		},
	},
	{
		Version = "v1.8.0 (Atlas Clean — Milestone D: 100% Controls)",
		Changes = {
			"Reached 556/556 (100.0%) production controls wired across all 10 tabs (Home, Farming, Combat, Quests, Planters, Toys, RBC, Webhook, Settings, Config)",
			"RBC Tab 52/52 (100%): full Robo Bear Challenge engine (Blue/Red/White presets, Bee/Quest/Upgrade drafting & rerolls, Drive & Robo Pass auto-buy, round mask/tool/booster/stacker/materials/precision/gold-cog execution, quit/pause round thresholds, Cog Amulet evaluator + modals)",
			"Webhook Tab 22/22 (100%): added opt-in Dashboard telemetry sync (secret-redacted Bearer key in _secrets.json, 3-failure offline circuit breaker)",
			"Added BSS Self-Test Probe #12 verifying extended BSS modules (Badges, RewardsPopUp, WindShrine, NectarCondenser, HoneycombTools, CyclingShopTools, RoboBearGui, LocalPuffshrooms)",
		},
	},
	{
		Version = "v1.7.0 (Atlas Clean — Milestone C)",
		Changes = {
			"Toys Tab 99/99 (100%): wired Gather Interrupt whitelist, Field Dice/Glitter Boosters, Gummy Beacon, Wind Shrine donations + Winds farming, Sticker Stacker/Discard/Printer, Nectar Condenser (12h guard)",
			"Added Dapper Bear Shop auto-buy, Beequip auto-delete (Confirm-guarded + isolated in _secrets.json), Real Potential & Wax Predictor overlays, and Star Amulet auto-roller",
			"Added full Hive Automation (5x10 slot picker modal, Gifted Basic Bee, Auto Royal Jelly, Auto Mutations + modal, Auto Level Up Hive) with populated 46-bee catalogs & destructive Confirm guards",
			"Added Auto Progression route engine (default Blue route, JSON import/export/reset, live next-slot/next-item/requirements labels)",
		},
	},
	{
		Version = "v1.6.0 (Atlas Clean — Milestone B)",
		Changes = {
			"Combat 57/57 (100%): added unified Amulet Evaluator & Filter Modal (King Beetle, Shell, Ant — reusable for Star/Cog) calling ClientAcceptAmulet / ClientRejectAmulet",
			"Added Vicious Bee Hunter (daily/gifted/ignore-daily/level bounds + night spike scan), Windy Bee Hunter (level bounds/degrade cap/max daily kills + Cloud Vial Wind Shrine donor)",
			"Added Ant Challenge runner (auto Ant Pass buy, Ant Field kiting, Stingers/Star Saw whitelists), Wait/Farm Baby Love pre-boss helper, Mondo Chick loot sweep, Snowbear & Robo Party combat",
		},
	},
	{
		Version = "v1.5.0 (Atlas Clean — Milestone A)",
		Changes = {
			"Re-connected 5 tree-shaken BSS listener hooks (duped, marks, rbc_mobs, alerts, passives) — Settings 37/37 (100%): Hide Duped Tokens, Hide Marks, Hide Bees",
			"Farming 91/91 (100%): added Field Badges runner & Auto Claim Badges (BadgeEvent), Puffshrooms hunter (rarity/level/timer/priority/100x blessing maintain), Priority Tokens modal + routing, Precise Mark stand, Honey Wreath Honey Mask swap, and fixed duped_tokens_wl name lookup",
			"Planters 129/129 (100%): added Manual/Nectar Farm In Field, Field Degradation tracking, Blue/Red/White Nectar presets, Monthly Swirled/Caustic Wax Rewards scheduler + modal",
			"Quests 48/48 (100%): added Quest Bear Priority modal & sorting, Quest Allowed Planters bridge into Planters, and safe Feed/Level/Treat-Shop/RJ/Tool/Share priority execution",
		},
	},
	{
		Version = "v1.4.3 (Atlas Clean)",
		Changes = {
			"Added automatic ReplicatedStorage.HiveView anti-cheat detection (Remotes.IsHiveViewActive) with startup Console warning and toast if Tween/WalkSpeed is enabled on a HiveView BSS server",
			"Added Self-Test Probe #11 (HiveView Anti-Cheat) in Settings -> Run BSS Self-Test",
			"Added double-click Confirm guardrails (4s window) to Enable Tween Movement, Tween In-Field (Tokens), Tween To Selected Field, and Custom WalkSpeed (disabling remains 1-click)",
		},
	},
	{
		Version = "v1.4.2 (Atlas Clean)",
		Changes = {
			"Made all Movement controls always visible in Settings -> Movement (no hidden ShowIf sliders): Enable Tween Movement, Tween In-Field (Tokens), Tween Speed slider, 1-click Tween To Selected Field button, Custom WalkSpeed, and WalkSpeed slider",
			"Wired in-field token & flower tweening (tween_farm in FarmParticle with safe ground-Y preservation for flat flower targets) and fixed movetofield floor clearance (+3.5 studs Y when tweening)",
			"Added immediate notification feedback on Tween Movement toggle and 1-click Tween To Selected Field execution",
			"Included UI & config reliability fixes: secret redaction in Search, Search by section/ID, target-bound Confirm prompts, damaged _secrets.json preservation, widget cleanup, and empty dropdown warnings",
		},
	},
	{
		Version = "v1.4.1 (Atlas Clean)",
		Changes = {
			"Fixed Auto Night Memory Match bug: verifies nighttime via BSS workspace.Platforms.NightPlatforms (moon steps CanCollide) with Lighting.ClockTime fallback before attempting the moon obby",
			"Added Use Tween Movement + Tween Speed (20-150 studs/s) in Settings -> Movement (covers Move, movetofield, and sprouts via smooth linear CFrame tween with auto-noclip, velocity zeroing, and instant cancel/collision restore)",
			"Added Custom WalkSpeed + WalkSpeed slider (16-120) in Settings -> Movement (Heartbeat-enforced against BSS speed ticks, auto-restores original WalkSpeed on disable or UI close)",
		},
	},
	{
		Version = "v1.4.0 (Atlas Clean)",
		Changes = {
			"Added 1-click Run BSS Self-Test & Copy Diagnostics Report buttons in Settings (probes 10 live BSS subsystems read-only and logs PASS/WARN/FAIL to Console)",
			"Added per-task circuit breaker in tasks/init.luau: isolates and pauses any broken non-core task after 3 consecutive errors instead of stalling farming",
			"Implemented full Planters engine (Manual slots, Nectar auto-rotation, Cycles + live Planter 1-3 timers) using exact BSS PlanterTypes & PlanterModelCollect/PlayerActivesCommand bindings",
			"Implemented Quests execution & NPC auto-claim runner (reuses features/quests.luau, supports best blue/red/white fields, Gumdrops Goo, NPC claiming + Quest Done webhooks)",
			"Implemented Core Bug Run (Ladybug, Rhino Beetle, Spider, Mantis, Scorpion, Werewolf) & Boss combat runners (Tunnel Bear, King Beetle, Coconut Crab, Stump Snail, Mondo Chick + Stingers/Oil)",
			"Implemented Guiding Star task respecting guidingfieldsbl, fixed upstream convert_coconut_use bug (no longer wastes Coconuts when Use Coconuts is off), fixed sprouts_amount persistence, and completed Webhook tab 22/22 (Stickers, Beequips, Dapper Shop)",
		},
	},
	{
		Version = "v1.3.3 (Atlas Clean)",
		Changes = {
			"Bundler now performs AST-exact stripping of all Luau type annotations (type, read, index<>, typeof, ::) and lowers const -> local for universal Roblox executor compatibility",
			"Fixed Auto Toys activation: passes (Player, toyInstance) to Remotes.Button('Toys', ...), checks ButtonText color/disabled cooldown state, and fixes Sprout Summoner name",
			"Fixed upstream Convert bug: Cache().HiveBalloon instead of Cache('HiveBalloon')",
			"Fixed Discord Webhook Balloon Pollen (cache.HiveBalloon.Pollen), accurate Nectar remaining duration % via GetBuffTile, and filtered active planters",
			"Fixed Window Scale persistence across sessions (default '1') and clarified Wind Shrine server-side favor note",
			"Hardened boot path: executor_support probes APIs before loading remotes, secure_call supports getidentity/syn aliases, lazy BuffTile & guarded upvalue loaders, visible init error notifications, and boot-time BSS Compatibility Check in Console",
		},
	},
	{
		Version = "v1.3.2 (Atlas Clean)",
		Changes = {
			"Settings tab 100% wired (29/29): added Jump Shortcuts (66 A* jumplinks), Hide Flowers, Hide Textures, and Custom Window Background",
			"Implemented Auto Avoid Mobs (replaced empty --todo stub in tasks/farm/avoid/8.mobs.luau)",
			"Added live Boss Timers in Combat tab (Commando Chick, Coconut Crab, Tunnel Bear, King Beetle, Stump Snail) + instant combat toggles",
			"Implemented Auto Toys runner (Wealth Clock, Honeystorm, Sprout Summoner, Meteor Shower, 9 Dispensers, 3 Field Boosters, 7 Beesmas toys, 5 Memory Match boards) + Gingerbread/Wind Shrine/Star Amulet/Hive Honey helpers",
			"Enriched Discord Webhooks with Balloon Pollen, Nectars, Planters, Items, Digital Bee Drives, Recent Console logs, and Quest Done notifications",
			"Fixed Memory Match bugs (infinite hang when all tiles revealed/blacklisted, and face-down pair double-click bug)",
			"Fixed convert NaN bag percentage on zero capacity, non-blocking respawn waits, and removed 0-byte dead stubs & rbc_mobs.luau.luau typo",
		},
	},
	{
		Version = "v1.3.1 (Atlas Clean)",
		Changes = {
			"100% open-source auditable build — zero Luraph binary blobs",
			"Fixed secret leak: Webhook URLs, Dashboard API key, and discard lists excluded from Config.Export/Import and isolated in atlas/_secrets.json",
			"Hardened WebSocket relay: opt-in default, iterative backoff reconnect, strict Discord HTTPS webhook validation, PNG header + randomized GUID multipart boundary",
			"Wired Discord Webhook tab (periodic status embeds, test button, dashboard link copy) and disconnect alert + Auto Rejoin",
			"Wired UI QoL controls: Window Scale, Mobile Toggle + Start Minimized, Hide 3D Rendering, Hide BSS UI, Hide Other Players (all auto-restored on close)",
			"Fixed dead Copy Discord button, duplicate duped_tokens_open binding, sticky _G.loading guard, unsafe executor probe crashes, and death-wait hang",
		},
	},
	{
		Version = "v1.3.0 (Upstream Chris12089/atlasbss)",
		Changes = {
			"Initial open-source rewrite release under AGPL-3.0-only",
		},
	},
}
