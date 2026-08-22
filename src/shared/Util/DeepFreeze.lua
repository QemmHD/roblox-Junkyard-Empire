--!strict

local DeepFreeze = {}

local function copyAndFreeze(value: any): any
	if type(value) ~= "table" then return value end
	local copied = {}
	for key, child in value do
		copied[copyAndFreeze(key)] = copyAndFreeze(child)
	end
	return table.freeze(copied)
end

function DeepFreeze.copy(value: any): any
	return copyAndFreeze(value)
end

function DeepFreeze.freeze(value: any): any
	if type(value) ~= "table" then return value end
	for _, child in value do
		if type(child) == "table" and not table.isfrozen(child) then
			DeepFreeze.freeze(child)
		end
	end
	return table.freeze(value)
end

return table.freeze(DeepFreeze)
