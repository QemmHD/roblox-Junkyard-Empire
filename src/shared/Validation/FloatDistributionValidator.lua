--!strict

local FloatDistributionTypes = require(script.Parent.Parent.Types.FloatDistributionTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local FloatDistributionValidator = {}

local function bounded(value: any): boolean
	return ValueValidator.isFiniteNumber(value) and value >= 0 and value <= 1
end

local function validBucket(bucket: any): boolean
	return type(bucket) == "table"
		and Id.isDefinitionId(bucket.entryId)
		and bounded(bucket.minimum)
		and bounded(bucket.maximum)
		and bucket.minimum <= bucket.maximum
		and ValueValidator.isFiniteNumber(bucket.weight)
		and bucket.weight > 0
end

function FloatDistributionValidator.validate(distribution: any)
	if type(distribution) ~= "table" or not FloatDistributionTypes.isKind(distribution.kind) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.float_distribution.kind")
	end
	if distribution.kind == "Uniform" then
		if not bounded(distribution.minimum) or not bounded(distribution.maximum) or distribution.minimum > distribution.maximum then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.float_distribution.uniform")
		end
	elseif distribution.kind == "WeightedBuckets" then
		if not ValueValidator.isArray(distribution.buckets) or #distribution.buckets < 1 then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.float_distribution.buckets")
		end
		local seen = {}
		for _, bucket in distribution.buckets do
			if not validBucket(bucket) or seen[bucket.entryId] then
				return Result.err(ErrorCodes.VALIDATION_FAILED, "error.float_distribution.bucket")
			end
			seen[bucket.entryId] = true
		end
	elseif distribution.kind == "Bimodal" then
		if not validBucket(distribution.lower) or not validBucket(distribution.upper)
			or distribution.lower.entryId == distribution.upper.entryId then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.float_distribution.bimodal")
		end
	else
		if not bounded(distribution.minimum) or not bounded(distribution.maximum)
			or distribution.minimum > distribution.maximum
			or not bounded(distribution.mean)
			or distribution.mean < distribution.minimum or distribution.mean > distribution.maximum
			or not ValueValidator.isFiniteNumber(distribution.spread) or distribution.spread <= 0 or distribution.spread > 1
			or not ValueValidator.isNonNegativeInteger(distribution.samples) or distribution.samples < 2 or distribution.samples > 12 then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.float_distribution.normal_like")
		end
	end
	return Result.ok(distribution)
end

return table.freeze(FloatDistributionValidator)
