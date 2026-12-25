const Cannon = require("@s/movement/pathfinding/paths/cannon")
const CannonCosts = require("@s/movement/pathfinding/paths/cannon_costs")
const UseToy = require("@s/movement/pathfinding/paths/toys")

type Handler = (Vector3) -> boolean

const handlers: { [string]: Handler? } = {
	KingBeetle = require("@s/movement/pathfinding/paths/kingbeetle"),
}

const groups = {
	require("@s/movement/pathfinding/paths/diamond"),
	require("@s/movement/pathfinding/paths/drop"),
	require("@s/movement/pathfinding/paths/jump"),
}

for _, group in groups do
	for label, handler in group do
		handlers[label] = handler
	end
end

const toy_names = CannonCosts.ToyNames
const cannon_times = CannonCosts.CannonTimes

--- nil   = no handler,
--- false = handler failed
return function(label: string, target: Vector3): boolean?
	const handler = handlers[label]
	if handler then
		return handler(target)
	end

	const timing = cannon_times[label]
	if timing then
		return Cannon(target, timing.Delay, timing.Duration)
	end

	const toy = toy_names[label]
	if toy then
		return UseToy(toy)
	end

	return nil
end
