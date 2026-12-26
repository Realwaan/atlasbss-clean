const State = require("@s/state")
const Config = require("@s/core/config")

export type Edge = {
	From: number,
	To: number,
	BothWays: boolean?,
}

export type EdgeRules = { [string]: { Edge } }
export type NodeRules = { [string]: { number } }

export type BlockedEdges = { [number]: { [number]: boolean? } }
export type BlockedNodes = { [number]: boolean? }

export type Blocked = {
	Edges: BlockedEdges?,
	Nodes: BlockedNodes?,
}

local decorations_destroyed = Config.State.hide_decorations == true
Config.Subscribe("hide_decorations", function(value)
	if value == true then
		decorations_destroyed = true
	end
end)

const is_blocked_fns: { [string]: (() -> boolean)? } = {
	Requires35Bees = function()
		return State.Bees < 35
	end,
	DecorationsDestroyed = function()
		return decorations_destroyed or Config.State.hide_decorations == true
	end,
}

const function block_edge(blocked: BlockedEdges, from: number, to: number)
	local row = blocked[from]

	if not row then
		row = {}
		blocked[from] = row
	end

	row[to] = true
end

const EDGE_PENALTY_SEC = 18.0
const EDGE_PENALTY_TTL = 60.0
const failed_edges: { [number]: { [number]: number } } = {}

const function PenalizeEdge(from: number, to: number, ttl: number?)
	local row = failed_edges[from]
	if not row then
		row = {}
		failed_edges[from] = row
	end
	row[to] = os.clock() + (ttl or EDGE_PENALTY_TTL)
end

const function GetEdgePenalties(now: number?): { [number]: { [number]: number } }?
	const t = now or os.clock()
	local out: { [number]: { [number]: number } }? = nil
	for from, row in failed_edges do
		for to, expiry in row do
			if expiry <= t then
				row[to] = nil
			else
				if not out then
					out = {}
				end
				local orow = out[from]
				if not orow then
					orow = {}
					out[from] = orow
				end
				orow[to] = EDGE_PENALTY_SEC
			end
		end
		if next(row) == nil then
			failed_edges[from] = nil
		end
	end
	return out
end

const function ClearEdgePenalties()
	table.clear(failed_edges)
end

const function ComputeBlocked(edge_rules: EdgeRules, node_rules: NodeRules): Blocked?
	const blocked_edges: BlockedEdges = {}
	const blocked_nodes: BlockedNodes = {}
	const checked: { [string]: boolean? } = {}

	const function check_condition(condition: string): boolean
		const previous = checked[condition]
		if previous ~= nil then
			return previous
		end

		const is_blocked_fn = is_blocked_fns[condition]
		local blocked = true

		if is_blocked_fn then
			blocked = is_blocked_fn()
		end

		checked[condition] = blocked
		return blocked
	end

	for condition, edges in edge_rules do
		if #edges == 0 or not check_condition(condition) then
			continue
		end

		for _, edge in edges do
			block_edge(blocked_edges, edge.From, edge.To)

			if edge.BothWays then
				block_edge(blocked_edges, edge.To, edge.From)
			end
		end
	end

	for condition, nodes in node_rules do
		if #nodes > 0 and check_condition(condition) then
			for _, id in nodes do
				blocked_nodes[id] = true
			end
		end
	end

	const edges = if next(blocked_edges) then blocked_edges else nil
	const nodes = if next(blocked_nodes) then blocked_nodes else nil
	return if edges or nodes then { Edges = edges, Nodes = nodes } else nil
end

return setmetatable({
	PenalizeEdge = PenalizeEdge,
	GetEdgePenalties = GetEdgePenalties,
	ClearEdgePenalties = ClearEdgePenalties,
}, {
	__call = function(_, edge_rules: EdgeRules, node_rules: NodeRules): Blocked?
		return ComputeBlocked(edge_rules, node_rules)
	end,
})
