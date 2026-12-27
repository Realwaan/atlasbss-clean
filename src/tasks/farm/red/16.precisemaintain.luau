const Manager = require("@s/core/manager")
const State = require("@s/state")
const GetBuffInfo = require("@s/remotes").GetBuffInfo

Manager.Add("precisemaintain", function(context)
	if not context.Precise then
		return true
	end

	const started, combo = GetBuffInfo("Precision")
	const now_srv = if workspace and type(workspace.GetServerTimeNow) == "function"
		then workspace:GetServerTimeNow()
		else os.time()
	if started and combo and combo >= 10 and now_srv - started <= 40 then
		return true
	end

	for _, entry in Manager.Fallback do
		if entry.Name == "precise" then
			State.Task2 = entry
			return entry.FN(context)
		end
	end

	return true
end, true, { "Loot" })
return nil
