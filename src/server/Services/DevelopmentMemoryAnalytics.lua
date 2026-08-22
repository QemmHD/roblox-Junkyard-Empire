--!strict

local DevelopmentMemoryAnalytics = {}
DevelopmentMemoryAnalytics.__index = DevelopmentMemoryAnalytics

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

function DevelopmentMemoryAnalytics.new()
	local self = setmetatable({}, DevelopmentMemoryAnalytics)
	self._events = {}
	return self
end

function DevelopmentMemoryAnalytics:write(event: any)
	table.insert(self._events, copy(event))
end

function DevelopmentMemoryAnalytics:getEvents(): {any}
	return copy(self._events)
end

function DevelopmentMemoryAnalytics:count(eventName: string): number
	local count = 0
	for _, event in self._events do
		if event.name == eventName then count += 1 end
	end
	return count
end

return DevelopmentMemoryAnalytics
