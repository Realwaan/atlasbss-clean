const Manager = require("@s/core/manager")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Items = require("@s/listeners/state").Items
const Field = require("@s/movement/field")
const FindField = Field.Find

const function is_field_allowed(field_name: string): boolean
	const bl = StateConfig.guidingfieldsbl
	if type(bl) == "table" and bl[field_name] == true then
		return false
	end
	return true
end

const function get_guiding_field(): string?
	for inst in Items.Guiding do
		if not inst or not inst.Parent then
			Items.Guiding[inst] = nil
			continue
		end
		const pos = if inst:IsA("BasePart")
			then inst.Position
			elseif inst.Parent and inst.Parent:IsA("BasePart") then inst.Parent.Position
			else nil
		if pos then
			const fname = FindField(pos)
			if fname and is_field_allowed(fname) then
				return fname
			end
		end
	end
	return nil
end

Manager.Add("guiding", function()
	if StateConfig.guiding ~= true then
		Manager.EnabledTasks.guiding = nil
		return true
	end

	const field_name = get_guiding_field()
	if not field_name then
		Manager.EnabledTasks.guiding = nil
		return true
	end

	if field_name ~= State.FieldName then
		Field.Set(field_name, true, true)
	end

	if State.Console then
		State.Console.Status(true, `Farming Guiding Star ({field_name})`)
	end
	return "farm"
end)

return true
