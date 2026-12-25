const function GetUrl(subdomain: string, t: string?): string
	if subdomain == "script.luau" or subdomain == "dev.luau" or subdomain == "loader.luau" then
		return `https://raw.githubusercontent.com/Realwaan/atlasbss-clean/main/dist/{subdomain}`
	elseif t == "dashboard" then
		return `https://gumtune.net/{subdomain}`
	elseif t == "dashboard_api" then
		return `https://api.gumtune.net/{subdomain}`
	elseif t == "dashboard_websocket" then
		return `wss://api.gumtune.net/websocket/{subdomain}`
	elseif t == "websocket" then
		return `ws://88.99.190.15:8080/{subdomain}`
	else
		return `https://chris12089.github.io/atlas/{subdomain}`
	end
end

const request_fn = request
	or http_request
	or (httprequest :: any)
	or (if http then (http :: any).request else nil)
	or (if syn then (syn :: any).request else nil)
const State = require("@s/state")

const function log_error(message: string, detail: any)
	const console = State.Console
	if console then
		console.Error(message, detail)
	else
		warn(message, detail)
	end
end

const function HttpRequest(data: { [string]: any }, message: string): (string?, number?)
	if not State.Active then
		return nil, nil
	end

	if type(request_fn) ~= "function" then
		log_error(message, "Executor does not provide an HTTP request function")
		return nil, nil
	end

	const ok, req = pcall(request_fn, data)
	if not ok or type(req) ~= "table" then
		log_error(message, req)
		return nil, nil
	end

	if not req.Success or (req.StatusCode ~= 200 and req.StatusCode ~= 204) then
		log_error(message, req.StatusCode)

		-- print body if not html
		const content_type: string? = if type(req.Headers) == "table" then req.Headers["Content-Type"] else nil

		if not content_type or not content_type:find("text/html", 1, true) then
			warn(req.Body or req.StatusMessage)
		end

		return nil, nil
	end

	return req.Body, req.StatusCode
end

const PNG_MAGIC = "\137PNG\r\n\26\n"
const MAX_PNG_BYTES = 8 * 1024 * 1024

const function IsValidDiscordWebhook(url: string?): boolean
	if type(url) ~= "string" or url == "" then
		return false
	end

	return url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-]+/?$") ~= nil
		or url:match("^https://discordapp%.com/api/webhooks/%d+/[%w_%-]+/?$") ~= nil
		or url:match("^https://ptb%.discord%.com/api/webhooks/%d+/[%w_%-]+/?$") ~= nil
		or url:match("^https://canary%.discord%.com/api/webhooks/%d+/[%w_%-]+/?$") ~= nil
end

const function BuildMultipartPNG(
	payload_json: string,
	png_bytes: string,
	guid_fn: (() -> string)?
): (string?, string?, string?)
	if type(png_bytes) ~= "string" or #png_bytes < 8 or png_bytes:sub(1, 8) ~= PNG_MAGIC then
		return nil, nil, "Invalid PNG payload header"
	end
	if #png_bytes > MAX_PNG_BYTES then
		return nil, nil, "PNG payload exceeds 8 MB limit"
	end

	const HttpService = require("@s/services").HttpService
	const rand = if guid_fn then guid_fn() else HttpService:GenerateGUID(false)
	const boundary = `AtlasBoundary_{rand:gsub("[^%w]", "")}`

	if payload_json:find(boundary, 1, true) or png_bytes:find(boundary, 1, true) then
		return nil, nil, "Multipart boundary collision"
	end

	const body = `--{boundary}\r\n`
		.. 'Content-Disposition: form-data; name="payload_json"\r\n'
		.. "Content-Type: application/json\r\n\r\n"
		.. payload_json
		.. `\r\n--{boundary}\r\n`
		.. 'Content-Disposition: form-data; name="file[0]"; filename="image.png"\r\n'
		.. "Content-Type: image/png\r\n\r\n"
		.. png_bytes
		.. `\r\n--{boundary}--`

	return body, `multipart/form-data; boundary={boundary}`, nil
end

return {
	GetUrl = GetUrl,
	Req = HttpRequest,
	IsValidDiscordWebhook = IsValidDiscordWebhook,
	BuildMultipartPNG = BuildMultipartPNG,
}
