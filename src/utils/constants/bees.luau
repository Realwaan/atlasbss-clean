-- Canonical Bee Swarm Simulator bee catalog (name + rarity)
export type BeeSpec = {
	read Name: string,
	read Rarity: "Common" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Event",
}

const BEES: { BeeSpec } = {
	-- Common
	{ Name = "Basic", Rarity = "Common" },
	-- Rare
	{ Name = "Bomber", Rarity = "Rare" },
	{ Name = "Brave", Rarity = "Rare" },
	{ Name = "Bumble", Rarity = "Rare" },
	{ Name = "Cool", Rarity = "Rare" },
	{ Name = "Hasty", Rarity = "Rare" },
	{ Name = "Looker", Rarity = "Rare" },
	{ Name = "Rad", Rarity = "Rare" },
	{ Name = "Rascal", Rarity = "Rare" },
	{ Name = "Stubborn", Rarity = "Rare" },
	-- Epic
	{ Name = "Bubble", Rarity = "Epic" },
	{ Name = "Bucko", Rarity = "Epic" },
	{ Name = "Commander", Rarity = "Epic" },
	{ Name = "Demo", Rarity = "Epic" },
	{ Name = "Exhausted", Rarity = "Epic" },
	{ Name = "Fire", Rarity = "Epic" },
	{ Name = "Frosty", Rarity = "Epic" },
	{ Name = "Honey", Rarity = "Epic" },
	{ Name = "Rage", Rarity = "Epic" },
	{ Name = "Riley", Rarity = "Epic" },
	{ Name = "Shocked", Rarity = "Epic" },
	-- Legendary
	{ Name = "Baby", Rarity = "Legendary" },
	{ Name = "Carpenter", Rarity = "Legendary" },
	{ Name = "Demon", Rarity = "Legendary" },
	{ Name = "Diamond", Rarity = "Legendary" },
	{ Name = "Lion", Rarity = "Legendary" },
	{ Name = "Music", Rarity = "Legendary" },
	{ Name = "Ninja", Rarity = "Legendary" },
	{ Name = "Shy", Rarity = "Legendary" },
	-- Mythic
	{ Name = "Buoyant", Rarity = "Mythic" },
	{ Name = "Fuzzy", Rarity = "Mythic" },
	{ Name = "Precise", Rarity = "Mythic" },
	{ Name = "Spicy", Rarity = "Mythic" },
	{ Name = "Tadpole", Rarity = "Mythic" },
	{ Name = "Vector", Rarity = "Mythic" },
	-- Event
	{ Name = "Bear", Rarity = "Event" },
	{ Name = "Cobalt", Rarity = "Event" },
	{ Name = "Crimson", Rarity = "Event" },
	{ Name = "Digital", Rarity = "Event" },
	{ Name = "Festive", Rarity = "Event" },
	{ Name = "Gummy", Rarity = "Event" },
	{ Name = "Photon", Rarity = "Event" },
	{ Name = "Puppy", Rarity = "Event" },
	{ Name = "Tabby", Rarity = "Event" },
	{ Name = "Vicious", Rarity = "Event" },
	{ Name = "Windy", Rarity = "Event" },
}

const ALL_NAMES: { string } = {}
const RJ_NAMES: { string } = {}
const RARITY_BY_NAME: { [string]: string } = {}

for _, b in BEES do
	table.insert(ALL_NAMES, b.Name)
	RARITY_BY_NAME[b.Name] = b.Rarity
	if b.Rarity ~= "Event" then
		table.insert(RJ_NAMES, b.Name)
	end
end

return {
	List = BEES,
	AllNames = ALL_NAMES,
	RJNames = RJ_NAMES,
	RarityByName = RARITY_BY_NAME,
}