--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local FloatConditionConfig = require(Shared.Config.FloatConditionConfig)
local DeterministicRng = require(Shared.Util.DeterministicRng)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local FloatDistributionValidator = require(Shared.Validation.FloatDistributionValidator)
local ValueValidator = require(Shared.Validation.ValueValidator)
local WeightedSelectionService = require(script.Parent.WeightedSelectionService)

local FloatGenerationService = {}

local bimodalCache = setmetatable({}, { __mode = "k" })

local function clamp(value: number, minimum: number, maximum: number): number
	return math.max(minimum, math.min(maximum, value))
end

local function uniform(seed: number, namespace: string, minimum: number, maximum: number): number
	local rng = DeterministicRng.new(seed, namespace)
	return minimum + (maximum - minimum) * rng:nextNumber()
end

local function generateValidated(distribution: any, seed: number, namespace: string)
	local value: number
	if distribution.kind == "Uniform" then
		value = uniform(seed, namespace .. ":uniform", distribution.minimum, distribution.maximum)
	elseif distribution.kind == "WeightedBuckets" then
		local selected = WeightedSelectionService.selectValidated(distribution.buckets, seed, namespace .. ":bucket")
		if not selected.ok then return selected end
		local bucket = selected.value
		value = uniform(seed, namespace .. ":value:" .. bucket.entryId, bucket.minimum, bucket.maximum)
	elseif distribution.kind == "Bimodal" then
		local modes = bimodalCache[distribution]
		if modes == nil then
			modes = { distribution.lower, distribution.upper }
			bimodalCache[distribution] = modes
		end
		local selected = WeightedSelectionService.selectValidated(modes, seed, namespace .. ":mode")
		if not selected.ok then return selected end
		local mode = selected.value
		value = uniform(seed, namespace .. ":value:" .. mode.entryId, mode.minimum, mode.maximum)
	else
		local rng = DeterministicRng.new(seed, namespace .. ":normal_like")
		local total = 0
		for _ = 1, distribution.samples do total += rng:nextNumber() end
		local centered = (total / distribution.samples - 0.5) * 2
		value = clamp(distribution.mean + centered * distribution.spread, distribution.minimum, distribution.maximum)
	end
	return Result.ok(clamp(value, 0, 1))
end

function FloatGenerationService.generateValidated(distribution: any, seed: number, namespace: string)
	return generateValidated(distribution, seed, namespace)
end

function FloatGenerationService.generate(distribution: any, seed: number, namespace: string)
	local validation = FloatDistributionValidator.validate(distribution)
	if not validation.ok then return validation end
	if not ValueValidator.isNonNegativeInteger(seed) or type(namespace) ~= "string" or #namespace < 1 or #namespace > 128 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.float_generation.input")
	end
	return generateValidated(distribution, seed, namespace)
end

function FloatGenerationService.generateForDefinition(distribution: any, seed: number, namespace: string, minimum: number, maximum: number)
	if not ValueValidator.isFiniteNumber(minimum) or not ValueValidator.isFiniteNumber(maximum)
		or minimum < 0 or maximum > 1 or minimum > maximum then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.float_generation.definition_bounds")
	end
	local generated = FloatGenerationService.generate(distribution, seed, namespace)
	if not generated.ok then return generated end
	return Result.ok(minimum + (maximum - minimum) * generated.value)
end

function FloatGenerationService.generateForDefinitionValidated(distribution: any, seed: number, namespace: string, minimum: number, maximum: number)
	local generated = generateValidated(distribution, seed, namespace)
	if not generated.ok then return generated end
	return Result.ok(minimum + (maximum - minimum) * generated.value)
end

function FloatGenerationService.classify(value: number): string
	assert(ValueValidator.isFiniteNumber(value) and value >= 0 and value <= 1, "float must be normalized")
	return FloatConditionConfig.classify(value)
end

return table.freeze(FloatGenerationService)
