const StarterGui = require("@s/services").StarterGui

const function safe_notify(text: string)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Atlas Clean — Executor Check",
			Text = text,
			Duration = 10,
		})
	end)
end

const function has_identity_api(): boolean
	const get_id = getthreadidentity or getidentity or (type(syn) == "table" and syn.get_thread_identity)
	const set_id = setthreadidentity or setidentity or (type(syn) == "table" and syn.set_thread_identity)
	return type(get_id) == "function" and type(set_id) == "function"
end

return function(): boolean
	const missing: { string } = {}

	if type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
		table.insert(missing, "debug.getupvalue")
	end
	if type(debug) ~= "table" or type(debug.getupvalues) ~= "function" or type(debug.setupvalue) ~= "function" then
		table.insert(missing, "debug.getupvalues/setupvalue")
	end
	if type(getconnections) ~= "function" then
		table.insert(missing, "getconnections")
	end
	if type(hookfunction) ~= "function" then
		table.insert(missing, "hookfunction")
	end
	if type(getrenv) ~= "function" then
		table.insert(missing, "getrenv")
	end
	if not has_identity_api() then
		table.insert(missing, "getthreadidentity/setthreadidentity")
	end

	if #missing == 0 then
		const rem_ok, Remotes = pcall(function()
			return require("@s/remotes")
		end)
		if not rem_ok or type(Remotes) ~= "table" then
			table.insert(missing, `Remotes init ({tostring(Remotes)})`)
		else
			const cache_ok, cache_val = pcall(Remotes.Cache)
			if not cache_ok or type(cache_val) ~= "table" then
				table.insert(missing, "Remotes.Cache")
			else
				const upv_ok, upv = pcall(debug.getupvalue, Remotes.LocalPlanters, 1)
				if not upv_ok or type(upv) ~= "table" then
					table.insert(missing, "LocalPlanters upvalue")
				end
			end
		end

		const menu_ok, Menus = pcall(function()
			return require("@s/tasks/main/2.menus")
		end)
		if not menu_ok or type(Menus) ~= "table" or not Menus.Dialog then
			table.insert(missing, "Dialog UI")
		else
			const conn_ok, conns = pcall(getconnections, Menus.Dialog.ButtonOverlay.MouseButton1Click)
			if not conn_ok or type(conns) ~= "table" or not conns[1] or type(conns[1].Function) ~= "function" then
				table.insert(missing, "Dialog MouseButton1Click connection")
			end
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
