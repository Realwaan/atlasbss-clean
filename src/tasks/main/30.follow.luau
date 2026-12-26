const State = require("@s/state")
const Manager = require("@s/core/manager")
const StateConfig = require("@s/core/config").State
const Field = require("@s/movement/field")
const Services = require("@s/services")

const StateFollow: {
	Field: string?,
	Following: boolean?,
	Followed: boolean?,
} = {}

local last_target: string? = nil

const function is_valid_target(target: unknown): boolean
	return type(target) == "string" and target ~= "" and target ~= "None"
end

const function find_target_root(target_name: string): (boolean, BasePart?)
	const players = Services.Players
	if players and type(players.FindFirstChild) == "function" then
		local player: Player? = players:FindFirstChild(target_name) :: any
		if not player and type(players.GetPlayers) == "function" then
			const lower = string.lower(target_name)
			for _, p in players:GetPlayers() do
				if
					(type(p.Name) == "string" and string.lower(p.Name) == lower)
					or (type(p.DisplayName) == "string" and string.lower(p.DisplayName) == lower)
				then
					player = p
					break
				end
			end
		end
		if player then
			const char = player.Character or (if workspace then workspace:FindFirstChild(player.Name) else nil)
			const root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			return true, (if root and root:IsA("BasePart") then root else nil)
		end
	end

	const ws_model = if workspace then workspace:FindFirstChild(target_name) else nil
	if ws_model then
		const root = ws_model:FindFirstChild("HumanoidRootPart")
		return true, (if root and root:IsA("BasePart") then root else nil)
	end

	return false, nil
end

Manager.Add("follow", function(context)
	const target = StateConfig.follow
	if not is_valid_target(target) then
		StateFollow.Field = nil
		StateFollow.Following = nil
		StateFollow.Followed = nil
		last_target = nil
		Manager.EnabledTasks.follow = nil
		return true
	end

	if target ~= last_target then
		last_target = target
		StateFollow.Field = nil
		StateFollow.Following = nil
		StateFollow.Followed = nil
	end

	if (context :: any).FarmClaimed then
		return true
	end

	if not StateFollow.Following then
		const found, root = find_target_root(target)
		if not found then
			StateFollow.Field = nil
		elseif root then
			const field = Field.Find(root.Position)
			const bl = StateConfig.follow_fields_bl
			if field and field ~= StateFollow.Field and not (type(bl) == "table" and bl[field]) then
				StateFollow.Field = field
			end
		end
	end

	const field = StateFollow.Field
	if field then
		if not StateConfig.follow_sprinkler_only or State.SprinklersField ~= field then
			if field ~= State.FieldName then
				Field.Set(field, true, true)
			end

			if State.Console then
				State.Console.Status(true, "Following player in", field)
			end

			return "farm"
		elseif StateConfig.follow_sprinkler_only then
			context.IgnoreSprinklers = true
		end
	end

	return true
end)

if is_valid_target(StateConfig.follow) then
	Manager.EnabledTasks.follow = true
end

return StateFollow
