--!strict

local VehicleDefinitionTypes = require(script.Parent.Parent.Types.VehicleDefinitionTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local VehicleDefinitionValidator = {}

local function definitionArray(value: any, minimumCount: number?): boolean
	if not ValueValidator.isArray(value) or #value < (minimumCount or 0) then return false end
	local seen = {}
	for _, definitionId in value do
		if not Id.isDefinitionId(definitionId) or seen[definitionId] then return false end
		seen[definitionId] = true
	end
	return true
end

local function definitionSet(value: any): boolean
	if type(value) ~= "table" then return false end
	for definitionId, enabled in value do
		if not Id.isDefinitionId(definitionId) or type(enabled) ~= "boolean" then return false end
	end
	return true
end

function VehicleDefinitionValidator.validate(definition: any)
	if type(definition) ~= "table"
		or definition.schemaVersion ~= VehicleDefinitionTypes.CURRENT_SCHEMA_VERSION
		or not Id.isDefinitionId(definition.definitionId)
		or not ValueValidator.isNonNegativeInteger(definition.contentVersion)
		or definition.contentVersion < 1
		or not Id.isLocalizationKey(definition.displayNameKey)
		or not Id.isDefinitionId(definition.manufacturerDefinitionId)
		or not Id.isDefinitionId(definition.bodyStyleDefinitionId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle_definition.identity")
	end

	if not ValueValidator.isNonNegativeInteger(definition.productionYearMinimum)
		or not ValueValidator.isNonNegativeInteger(definition.productionYearMaximum)
		or definition.productionYearMinimum < 1880
		or definition.productionYearMaximum > 2200
		or definition.productionYearMinimum > definition.productionYearMaximum
		or not ValueValidator.isNonNegativeInteger(definition.baseValue) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle_definition.bounds")
	end

	if not definitionArray(definition.conditionZoneDefinitionIds, 3)
		or not definitionArray(definition.trimDefinitionIds, 1)
		or not definitionArray(definition.colorDefinitionIds, 1)
		or not definitionArray(definition.faultDefinitionIds, 1)
		or not definitionArray(definition.positiveTraitDefinitionIds, 1)
		or not definitionSet(definition.tags)
		or not ValueValidator.isArray(definition.partSlots)
		or #definition.partSlots == 0 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle_definition.collections")
	end

	local slots = {}
	for _, slot in definition.partSlots do
		if type(slot) ~= "table"
			or not Id.isDefinitionId(slot.slotDefinitionId)
			or slots[slot.slotDefinitionId]
			or not Id.isDefinitionId(slot.categoryDefinitionId)
			or not Id.isDefinitionId(slot.defaultPartDefinitionId)
			or type(slot.required) ~= "boolean"
			or type(slot.matchingNumbersEligible) ~= "boolean" then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle_definition.slot")
		end
		slots[slot.slotDefinitionId] = true
	end

	return Result.ok(definition)
end

return table.freeze(VehicleDefinitionValidator)
