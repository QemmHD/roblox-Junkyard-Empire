--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local CollectorFloatConfig = require(Shared.Config.CollectorFloatConfig)
local FloatConditionConfig = require(Shared.Config.FloatConditionConfig)
local CollectorFloatTypes = require(Shared.Types.CollectorFloatTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local PartDefinitionValidator = require(Shared.Validation.PartDefinitionValidator)
local PartRecordValidator = require(Shared.Validation.PartRecordValidator)

local CollectorFloatService = {}

local function clamp(value: number, minimum: number, maximum: number): number
	return math.max(minimum, math.min(maximum, value))
end

local function rarityBand(percentile: number): string
	for _, band in CollectorFloatConfig.EstimatedRarityBands do
		if percentile < band.maximumPercentileExclusive then return band.bandDefinitionId end
	end
	return "range_typical"
end

function CollectorFloatService.evaluate(partRecord: any, partDefinition: any)
	local definitionValidation = PartDefinitionValidator.validate(partDefinition)
	if not definitionValidation.ok then return definitionValidation end
	local recordValidation = PartRecordValidator.validateAgainstDefinition(partRecord, partDefinition)
	if not recordValidation.ok then return recordValidation end

	local allowedRange = partDefinition.maxFloat - partDefinition.minFloat
	local distanceFromMinimum = partRecord.originalFloat - partDefinition.minFloat
	local normalizedFloat = if allowedRange == 0 then 0 else clamp(distanceFromMinimum / allowedRange, 0, 1)
	local floatPercentile = normalizedFloat * CollectorFloatConfig.PercentileScale
	return Result.ok(DeepFreeze.copy({
		schemaVersion = CollectorFloatTypes.CURRENT_SCHEMA_VERSION,
		originalFloat = partRecord.originalFloat,
		definitionMinimum = partDefinition.minFloat,
		definitionMaximum = partDefinition.maxFloat,
		allowedRange = allowedRange,
		normalizedFloat = normalizedFloat,
		distanceFromMinimum = distanceFromMinimum,
		floatPercentile = floatPercentile,
		absoluteConditionBandId = FloatConditionConfig.classify(partRecord.originalFloat),
		estimatedRarityBandId = rarityBand(floatPercentile),
	}))
end

return table.freeze(CollectorFloatService)
