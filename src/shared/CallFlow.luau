-- Call state machine and tool bookkeeping. Pure: the caller passes the time.
-- States: "Idle" -> "Responding" (driving) -> "OnScene" -> "PackingUp" -> next call "Responding".
local CallFlow = {}
CallFlow.__index = CallFlow

function CallFlow.new(toolIds: { string }, returnSeconds: number)
	local self = setmetatable({}, CallFlow)
	self.state = "Idle"
	self.returnSeconds = returnSeconds
	self.holder = {} -- toolId -> userId, or false when on the truck
	self.held = {} -- userId -> toolId
	self.returnAt = {} -- toolId -> time it flies back
	for _, id in toolIds do
		self.holder[id] = false
	end
	self.tasks = {}
	self.remaining = 0
	self.startedAt = 0
	self.endedAt = nil
	return self
end

function CallFlow:startCall(taskIds: { string }, now: number)
	self.state = "Responding"
	self.tasks = {}
	for _, id in taskIds do
		self.tasks[id] = false
	end
	self.remaining = #taskIds
	self.startedAt = now
	self.endedAt = nil
end

function CallFlow:arrive()
	if self.state == "Responding" then
		self.state = "OnScene"
	end
end

function CallFlow:completeTask(taskId: string, userId: number, now: number?): boolean
	if self.tasks[taskId] ~= false then
		return false
	end
	self.tasks[taskId] = userId
	self.remaining -= 1
	if self.remaining == 0 then
		self.state = "PackingUp"
		self.endedAt = now or self.startedAt
		for toolId, holder in self.holder do
			if holder then
				self.returnAt[toolId] = self.endedAt + self.returnSeconds
			end
		end
	end
	return true
end

function CallFlow:isCallDone(): boolean
	return self.state == "PackingUp"
end

function CallFlow:holding(userId: number): string?
	return self.held[userId]
end

function CallFlow:takeTool(toolId: string, userId: number): boolean
	if self.holder[toolId] ~= false or self.held[userId] then
		return false
	end
	self.holder[toolId] = userId
	self.held[userId] = toolId
	self.returnAt[toolId] = nil
	return true
end

function CallFlow:returnTool(toolId: string)
	local userId = self.holder[toolId]
	if userId then
		self.held[userId] = nil
		self.holder[toolId] = false
	end
	self.returnAt[toolId] = nil
end

function CallFlow:playerGone(userId: number)
	local toolId = self.held[userId]
	if toolId then
		self:returnTool(toolId)
	end
end

function CallFlow:toolsToAutoReturn(now: number): { string }
	local list = {}
	for toolId, at in self.returnAt do
		if now >= at then
			table.insert(list, toolId)
		end
	end
	table.sort(list)
	return list
end

-- All tools are on the truck. (Any state: a kid must never be stuck at a scene.)
function CallFlow:canDepart(): boolean
	for _, holder in self.holder do
		if holder then
			return false
		end
	end
	return true
end

function CallFlow:elapsed(now: number): number
	return (self.endedAt or now) - self.startedAt
end

return CallFlow
