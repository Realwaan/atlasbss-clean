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

Manager.Add("star_amulet", function()
	if StateConfig["star_amulet"] ~= true then
		Manager.EnabledTasks.star_amulet = nil
		return true
	end

	pcall(Amulets.StartListener)
	const cost = if StateConfig["star_amulet_double"] == true then DOUBLE_COST else SINGLE_COST
	const honey = if Player and Player.CoreStats and Player.CoreStats.Honey then Player.CoreStats.Honey.Value else 0
	if honey < cost then
		Config.Set("star_amulet", false)
		if State.Notify then
			State.Notify("Star Amulet", "Not enough Honey to roll Star Amulet", { Type = "warning" })
		end
		return true
	end

	if State.Console then
		State.Console.Status(true, "Rolling Supreme Star Amulet")
	end
	if not Move(Shops.MasterRoomShop, "Star Amulet Generator") then
		return false
	end
	if Context.Cancelled or not State.Active then
		return false
	end

	const pkg_type = if StateConfig["star_amulet_double"] == true then "Supreme Star Amulet Double" else "Supreme Star Amulet"
	pcall(Remotes.Event.ItemPackageEvent, "Purchase", {
		Category = "Amulet",
		Type = pkg_type,
		Amount = 1,
	})
	task.wait(1.2)
	return true
end)

if StateConfig["star_amulet"] == true then
	Manager.EnabledTasks.star_amulet = true
end

return true