-- Team stars and per-player action tallies. Pure.
local Scoring = {}

function Scoring.par(taskCount: number): number
	return 30 + 20 * taskCount
end

function Scoring.stars(elapsedSeconds: number, taskCount: number): number
	local par = Scoring.par(taskCount)
	if elapsedSeconds <= par then
		return 3
	elseif elapsedSeconds <= 1.75 * par then
		return 2
	end
	return 1
end

local Tally = {}
Tally.__index = Tally

function Scoring.newTally()
	return setmetatable({ points = {} }, Tally)
end

function Tally:add(userId: number, _action: string)
	self.points[userId] = (self.points[userId] or 0) + 1
end

function Tally:results(): { { userId: number, points: number } }
	local list = {}
	for userId, points in self.points do
		table.insert(list, { userId = userId, points = points })
	end
	table.sort(list, function(a, b)
		if a.points ~= b.points then
			return a.points > b.points
		end
		return a.userId < b.userId
	end)
	return list
end

return Scoring
