--!strict

local CanonicalValue = {}

local function encode(value: any, ancestors: {[any]: boolean}): string
	local valueType = type(value)
	if valueType == "nil" then return "n" end
	if valueType == "boolean" then return if value then "b1" else "b0" end
	if valueType == "number" then return "d" .. string.format("%.17g", value) end
	if valueType == "string" then return "s" .. tostring(#value) .. ":" .. value end
	if valueType ~= "table" then error("unsupported canonical value type: " .. valueType, 3) end
	if ancestors[value] then error("cyclic canonical value", 3) end

	ancestors[value] = true
	local keys = {}
	for key in value do
		local keyType = type(key)
		if keyType ~= "number" and keyType ~= "string" and keyType ~= "boolean" then
			error("unsupported canonical key type: " .. keyType, 3)
		end
		table.insert(keys, key)
	end
	table.sort(keys, function(first, second)
		local firstType = type(first)
		local secondType = type(second)
		if firstType ~= secondType then return firstType < secondType end
		if firstType == "number" then return first < second end
		return tostring(first) < tostring(second)
	end)

	local fragments = { "t{" }
	for _, key in keys do
		table.insert(fragments, encode(key, ancestors))
		table.insert(fragments, encode(value[key], ancestors))
	end
	table.insert(fragments, "}")
	ancestors[value] = nil
	return table.concat(fragments)
end

function CanonicalValue.encode(value: any): string
	return encode(value, {})
end

function CanonicalValue.equals(first: any, second: any): boolean
	return CanonicalValue.encode(first) == CanonicalValue.encode(second)
end

return table.freeze(CanonicalValue)
