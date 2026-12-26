const Types = require("@s/types")

const LEAF_MAX = 6

return function(points: { Vector3 })
	const e_id: { number } = {}
	const e_x: { number } = {}
	const e_y: { number } = {}
	const e_z: { number } = {}
	local n = 0

	for id, position in points do
		n += 1
		e_id[n] = id
		e_x[n] = position.X
		e_y[n] = position.Y
		e_z[n] = position.Z
	end

	if n == 0 then
		return function(
			_point: Vector3,
			_limit: number?,
			_params: RaycastParams?,
			_blocked: Types.BlockedNodes?
		): number?
			return nil
		end
	end

	const t_axis: { number } = {}
	const t_split: { number } = {}
	const t_left: { number } = {}
	const t_right: { number } = {}
	local next_idx = 0

	const function swap(i: number, j: number)
		e_id[i], e_id[j] = e_id[j], e_id[i]
		e_x[i], e_x[j] = e_x[j], e_x[i]
		e_y[i], e_y[j] = e_y[j], e_y[i]
		e_z[i], e_z[j] = e_z[j], e_z[i]
	end

	const function nth_element(arr: { number }, lo: number, hi: number, k: number)
		while lo < hi do
			const mid = (lo + hi) // 2
			if arr[mid] < arr[lo] then
				swap(lo, mid)
			end
			if arr[hi] < arr[lo] then
				swap(lo, hi)
			end
			if arr[mid] < arr[hi] then
				swap(mid, hi)
			end

			const pivot = arr[hi]
			local lt = lo
			local i = lo
			local gt = hi

			while i <= gt do
				const v = arr[i]
				if v < pivot then
					if i ~= lt then
						swap(i, lt)
					end
					lt += 1
					i += 1
				elseif v > pivot then
					swap(i, gt)
					gt -= 1
				else
					i += 1
				end
			end

			if k < lt then
				hi = lt - 1
			elseif k > gt then
				lo = gt + 1
			else
				return
			end
		end
	end

	const function build(lo: number, hi: number): number
		next_idx += 1
		const idx = next_idx

		if hi - lo < LEAF_MAX then
			t_axis[idx] = 0
			t_left[idx] = lo
			t_right[idx] = hi
			return idx
		end

		local min_x = e_x[lo]
		local max_x = min_x
		local min_y = e_y[lo]
		local max_y = min_y
		local min_z = e_z[lo]
		local max_z = min_z

		for i = lo + 1, hi do
			const px = e_x[i]
			const py = e_y[i]
			const pz = e_z[i]
			if px < min_x then
				min_x = px
			elseif px > max_x then
				max_x = px
			end
			if py < min_y then
				min_y = py
			elseif py > max_y then
				max_y = py
			end
			if pz < min_z then
				min_z = pz
			elseif pz > max_z then
				max_z = pz
			end
		end

		const sx = max_x - min_x
		const sy = max_y - min_y
		const sz = max_z - min_z
		if sx == 0 and sy == 0 and sz == 0 then
			t_axis[idx] = 0
			t_left[idx] = lo
			t_right[idx] = hi
			return idx
		end

		local axis: number
		local arr: { number }
		if sx >= sy and sx >= sz then
			axis = 1
			arr = e_x
		elseif sy >= sz then
			axis = 2
			arr = e_y
		else
			axis = 3
			arr = e_z
		end

		const mid = (lo + hi) // 2
		nth_element(arr, lo, hi, mid)

		t_axis[idx] = axis
		t_split[idx] = arr[mid]
		t_left[idx] = build(lo, mid)
		t_right[idx] = build(mid + 1, hi)
		return idx
	end

	const root = build(1, n)
	const st_node = table.create(32, 0)
	const st_sq = table.create(32, 0)

	return function(point: Vector3, limit: number?, params: RaycastParams?, blocked: Types.BlockedNodes?): number?
		const px = point.X
		const py = point.Y
		const pz = point.Z
		const radius = limit or math.huge
		local best: number? = nil
		local best_sq = radius * radius

		local top = 1
		st_node[1] = root
		st_sq[1] = 0

		while top > 0 do
			local idx = st_node[top]
			const min_sq = st_sq[top]
			top -= 1
			if not (min_sq < best_sq) then
				continue
			end

			local axis = t_axis[idx]
			while axis ~= 0 do
				const offset = (if axis == 1 then px elseif axis == 2 then py else pz) - t_split[idx]
				const split_sq = offset * offset
				local near, far = t_left[idx], t_right[idx]
				if offset > 0 then
					near, far = far, near
				end
				if split_sq < best_sq then
					top += 1
					st_node[top] = far
					st_sq[top] = split_sq
				end
				idx = near
				axis = t_axis[idx]
			end

			for i = t_left[idx], t_right[idx] do
				const dx = e_x[i] - px
				const dy = e_y[i] - py
				const dz = e_z[i] - pz
				const dist_sq = dx * dx + dy * dy + dz * dz
				if dist_sq < best_sq then
					const id = e_id[i]
					if
						not (blocked and blocked[id])
						and not (params and workspace:Raycast(point, Vector3.new(dx, dy, dz), params))
					then
						best = id
						best_sq = dist_sq
					end
				end
			end
		end

		return best
	end
end
