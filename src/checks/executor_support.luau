const Remotes = require("@s/remotes")
const StarterGui = require("@s/services").StarterGui
const Dialog = require("@s/tasks/main/2.menus").Dialog

const function safe_notify(text: string)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Atlas Clean — Executor Check",
			Text = text,
			Duration = 10,
		})
	end)
end

return function(): boolean
	const missing: { string } = {}

	if type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
		table.insert(missing, "debug.getupvalue")
	end
	if type(getconnections) ~= "function" then
		table.insert(missing, "getconnections")
	end
	if type(hookfunction) ~= "function" then
		table.insert(missing, "hookfunction")
	end

	if #missing == 0 then
		const cache_ok, cache_val = pcall(Remotes.Cache)
		if not cache_ok or not cache_val then
			table.insert(missing, "Remotes.Cache")
		else
			const upv_ok, upv = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
			if not upv_ok or type(upv) ~= "table" then
				table.insert(missing, "LocalPlanters upvalue")
			end
		end

		const conn_ok, conns = pcall(getconnections, Dialog.ButtonOverlay.MouseButton1Click)
		if not conn_ok or type(conns) ~= "table" or not conns[1] or type(conns[1].Function) ~= "function" then
			table.insert(missing, "Dialog MouseButton1Click connection")
		end
	end

	if #missing > 0 then
		const msg = `Executor missing required APIs: {table.concat(missing, ", ")}`
		warn(`[Atlas Clean] {msg}`)
		safe_notify(msg)
		return false
	end

	return true
end
