const StateConfig = require("@s/core/config").State
const Items = require("@s/listeners/state").Items
const Listeners = require("@s/core/listeners")
const Manager = require("@s/core/manager")

const Leaves = Items.Leaves
const Sparkles = Items.Sparkles
const AntFire = Items.AntFire

const function added(instance: Instance)
	const name = instance.Name
	if name == "FireParticles" then
		const parent = instance.Parent
		if parent then
			AntFire[parent] = true
		end
		return
	end

	if not StateConfig.leaves or (name ~= "LeafBurst" and name ~= "Sparkles") then
		return
	end

	const parent = instance.Parent
	if not parent or not parent:IsA("BasePart") then
		return
	end

	if name == "LeafBurst" then
		Leaves[parent] = {}
	else
		Sparkles[parent] = {}
	end

	Manager.EnabledTasks.leaves = true
	Manager.CancelTask2("leaves")
end

const function removing(instance: Instance)
	const name = instance.Name
	if name == "FireParticles" then
		const parent = instance.Parent
		if parent then
			AntFire[parent] = nil
		end
	elseif name == "LeafBurst" then
		const parent = instance.Parent
		if parent then
			Leaves[parent] = nil
		end
	elseif name == "Sparkles" then
		const parent = instance.Parent
		if parent then
			Sparkles[parent] = nil
		end
	end
end

return function(enabled: boolean)
	if enabled and not Listeners.Get("flowers1") then
		const flowers = workspace:FindFirstChild("Flowers")

		if flowers then
			Listeners.Add("flowers1", flowers.DescendantAdded:Connect(added))
			Listeners.Add("flowers2", flowers.DescendantRemoving:Connect(removing))
		end
	else
		if not StateConfig.leaves then
			table.clear(Leaves)
			table.clear(Sparkles)
			Manager.EnabledTasks.leaves = nil
		end

		if not StateConfig.leaves then
			table.clear(AntFire)
			Listeners.Disconnect("flowers1")
			Listeners.Disconnect("flowers2")
		end
	end
end
