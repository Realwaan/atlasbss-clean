const State = require("@s/state")
const Events = require("@s/remotes").Events

const StateHooks = require("@s/listeners/state")
const Hooks = StateHooks.List
const Items = StateHooks.Items

const conns = if type(getconnections) == "function" and Events and Events.ReceiveAlert
	then getconnections(Events.ReceiveAlert.OnClientEvent)
	else nil
const func = if conns and conns[1] then conns[1].Function else nil
local original: (...unknown) -> ...unknown

const function on_event(text: string, ...: unknown): ...unknown
	if type(text) == "string" and string.find(text, "The Gummy Bee wants", 1, true) then
		Items.GummyBee = os.clock()
	end

	return original(text, ...)
end

if func then
	original = hookfunction(func, newcclosure(on_event))
	Hooks[func] = true
end
return true
