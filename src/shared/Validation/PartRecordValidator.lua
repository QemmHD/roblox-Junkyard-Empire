--!strict

local PartRecordTypes = require(script.Parent.Parent.Types.PartRecordTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local PartRecordValidator = {}

function PartRecordValidator.validate(record: any)
	if type(record) ~= "table"
		or record.schemaVersion ~= PartRecordTypes.CURRENT_SCHEMA_VERSION
		or not Id.isUniqueId(record.uid, "part")
		or not Id.isDefinitionId(record.definitionId)
		or not ValueValidator.isNonNegativeInteger(record.contentVersion)
		or record.contentVersion < 1
		or not Id.isDefinitionId(record.categoryDefinitionId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.identity")
	end

	if not ValueValidator.isFiniteNumber(record.condition) or record.condition < 0 or record.condition > 1
		or not ValueValidator.isFiniteNumber(record.wear) or record.wear < 0 or record.wear > 1 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.condition")
	end

	if record.configurationDefinitionId ~= nil and not Id.isDefinitionId(record.configurationDefinitionId)
		or record.originalVehicleId ~= nil and not Id.isUniqueId(record.originalVehicleId, "veh") then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.origin")
	end

	if type(record.compatibleVehicleDefinitionIds) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.compatibility")
	end
	for definitionId, compatible in record.compatibleVehicleDefinitionIds do
		if not Id.isDefinitionId(definitionId) or type(compatible) ~= "boolean" then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.compatibility_entry")
		end
	end

	if type(record.value) ~= "table"
		or not Id.isDefinitionId(record.value.currencyDefinitionId)
		or not ValueValidator.isNonNegativeInteger(record.value.baseAmount)
		or (record.value.lastEstimatedAmount ~= nil and not ValueValidator.isNonNegativeInteger(record.value.lastEstimatedAmount)) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.value")
	end

	if type(record.location) ~= "table"
		or not ValueValidator.isNonNegativeInteger(record.location.ownerUserId)
		or record.location.ownerUserId <= 0 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.location")
	end

	local locationState = record.location.state
	if locationState ~= PartRecordTypes.LocationStates.Inventory
		and locationState ~= PartRecordTypes.LocationStates.Installed
		and locationState ~= PartRecordTypes.LocationStates.Pending then
		return Result.err(ErrorCodes.INVALID_STATE, "error.part.location_state")
	end

	if locationState == PartRecordTypes.LocationStates.Installed then
		if not Id.isUniqueId(record.location.vehicleId, "veh")
			or not Id.isDefinitionId(record.location.slotDefinitionId) then
			return Result.err(ErrorCodes.INVALID_STATE, "error.part.installed_location")
		end
	elseif record.location.vehicleId ~= nil or record.location.slotDefinitionId ~= nil then
		return Result.err(ErrorCodes.INVALID_STATE, "error.part.uninstalled_location")
	end

	if not ValueValidator.isNonNegativeInteger(record.createdAt)
		or not ValueValidator.isNonNegativeInteger(record.updatedAt)
		or record.updatedAt < record.createdAt then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.timestamp")
	end

	return Result.ok(record)
end

return table.freeze(PartRecordValidator)

