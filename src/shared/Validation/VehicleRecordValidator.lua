--!strict

local VehicleRecordTypes = require(script.Parent.Parent.Types.VehicleRecordTypes)
local VehicleTypes = require(script.Parent.Parent.Types.VehicleTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local VehicleRecordValidator = {}

local function validateDefinitionSet(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for definitionId, enabled in value do
		if not Id.isDefinitionId(definitionId) or type(enabled) ~= "boolean" then
			return false
		end
	end
	return true
end

function VehicleRecordValidator.validate(record: any)
	if type(record) ~= "table"
		or record.schemaVersion ~= VehicleRecordTypes.CURRENT_SCHEMA_VERSION
		or not Id.isUniqueId(record.uid, "veh")
		or not Id.isDefinitionId(record.definitionId)
		or not ValueValidator.isNonNegativeInteger(record.contentVersion)
		or record.contentVersion < 1
		or not ValueValidator.isNonNegativeInteger(record.generationSeed)
		or not ValueValidator.isNonNegativeInteger(record.ownerUserId)
		or record.ownerUserId <= 0 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.identity")
	end
	if not VehicleTypes.isValidState(record.state) then
		return Result.err(ErrorCodes.INVALID_STATE, "error.vehicle.state")
	end

	if type(record.configuration) ~= "table"
		or not Id.isDefinitionId(record.configuration.trimDefinitionId)
		or not validateDefinitionSet(record.configuration.optionDefinitionIds) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.configuration")
	end

	if type(record.acquisition) ~= "table"
		or not Id.isDefinitionId(record.acquisition.sourceDefinitionId)
		or not ValueValidator.isNonNegativeInteger(record.acquisition.acquiredAt)
		or (record.acquisition.operationId ~= nil and not Id.isOperationId(record.acquisition.operationId)) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.acquisition")
	end

	if type(record.condition) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.condition")
	end
	for zoneId, condition in record.condition do
		if not Id.isDefinitionId(zoneId)
			or not ValueValidator.isFiniteNumber(condition)
			or condition < 0 or condition > 1 then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.condition_entry")
		end
	end

	if not ValueValidator.isFiniteNumber(record.mileage) or record.mileage < 0
		or not ValueValidator.isFiniteNumber(record.originality)
		or record.originality < 0 or record.originality > 1 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.metrics")
	end

	if type(record.installedPartIds) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.parts")
	end
	for slotDefinitionId, partId in record.installedPartIds do
		if not Id.isDefinitionId(slotDefinitionId) or not Id.isUniqueId(partId, "part") then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.part_entry")
		end
	end

	if type(record.discoveries) ~= "table"
		or not validateDefinitionSet(record.discoveries.revealedTraitDefinitionIds)
		or type(record.restoration) ~= "table"
		or not validateDefinitionSet(record.restoration.completedRepairDefinitionIds)
		or type(record.customization) ~= "table"
		or not validateDefinitionSet(record.customization.appliedDefinitionIds) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.domain_state")
	end

	if type(record.valuation) ~= "table"
		or not Id.isDefinitionId(record.valuation.currencyDefinitionId)
		or not ValueValidator.isNonNegativeInteger(record.valuation.estimatedMinimum)
		or not ValueValidator.isNonNegativeInteger(record.valuation.estimatedMaximum)
		or record.valuation.estimatedMinimum > record.valuation.estimatedMaximum
		or not ValueValidator.isNonNegativeInteger(record.valuation.valuedAt) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.valuation")
	end

	if type(record.provenance) ~= "table"
		or not validateDefinitionSet(record.provenance.tagDefinitionIds)
		or not ValueValidator.isArray(record.provenance.historyEventIds) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.provenance")
	end
	for _, historyId in record.provenance.historyEventIds do
		if not Id.isUniqueId(historyId, "history") then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.history")
		end
	end

	if not ValueValidator.isNonNegativeInteger(record.createdAt)
		or not ValueValidator.isNonNegativeInteger(record.updatedAt)
		or record.updatedAt < record.createdAt then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.timestamp")
	end

	return Result.ok(record)
end

return table.freeze(VehicleRecordValidator)
