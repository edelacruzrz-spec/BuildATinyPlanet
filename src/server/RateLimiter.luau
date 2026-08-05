local lastActions: { [number]: { [string]: number } } = {}

local RateLimiter = {}

function RateLimiter.Allow(userId: number, action: string, cooldown: number): boolean
	local now = os.clock()
	local actions = lastActions[userId]

	if not actions then
		actions = {}
		lastActions[userId] = actions
	end

	local lastAction = actions[action]
	if lastAction and now - lastAction < cooldown then
		return false
	end

	actions[action] = now
	return true
end

function RateLimiter.Clear(userId: number)
	lastActions[userId] = nil
end

return RateLimiter
