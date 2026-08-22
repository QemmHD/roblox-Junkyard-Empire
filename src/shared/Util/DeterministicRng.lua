--!strict

local ValueValidator = require(script.Parent.Parent.Validation.ValueValidator)

local MODULUS = 2_147_483_647
local MULTIPLIER = 48_271

local DeterministicRng = {}
DeterministicRng.__index = DeterministicRng

local function normalizeSeed(seed: number): number
	local normalized = math.floor(seed) % (MODULUS - 1)
	if normalized < 0 then normalized += MODULUS - 1 end
	return normalized + 1
end

function DeterministicRng.deriveSeed(seed: number, namespace: string): number
	assert(ValueValidator.isNonNegativeInteger(seed), "seed must be a non-negative integer")
	assert(type(namespace) == "string" and #namespace >= 1 and #namespace <= 128, "namespace must be bounded")
	local mixed = normalizeSeed(seed)
	for index = 1, #namespace do
		mixed = (mixed * 131 + string.byte(namespace, index)) % MODULUS
		if mixed == 0 then mixed = 1 end
	end
	return mixed
end

function DeterministicRng.new(seed: number, namespace: string?)
	assert(ValueValidator.isNonNegativeInteger(seed), "seed must be a non-negative integer")
	local initialSeed = if namespace then DeterministicRng.deriveSeed(seed, namespace) else normalizeSeed(seed)
	local self = setmetatable({}, DeterministicRng)
	self._initialSeed = initialSeed
	self._state = initialSeed
	return self
end

function DeterministicRng:nextRaw(): number
	self._state = (self._state * MULTIPLIER) % MODULUS
	return self._state
end

function DeterministicRng:nextNumber(): number
	return (self:nextRaw() - 1) / (MODULUS - 1)
end

function DeterministicRng:nextInteger(minimum: number, maximum: number): number
	assert(ValueValidator.isNonNegativeInteger(minimum), "minimum must be a non-negative integer")
	assert(ValueValidator.isNonNegativeInteger(maximum) and maximum >= minimum, "maximum must be an integer at least minimum")
	local span = maximum - minimum + 1
	return minimum + math.floor(self:nextNumber() * span)
end

function DeterministicRng:nextBoolean(probability: number): boolean
	assert(ValueValidator.isFiniteNumber(probability) and probability >= 0 and probability <= 1, "probability must be normalized")
	return self:nextNumber() < probability
end

function DeterministicRng:fork(namespace: string)
	return DeterministicRng.new(self._initialSeed, namespace)
end

function DeterministicRng:getState(): number
	return self._state
end

return table.freeze(DeterministicRng)
