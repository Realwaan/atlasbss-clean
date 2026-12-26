local cached_params: RaycastParams? = nil

const function GetParams(): RaycastParams?
	if cached_params then
		return cached_params
	end
	if not workspace or type(workspace.FindFirstChild) ~= "function" then
		return nil
	end

	const ok, params = pcall(function()
		const filter: { Instance } = {}
		for _, folder_name in { "Map", "Gates", "Leaderboards", "FieldDecos", "Toys", "NPCs" } do
			const found = workspace:FindFirstChild(folder_name)
			if found then
				table.insert(filter, found)
			end
		end

		const decos = workspace:FindFirstChild("Decorations")
		if decos and type(decos.GetDescendants) == "function" then
			for _, v in decos:GetDescendants() do
				if v:IsA("Model") or v:IsA("BasePart") then
					table.insert(filter, v)
				end
			end
		end

		const p = RaycastParams.new()
		p.FilterDescendantsInstances = filter
		p.FilterType = Enum.RaycastFilterType.Include
		return p
	end)

	if ok and params then
		cached_params = params
		return params
	end
	return nil
end

const function Reset()
	cached_params = nil
end

return {
	GetParams = GetParams,
	Reset = Reset,
}
