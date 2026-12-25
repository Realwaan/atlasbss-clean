const Types = require("@s/types")
const State = require("@s/state")

type ConfirmMode = index<Types.SwitchOptions, "ConfirmOn">

return function(title: string, message: Types.Confirm, mode: ConfirmMode): (boolean?) -> boolean
	local expires_at = 0
	local pending_text: string?
	local pending_value: boolean?

	return function(value: boolean?): boolean
		if (mode == "Enable" and value == false) or (mode == "Disable" and value == true) then
			expires_at = 0
			return true
		end

		const text = if type(message) == "function" then message() else message
		const now = os.clock()

		if now < expires_at and pending_text == text and pending_value == value then
			expires_at = 0
			return true
		end

		expires_at = now + 4
		pending_text = text
		pending_value = value
		const notify = assert(State.Notify)
		notify(title, text, { Type = "warning" })
		return false
	end
end
