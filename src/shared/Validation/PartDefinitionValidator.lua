--!strict

local PartDefinitionTypes = require(script.Parent.Parent.Types.PartDefinitionTypes)
local PartTypes = require(script.Parent.Parent.Types.PartTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local PartDefinitionValidator = {}

local function definitionArray(value: any): boolean
	if not ValueValidator.isArray(value) or #value == 0 then return false end
	local seen = {}
	for _, definitionId in value do
		if not Id.isDefinitionId(definitionId) or seen[definitionId] then return false end
		seen[definitionId] = true
	end
	return true
end

local function originalityArray(value: any): boolean
	if not ValueValidator.isArray(value) or #value == 0 then return false end
	local seen = {}
	for _, originalityType in value do
		if not PartTypes.isOriginalityType(originalityType) or seen[originalityType] then return false end
		seen[originalityType] = true
	end
	return true
end

function PartDefinitionValidator.validate(definition: any)
	if type(definition) ~= "table"
		or definition.schemaVersion ~= PartDefinitionTypes.CURRENT_SCHEMA_VERSION
		or not Id.isDefinitionId(definition.definitionId)
		or not ValueValidator.isNonNegativeInteger(definition.contentVersion)
		or definition.contentVersion < 1
		or not Id.isLocalizationKey(definition.displayNameKey)
		or not Id.isDefinitionId(definition.categoryDefinitionId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_definition.identity")
	end

	if not definitionArray(definition.compatibleVehicleDefinitionIds)
		or not definitionArray(definition.compatibleSlotDefinitionIds)
		or not originalityArray(definition.allowedOriginalityTypes)
		or type(definition.tags) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_definition.collections")
	end
	for tagDefinitionId, enabled in definition.tags do
		if not Id.isDefinitionId(tagDefinitionId) or type(enabled) ~= "boolean" then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_definition.tag")
		end
	end

	if not ValueValidator.isFiniteNumber(definition.minFloat)
		or not ValueValidator.isFiniteNumber(definition.maxFloat)
		or definition.minFloat < 0 or definition.maxFloat > 1
		or definition.minFloat > definition.maxFloat
		or not ValueValidator.isNonNegativeInteger(definition.baseValue)
		or not ValueValidator.isNonNegativeInteger(definition.resaleFloor)
		or definition.resaleFloor > definition.baseValue
		or not ValueValidator.isFiniteNumber(definition.partSignificance)
		or definition.partSignificance < 0 or definition.partSignificance > 1
		or not ValueValidator.isFiniteNumber(definition.collectorDemand)
		or definition.collectorDemand < 0 or definition.collectorDemand > 1
		or type(definition.matchingNumbersEligible) ~= "boolean" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_definition.bounds")
	end

	return Result.ok(definition)
end

return table.freeze(PartDefinitionValidator)
