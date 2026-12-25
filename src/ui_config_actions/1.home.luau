const OnChange = require("@s/core/config").OnChange
const State = require("@s/state")

OnChange("discord_copy", function()
	const notify = assert(State.Notify)
	const ok, err = pcall(setclipboard, "discord.gg/KevBAZ3SE9")
	if ok then
		notify("Discord", "Copied the invite! (discord.gg/KevBAZ3SE9)", { Type = "success" })
	else
		notify("Discord", `Clipboard unavailable: {err}`, { Type = "error" })
	end
end)

return nil
