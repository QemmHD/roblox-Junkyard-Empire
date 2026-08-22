--!strict

local VehicleRecordTypes = require(script.Parent.Parent.Types.VehicleRecordTypes)
local VehicleTypes = require(script.Parent.Parent.Types.VehicleTypes)
local PartTypes = require(script.Parent.Parent.Types.PartTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local VehicleRecordValidator = {}
local MAX_HISTORY = 64

local function definitionSet(value: any): boolean
	if type(value) ~= "table" then return false end
	for definitionId, enabled in value do
		if not Id.isDefinitionId(definitionId) or type(enabled) ~= "boolean" then return false end
	end
	return true
end

local function historyIds(value: any): boolean
	if not ValueValidator.isArray(value) or #value > MAX_HISTORY then return false end
	local seen = {}
	for _, historyId in value do
		if not Id.isUniqueId(historyId, "history") or seen[historyId] then return false end
		seen[historyId] = true
	end
	return true
end

local function optionalMoney(value: any): boolean
	return value == nil or ValueValidator.isNonNegativeInteger(value)
end

function VehicleRecordValidator.classifySchemaVersion(schemaVersion: any): string
	if not ValueValidator.isNonNegativeInteger(schemaVersion) then return "invalid" end
	if schemaVersion < VehicleRecordTypes.CURRENT_SCHEMA_VERSION then return "migration_required" end
	if schemaVersion > VehicleRecordTypes.CURRENT_SCHEMA_VERSION then return "unsupported" end
	return "current"
end

function VehicleRecordValidator.validate(record: any)
	if type(record) ~= "table" then return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.type") end
	local versionState = VehicleRecordValidator.classifySchemaVersion(record.schemaVersion)
	if versionState == "migration_required" then
		return Result.err(ErrorCodes.MIGRATION_REQUIRED, "error.vehicle.migration_required")
	elseif versionState == "unsupported" then
		return Result.err(ErrorCodes.SCHEMA_UNSUPPORTED, "error.vehicle.schema_unsupported")
	elseif versionState ~= "current" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.schema")
	end

	if not Id.isUniqueId(record.uid, "veh")
		or not Id.isDefinitionId(record.definitionId)
		or not ValueValidator.isNonNegativeInteger(record.contentVersion) or record.contentVersion < 1
		or not ValueValidator.isNonNegativeInteger(record.generationSeed)
		or not ValueValidator.isNonNegativeInteger(record.vehicleHistorySeed)
		or type(record.vehicleSerial) ~= "string" or #record.vehicleSerial < 6 or #record.vehicleSerial > 32
		or string.match(record.vehicleSerial, "^[A-Z0-9%-]+$") == nil
		or not ValueValidator.isNonNegativeInteger(record.ownerUserId) or record.ownerUserId <= 0 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.identity")
	end
	if not VehicleTypes.isValidState(record.state) then return Result.err(ErrorCodes.INVALID_STATE, "error.vehicle.state") end

	if type(record.configuration) ~= "table"
		or not Id.isDefinitionId(record.configuration.trimDefinitionId)
		or not definitionSet(record.configuration.optionDefinitionIds) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.configuration")
	end
	if type(record.acquisition) ~= "table"
		or not Id.isDefinitionId(record.acquisition.sourceDefinitionId)
		or not Id.isDefinitionId(record.acquisition.sourceRegionDefinitionId)
		or not ValueValidator.isNonNegativeInteger(record.acquisition.acquiredAt)
		or (record.acquisition.operationId ~= nil and not Id.isOperationId(record.acquisition.operationId)) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.acquisition")
	end

	if type(record.condition) ~= "table" then return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.condition") end
	local conditionCount = 0
	for zoneId, condition in record.condition do
		conditionCount += 1
		if not Id.isDefinitionId(zoneId) or not ValueValidator.isFiniteNumber(condition) or condition < 0 or condition > 1 then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.condition_entry")
		end
	end
	if conditionCount < 3
		or not ValueValidator.isFiniteNumber(record.mileage) or record.mileage < 0
		or not ValueValidator.isFiniteNumber(record.originality) or record.originality < 0 or record.originality > 1
		or type(record.colors) ~= "table"
		or not Id.isDefinitionId(record.colors.originalColorDefinitionId)
		or not Id.isDefinitionId(record.colors.currentColorDefinitionId)
		or type(record.matchingNumbersPotential) ~= "boolean" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.metrics")
	end

	if type(record.installedPartIds) ~= "table" then return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.parts") end
	local seenParts = {}
	for slotDefinitionId, partId in record.installedPartIds do
		if not Id.isDefinitionId(slotDefinitionId) or not Id.isUniqueId(partId, "part") or seenParts[partId] then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.part_entry")
		end
		seenParts[partId] = true
	end
	if not ValueValidator.isArray(record.removedPartHistory) or #record.removedPartHistory > MAX_HISTORY then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.removed_parts")
	end
	for _, entry in record.removedPartHistory do
		if type(entry) ~= "table" or not Id.isUniqueId(entry.partId, "part")
			or not Id.isDefinitionId(entry.slotDefinitionId)
			or not ValueValidator.isNonNegativeInteger(entry.removedAt)
			or not Id.isOperationId(entry.operationId) then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.removed_part_entry")
		end
	end

	if type(record.discoveries) ~= "table" or not definitionSet(record.discoveries.revealedTraitDefinitionIds)
		or type(record.restoration) ~= "table" or not PartTypes.isRestorationState(record.restoration.state)
		or not definitionSet(record.restoration.completedRepairDefinitionIds)
		or not historyIds(record.restoration.historyEventIds)
		or type(record.customization) ~= "table" or not definitionSet(record.customization.appliedDefinitionIds) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.domain_state")
	end

	if type(record.valuation) ~= "table" or not Id.isDefinitionId(record.valuation.currencyDefinitionId)
		or not ValueValidator.isNonNegativeInteger(record.valuation.estimatedMinimum)
		or not ValueValidator.isNonNegativeInteger(record.valuation.estimatedMaximum)
		or record.valuation.estimatedMinimum > record.valuation.estimatedMaximum
		or not ValueValidator.isNonNegativeInteger(record.valuation.valuedAt) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.valuation")
	end

	if type(record.provenance) ~= "table" or not definitionSet(record.provenance.tagDefinitionIds)
		or not historyIds(record.provenance.historyEventIds)
		or (record.provenance.originalDiscovererUserId ~= nil and (not ValueValidator.isNonNegativeInteger(record.provenance.originalDiscovererUserId) or record.provenance.originalDiscovererUserId <= 0))
		or (record.provenance.discoveredAt ~= nil and not ValueValidator.isNonNegativeInteger(record.provenance.discoveredAt)) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.provenance")
	end

	if type(record.marketData) ~= "table" or not optionalMoney(record.marketData.lastSalePrice)
		or not optionalMoney(record.marketData.highestSalePrice)
		or (record.marketData.lastSalePrice ~= nil and record.marketData.highestSalePrice ~= nil and record.marketData.highestSalePrice < record.marketData.lastSalePrice)
		or not ValueValidator.isNonNegativeInteger(record.marketData.previousOwnerCount)
		or not ValueValidator.isNonNegativeInteger(record.marketData.auctionCount)
		or (record.lockedByOperationId ~= nil and not Id.isOperationId(record.lockedByOperationId)) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.market")
	end

	if not ValueValidator.isNonNegativeInteger(record.createdAt)
		or not ValueValidator.isNonNegativeInteger(record.updatedAt)
		or record.updatedAt < record.createdAt then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle.timestamp")
	end
	return Result.ok(record)
end

return table.freeze(VehicleRecordValidator)
