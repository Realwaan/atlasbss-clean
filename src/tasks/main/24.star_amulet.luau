const Config = require("@s/core/config")
const StateConfig = Config.Values
const Manager = require("@s/core/manager")
const State = require("@s/state")
const Context = State.Context
const Remotes = require("@s/remotes")
const Services = require("@s/services")
const Player = Services.LocalPlayer
const Shops = require("@s/movement/shops")
const Move = require("@s/movement").Move
const Amulets = require("@s/features/amulets")

const SINGLE_COST = 10_000_000_000
const DOUBLE_COST = 500_000_000_000
const GENERATOR_TOY_NAME = "Supreme Star Amulet Generator"

local rolling_active = false
local yesno_hooked = false

const function is_double_passive_prompt(prompt: any): boolean
	if type(prompt) ~= "string" then
		return false
	end
	const low = prompt:lower()
	return low:find("500 billion", 1, true) ~= nil and low:find("2 passive", 1, true) ~= nil
end

const function ensure_yesno_hook()
	if yesno_hooked then
		return
	end
	const events = Remotes.Events
	const rf = if events and type(events.FindFirstChild) == "function"
		then events:FindFirstChild("YesNoPromptPopUp")
		elseif type(events) == "table" then events.YesNoPromptPopUp
		else nil
	if not rf then
		return
	end

	local orig: any = nil
	if type(getcallbackvalue) == "function" then
		const ok, cb = pcall(getcallbackvalue, rf, "OnClientInvoke")
		if ok and type(cb) == "function" then
			orig = cb
		end
	end

	const set_ok = pcall(function()
		(rf :: any).OnClientInvoke = function(prompt: any, ...: any)
			if rolling_active and StateConfig["star_amulet"] == true and is_double_passive_prompt(prompt) then
				return StateConfig["star_amulet_double"] == true
			end
			if type(orig) == "function" then
				return orig(prompt, ...)
			end
			return false
		end
	end)
	if set_ok then
		yesno_hooked = true
	end
end

Manager.Add("star_amulet", function()
	if StateConfig["star_amulet"] ~= true then
		Manager.EnabledTasks.star_amulet = nil
		return true
	end

	pcall(Amulets.StartListener)
	ensure_yesno_hook()

	const cost = if StateConfig["star_amulet_double"] == true then DOUBLE_COST else SINGLE_COST
	const honey = if Player and Player.CoreStats and Player.CoreStats.Honey then Player.CoreStats.Honey.Value else 0
	if honey < cost then
		Config.Set("star_amulet", false)
		if State.Notify then
			State.Notify("Star Amulet", "Not enough Honey to roll Star Amulet", { Type = "warning" })
		end
		return true
	end

	const toys = if workspace then workspace:FindFirstChild("Toys") else nil
	const generator = if toys then toys:FindFirstChild(GENERATOR_TOY_NAME) else nil
	const platform = if generator then generator:FindFirstChild("Platform") else nil
	const target_pos = if platform and platform:IsA("BasePart")
		then platform.Position + Vector3.new(0, 3, 0)
		else Shops.MasterRoomShop

	if State.Console then
		State.Console.Status(true, "Rolling Supreme Star Amulet")
	end
	if not Move(target_pos, GENERATOR_TOY_NAME) then
		return false
	end
	if Context.Cancelled or not State.Active then
		return false
	end

	-- Verified against Workspace/Toys/Supreme Star Amulet Generator/ServerEffect.luau:
	-- Triggered via ToyEvent / Activatables.Toys.ButtonEffect (ItemPackages.Amulet.CanPurchase is always false)
	rolling_active = true
	if generator then
		pcall(Remotes.Button, "Toys", false, Player, generator)
	else
		pcall(Remotes.Event.ToyEvent, GENERATOR_TOY_NAME)
	end
	task.wait(1.4)
	rolling_active = false
	return true
end)

if StateConfig["star_amulet"] == true then
	Manager.EnabledTasks.star_amulet = true
end

return {
	GeneratorToyName = GENERATOR_TOY_NAME,
	IsDoublePassivePrompt = is_double_passive_prompt,
}