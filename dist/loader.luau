-- Atlas Clean (Hardened Open-Source Fork of Chris12089/atlasbss)
-- Licensed under GNU AGPL-3.0-only (see LICENSE)
-- Loads local workspace/atlasbss/script.luau if present, otherwise fetches dist/script.luau over HTTPS.

local LOCAL_PATH = "atlasbss/script.luau"
local REMOTE_URL = "https://raw.githubusercontent.com/Realwaan/atlasbss-clean/main/dist/script.luau"

local function load_source(): (string?, string?)
	if isfile and readfile and isfile(LOCAL_PATH) then
		local ok, data = pcall(readfile, LOCAL_PATH)
		if ok and type(data) == "string" and #data > 0 then
			return data, `local:{LOCAL_PATH}`
		end
	end

	if REMOTE_URL:sub(1, 8) ~= "https://" then
		return nil, "REMOTE_URL must use https://"
	end

	local ok, data = pcall(function()
		return game:HttpGet(REMOTE_URL)
	end)
	if ok and type(data) == "string" and #data > 0 then
		return data, `remote:{REMOTE_URL}`
	end

	return nil, `HttpGet failed: {tostring(data)}`
end

local src, origin = load_source()
if not src then
	warn(`[Atlas Clean] {origin}`)
	return
end

local chunk, compile_err = loadstring(src, `=AtlasClean({origin})`)
if not chunk then
	warn(`[Atlas Clean] Compile error: {compile_err}`)
	return
end

local ok, run_err = pcall(chunk)
if not ok then
	warn(`[Atlas Clean] Runtime error: {run_err}`)
end
