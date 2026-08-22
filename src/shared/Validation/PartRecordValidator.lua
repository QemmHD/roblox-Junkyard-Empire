--!strict

local PartRecordTypes = require(script.Parent.Parent.Types.PartRecordTypes)
local PartTypes = require(script.Parent.Parent.Types.PartTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)
local PartDefinitionValidator = require(script.Parent.PartDefinitionValidator)

local PartRecordValidator = {}
local MAX_HISTORY = 64

local function optionalMoney(value: any): boolean
	return value == nil or ValueValidator.isNonNegativeInteger(value)
end

local function historyIds(value: any): boolean
	if not ValueValidator.isArray(value) or #value > MAX_HISTORY then return false end
	for _, historyId in value do if not Id.isUniqueId(historyId, "history") then return false end end
	return true
end

local function definitionSet(value: any): boolean
	if type(value) ~= "table" then return false end
	for definitionId, enabled in value do
		if not Id.isDefinitionId(definitionId) or type(enabled) ~= "boolean" then return false end
	end
	return true
end

function PartRecordValidator.classifySchemaVersion(schemaVersion: any): string
	if not ValueValidator.isNonNegativeInteger(schemaVersion) then return "invalid" end
	if schemaVersion < PartRecordTypes.CURRENT_SCHEMA_VERSION then return "migration_required" end
	if schemaVersion > PartRecordTypes.CURRENT_SCHEMA_VERSION then return "unsupported" end
	return "current"
end

function PartRecordValidator.validate(record: any)
	if type(record) ~= "table" then return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.type") end
	local versionState = PartRecordValidator.classifySchemaVersion(record.schemaVersion)
	if versionState == "migration_required" then
		return Result.err(ErrorCodes.MIGRATION_REQUIRED, "error.part.migration_required")
	elseif versionState == "unsupported" then
		return Result.err(ErrorCodes.SCHEMA_UNSUPPORTED, "error.part.schema_unsupported")
	elseif versionState ~= "current" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.schema")
	end

	if not Id.isUniqueId(record.uid, "part") or not Id.isDefinitionId(record.definitionId)
		or not ValueValidator.isNonNegativeInteger(record.contentVersion) or record.contentVersion < 1
		or not Id.isDefinitionId(record.categoryDefinitionId)
		or not ValueValidator.isFiniteNumber(record.originalFloat) or record.originalFloat < 0 or record.originalFloat > 1
		or not ValueValidator.isNonNegativeInteger(record.wearSeed)
		or not ValueValidator.isNonNegativeInteger(record.wearPatternSeed)
		or not ValueValidator.isFiniteNumber(record.mechanicalHealth) or record.mechanicalHealth < 0 or record.mechanicalHealth > 1 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.identity")
	end

	if (record.configurationDefinitionId ~= nil and not Id.isDefinitionId(record.configurationDefinitionId))
		or not PartTypes.isOriginalityType(record.originalityType)
		or type(record.matchingNumbers) ~= "boolean"
		or (record.originalVehicleId ~= nil and not Id.isUniqueId(record.originalVehicleId, "veh"))
		or (record.originalVehicleSerial ~= nil and (type(record.originalVehicleSerial) ~= "string" or #record.originalVehicleSerial < 6 or #record.originalVehicleSerial > 32))
		or (record.matchingNumbers and (record.originalVehicleId == nil or record.originalVehicleSerial == nil)) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.origin")
	end

	if type(record.restoration) ~= "table" or not PartTypes.isRestorationState(record.restoration.state)
		or not ValueValidator.isFiniteNumber(record.restoration.visualQuality)
		or record.restoration.visualQuality < 0 or record.restoration.visualQuality > 1
		or not historyIds(record.restoration.historyEventIds)
		or type(record.discovery) ~= "table"
		or (record.discovery.discoveredAt ~= nil and not ValueValidator.isNonNegativeInteger(record.discovery.discoveredAt))
		or (record.discovery.originalDiscovererUserId ~= nil and (not ValueValidator.isNonNegativeInteger(record.discovery.originalDiscovererUserId) or record.discovery.originalDiscovererUserId <= 0))
		or type(record.provenance) ~= "table" or not definitionSet(record.provenance.tagDefinitionIds)
		or not historyIds(record.provenance.historyEventIds) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.history")
	end

	if type(record.marketData) ~= "table" or not optionalMoney(record.marketData.lastSalePrice)
		or not optionalMoney(record.marketData.highestSalePrice)
		or (record.marketData.lastSalePrice ~= nil and record.marketData.highestSalePrice ~= nil and record.marketData.highestSalePrice < record.marketData.lastSalePrice)
		or not ValueValidator.isNonNegativeInteger(record.marketData.previousOwnerCount)
		or not ValueValidator.isNonNegativeInteger(record.marketData.auctionCount)
		or type(record.value) ~= "table" or not Id.isDefinitionId(record.value.currencyDefinitionId)
		or not optionalMoney(record.value.lastEstimatedAmount)
		or not ValueValidator.isNonNegativeInteger(record.value.valuedAt) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.market")
	end

	if type(record.location) ~= "table" or not ValueValidator.isNonNegativeInteger(record.location.ownerUserId)
		or record.location.ownerUserId <= 0 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.location")
	end
	local state = record.location.state
	if state ~= PartRecordTypes.LocationStates.Inventory and state ~= PartRecordTypes.LocationStates.Installed and state ~= PartRecordTypes.LocationStates.Pending then
		return Result.err(ErrorCodes.INVALID_STATE, "error.part.location_state")
	end
	if state == PartRecordTypes.LocationStates.Installed then
		if not Id.isUniqueId(record.location.vehicleId, "veh") or not Id.isDefinitionId(record.location.slotDefinitionId) then
			return Result.err(ErrorCodes.INVALID_STATE, "error.part.installed_location")
		end
	elseif record.location.vehicleId ~= nil or record.location.slotDefinitionId ~= nil then
		return Result.err(ErrorCodes.INVALID_STATE, "error.part.uninstalled_location")
	end

	if (record.lockedByOperationId ~= nil and not Id.isOperationId(record.lockedByOperationId))
		or not ValueValidator.isNonNegativeInteger(record.createdAt)
		or not ValueValidator.isNonNegativeInteger(record.updatedAt)
		or record.updatedAt < record.createdAt then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.timestamp")
	end
	return Result.ok(record)
end

function PartRecordValidator.validateAgainstDefinition(record: any, definition: any)
	local recordValidation = PartRecordValidator.validate(record)
	if not recordValidation.ok then return recordValidation end
	local definitionValidation = PartDefinitionValidator.validate(definition)
	if not definitionValidation.ok then return definitionValidation end
	if record.definitionId ~= definition.definitionId or record.categoryDefinitionId ~= definition.categoryDefinitionId
		or record.contentVersion ~= definition.contentVersion
		or record.originalFloat < definition.minFloat or record.originalFloat > definition.maxFloat then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.definition_mismatch")
	end
	local originalityAllowed = false
	for _, originalityType in definition.allowedOriginalityTypes do
		if originalityType == record.originalityType then originalityAllowed = true break end
	end
	if not originalityAllowed or (record.matchingNumbers and not definition.matchingNumbersEligible) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part.definition_rules")
	end
	return Result.ok(record)
end

return table.freeze(PartRecordValidator)
