-- Atlas Clean (Hardened Open-Source Fork of Chris12089/atlasbss)
-- Licensed under GNU AGPL-3.0-only (see LICENSE)
-- Always fetches latest cache-busted dist/script.luau from GitHub main.
-- Set _G.ATLAS_LOCAL = true before running to opt in to local workspace/atlasbss/script.luau.

local LOCAL_PATH = "atlasbss/script.luau"
local REMOTE_URL = "https://raw.githubusercontent.com/Realwaan/atlasbss-clean/main/dist/script.luau"

local function notify_error(title, text)
	warn("[Atlas Clean] " .. title .. ": " .. tostring(text))
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "Atlas Clean — " .. title,
			Text = tostring(text):sub(1, 180),
			Duration = 10,
		})
	end)
end

local function load_source()
	if _G.ATLAS_LOCAL == true and isfile and readfile then
		local exists_ok, exists = pcall(isfile, LOCAL_PATH)
		if exists_ok and exists then
			local ok, data = pcall(readfile, LOCAL_PATH)
			if ok and type(data) == "string" and #data > 0 then
				warn("[Atlas Clean] _G.ATLAS_LOCAL enabled — loading workspace/" .. LOCAL_PATH)
				return data, "local:" .. LOCAL_PATH
			end
		end
	end

	if REMOTE_URL:sub(1, 8) ~= "https://" then
		return nil, "REMOTE_URL must use https://"
	end

	local bust_url = REMOTE_URL .. "?t=" .. tostring(os.time())
	local ok, data = pcall(function()
		return game:HttpGet(bust_url)
	end)
	if ok and type(data) == "string" and #data > 0 then
		if _G.ATLAS_LOCAL ~= true and isfile and delfile then
			local has_ok, has_stale = pcall(isfile, LOCAL_PATH)
			if has_ok and has_stale then
				pcall(delfile, LOCAL_PATH)
			end
		end
		return data, "remote:" .. REMOTE_URL
	end

	return nil, "HttpGet failed: " .. tostring(data)
end

local src, origin = load_source()
if not src then
	notify_error("Load Error", origin)
	return
end

local chunk, compile_err = loadstring(src, "=AtlasClean(" .. tostring(origin) .. ")")
if not chunk then
	notify_error("Compile Error", compile_err)
	return
end

local ok, run_err = pcall(chunk)
if not ok then
	notify_error("Runtime Error", run_err)
end
