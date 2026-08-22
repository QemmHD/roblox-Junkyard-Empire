--!strict

local ValueValidator = {}

function ValueValidator.isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

function ValueValidator.isNonNegativeInteger(value: any): boolean
	return ValueValidator.isFiniteNumber(value) and value >= 0 and value % 1 == 0
end

function ValueValidator.isArray(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for key in value do
		if type(key) ~= "number" or key < 1 or key % 1 ~= 0 then
			return false
		end
		count += 1
	end
	return count == #value
end

function ValueValidator.isSafeData(value: any, depth: number?, maxEntries: number?): boolean
	local currentDepth = depth or 0
	local entryLimit = maxEntries or 32
	local valueType = type(value)

	if valueType == "nil" or valueType == "boolean" or valueType == "string" then
		return valueType ~= "string" or #value <= 256
	end
	if valueType == "number" then
		return ValueValidator.isFiniteNumber(value)
	end
	if valueType ~= "table" or currentDepth >= 4 then
		return false
	end

	local entries = 0
	for key, child in value do
		entries += 1
		if entries > entryLimit then
			return false
		end
		if type(key) ~= "string" or #key > 64 then
			return false
		end
		if not ValueValidator.isSafeData(child, currentDepth + 1, entryLimit) then
			return false
		end
	end

	return true
end

return table.freeze(ValueValidator)

