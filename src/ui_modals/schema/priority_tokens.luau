const UI = require("@s/ui_schema/builder")
const PriorityTokens = require("@s/utils/constants/priority_tokens")

const names: { string } = {}
const default_autofarm: { [string]: boolean } = {}
const default_loot: { [string]: boolean } = {}

for _, entry in PriorityTokens do
	table.insert(names, entry.Name)
	if entry.DefaultAutoFarm then
		default_autofarm[entry.Name] = true
	end
	if entry.DefaultLoot then
		default_loot[entry.Name] = true
	end
end

return UI.Tab("Priority Tokens", "", {
	UI.Folder("Priority Tokens", {
		UI.Dropdown("AutoFarm Priority Tokens", "priority_autofarm_tokens", names, default_autofarm, {
			Multiple = true,
		}),
		UI.Dropdown("Loot Priority Tokens", "priority_loot_tokens", names, default_loot, {
			Multiple = true,
		}),
	}),
})