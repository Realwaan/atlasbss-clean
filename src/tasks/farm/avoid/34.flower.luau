const Manager = require("@s/core/manager")
const State = require("@s/state")

const CheckOverlap = require("@s/tasks/farm/avoid/31.overlap")
const CheckRange = require("@s/tasks/farm/check_range")
const WaitWhile = require("@s/services").WaitWhile

const GetMesh = require("@s/movement/pathfinding/mesh_cache")
const GetPath = require("@s/movement/pathfinding").GetPath
const FarmParticle = require("@s/movement").FarmParticle
const Patterns = require("@s/movement/patterns")
const CombatKite = require("@s/features/combat_kite")

const StateConfig = require("@s/core/config").State
const ConfigValues = require("@s/core/config").Values
const ATTEMPTS = 100

Manager.Add("flower", function(context)
	const field = State.FieldName
	const field_pos = State.FieldPosition
	const field_size = State.FieldSize

	if not field or not field_pos or not field_size then
		return false
	end

	const start_pos = State.Root.Position
	const x, z = field_size.X, field_size.Z
	const pattern_name = ConfigValues["gather_pattern"]
	const anchor = if context.Origin then context.Origin else (State :: any).Sprinkler or field_pos

	if type(pattern_name) == "string" and pattern_name ~= "Random" and not context.Avoid then
		const pt = Patterns.GetNextPoint(pattern_name, field_pos, field_size, anchor)
		if pt then
			if pattern_name == "Stationary" then
				const dx = pt.X - start_pos.X
				const dz = pt.Z - start_pos.Z
				if dx * dx + dz * dz <= 16 then
					WaitWhile(function()
						return not context.Cancelled and not context.Cancelled2
					end, 0.25)
					return true
				end
			end
			if CheckRange(pt, context.Origin, context.Range) then
				return FarmParticle(pt, 4)
			end
		end
	end

	if context.Avoid then
		const mesh = GetMesh(field_pos, field_size, context.Avoid)
		const ids = mesh.PointIds
		const count = #ids

		if count > 0 then
			-- When avoiding a targeting mob, hold the safe Bee-DPS-range orbit ring so bees stay engaged
			const mob_pos: Vector3? = (context :: any).AvoidMobTarget
			const mob_part: BasePart? = (context :: any).AvoidMobPart
			const mob_spec: CombatKite.MobSpec? = (context :: any).AvoidMobSpec
			if mob_pos and mob_spec then
				const orbit_wp = CombatKite.PickOrbitNode(
					ids,
					mesh.Waypoints,
					start_pos,
					mob_pos,
					mob_spec.SafeStandoff,
					mob_spec.BeeMaxRange,
					function(wp)
						return CheckRange(wp, context.Origin, context.Range)
					end
				)
				if orbit_wp then
					const path = GetPath(start_pos, orbit_wp, nil, mesh.Waypoints, mesh.Connections)
					if context.Cancelled or context.Cancelled2 then
						return false
					end
					if path then
						const danger_sq = (mob_spec.DangerDist - 2) * (mob_spec.DangerDist - 2)
						for _, point in path do
							if not FarmParticle(point.Position, 4) then
								return false
							end
							-- Re-check live mob proximity between waypoints so we never walk into a chasing mob
							if mob_part and mob_part.Parent and State.Root then
								const mp = mob_part.Position
								const rp = State.Root.Position
								const mdx, mdz = rp.X - mp.X, rp.Z - mp.Z
								if (mdx * mdx + mdz * mdz) < danger_sq then
									return false
								end
							end
						end
						return true
					end
				end
			end

			-- Prefer the safe mesh node closest to the next gather pattern point when a pattern is active
			if type(pattern_name) == "string" and pattern_name ~= "Random" then
				const pt = Patterns.GetNextPoint(pattern_name, field_pos, field_size, anchor)
				if pt then
					local best_wp: Vector3? = nil
					local best_d_sq = math.huge
					for _, pid in ids do
						const wp = mesh.Waypoints[pid]
						const dx = wp.X - start_pos.X
						const dz = wp.Z - start_pos.Z
						if (dx * dx + dz * dz) < 36 or not CheckRange(wp, context.Origin, context.Range) then
							continue
						end
						const pdx = wp.X - pt.X
						const pdz = wp.Z - pt.Z
						const p_sq = pdx * pdx + pdz * pdz
						if p_sq < best_d_sq then
							best_d_sq = p_sq
							best_wp = wp
						end
					end
					if best_wp then
						const path = GetPath(start_pos, best_wp, nil, mesh.Waypoints, mesh.Connections)
						if context.Cancelled or context.Cancelled2 then
							return false
						end
						if path then
							for _, point in path do
								if not FarmParticle(point.Position, 4) then
									return false
								end
							end
							return true
						end
					end
				end
			end

			for _ = 1, ATTEMPTS do
				const flower = mesh.Waypoints[ids[math.random(1, count)]]
				const dx = flower.X - start_pos.X
				const dz = flower.Z - start_pos.Z
				const distance = dx * dx + dz * dz

				if distance < 36 or not CheckRange(flower, context.Origin, context.Range) then
					continue
				end

				-- stylua: ignore
				const path = GetPath(start_pos, flower, nil, mesh.Waypoints, mesh.Connections)

				if context.Cancelled or context.Cancelled2 then
					return false
				end

				if not path then
					continue
				end

				for _, point in path do
					if not FarmParticle(point.Position, 4) then
						return false
					end
				end

				return true
			end
		end
	else
		const range = if context.Origin then context.Range else nil
		const range_sq = if range then range * range else math.huge

		const origin = if range then context.Origin or start_pos else start_pos
		const check_overlap = not context.Loot and (StateConfig.balloons or StateConfig.marks)
		const half_x, half_z = x / 2, z / 2

		for _ = 1, ATTEMPTS do
			const flower_x = field_pos.X + math.random(-half_x, half_x)
			const flower_z = field_pos.Z + math.random(-half_z, half_z)

			const dx = flower_x - origin.X
			const dz = flower_z - origin.Z
			const distance = dx * dx + dz * dz

			if distance > 36 and distance < range_sq then
				const flower = Vector3.new(flower_x, 0, flower_z)
				if not check_overlap or CheckOverlap(flower) then
					return FarmParticle(flower, 4)
				end
			end
		end
	end

	context.Priority = Manager.Priorities.preciseavoid
	WaitWhile(function()
		return not context.Cancelled and not context.Cancelled2
	end, 0.25)

	return true
end, true, { "IgnoreFlower" })

Manager.EnabledTasks.flower = true
return nil
