--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local RecoveryDiscoveryTypes = require(Shared.Types.RecoveryDiscoveryTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local RecoveryDiscoveryReceiptValidator = require(Shared.Validation.RecoveryDiscoveryReceiptValidator)
local RecoveryResultValidator = require(Shared.Validation.RecoveryResultValidator)

local RecoveryDiscoveryIntegrationService = {}
RecoveryDiscoveryIntegrationService.__index = RecoveryDiscoveryIntegrationService

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function canonical(value: any): string
	local valueType = type(value)
	if valueType == "nil" then return "n" end
	if valueType == "boolean" then return if value then "b1" else "b0" end
	if valueType == "number" then return "d" .. string.format("%.17g", value) end
	if valueType == "string" then return "s" .. tostring(#value) .. ":" .. value end
	if valueType ~= "table" then return "unsupported" end
	local keys = {}
	for key in value do table.insert(keys, key) end
	table.sort(keys, function(first, second) return tostring(first) < tostring(second) end)
	local fragments = { "t{" }
	for _, key in keys do
		table.insert(fragments, canonical(key))
		table.insert(fragments, canonical(value[key]))
	end
	table.insert(fragments, "}")
	return table.concat(fragments)
end

local function success(value: any, replayed: boolean?)
	local outcome = Result.ok(DeepFreeze.copy(value))
	if replayed then outcome.replayed = true end
	return outcome
end

local function receiptFor(recovery: any): any
	local vehicle = recovery.vehicleRecord
	return {
		schemaVersion = RecoveryDiscoveryTypes.CURRENT_SCHEMA_VERSION,
		recoveryId = recovery.auditId,
		transactionId = recovery.transactionId,
		vehicleInstanceId = vehicle.uid,
		vehicleDefinitionId = vehicle.definitionId,
		ownerUserId = vehicle.ownerUserId,
		sourcePoolId = recovery.poolId,
		generatedAt = recovery.createdAt,
		structuralCondition = vehicle.condition.structural,
		installedPartInstanceIds = copy(vehicle.installedPartIds),
		partInstanceCount = #recovery.partRecords,
		provenanceEventCount = #recovery.provenanceEvents,
	}
end

local function lockKeysFor(recovery: any): {string}
	local keys = {
		"operation:" .. recovery.auditId,
		"vehicle:" .. recovery.vehicleRecord.uid,
	}
	for _, partId in recovery.partRecordIds do table.insert(keys, "part:" .. partId) end
	table.sort(keys)
	return keys
end

function RecoveryDiscoveryIntegrationService.new(options: any)
	assert(type(options) == "table", "options required")
	assert(type(options.inspectionService) == "table"
		and type(options.inspectionService.registerRecovery) == "function"
		and type(options.inspectionService.removeRecovery) == "function", "inspectionService required")
	assert(type(options.provenanceLedgerService) == "table"
		and type(options.provenanceLedgerService.registerRecovery) == "function", "provenanceLedgerService required")
	local self = setmetatable({}, RecoveryDiscoveryIntegrationService)
	self._inspectionService = options.inspectionService
	self._provenanceLedgerService = options.provenanceLedgerService
	self._registrations = {}
	self._activeLocks = {}
	return self
end

function RecoveryDiscoveryIntegrationService:_acquire(lockKeys: {string}): boolean
	for _, lockKey in lockKeys do
		if self._activeLocks[lockKey] then return false end
	end
	for _, lockKey in lockKeys do self._activeLocks[lockKey] = true end
	return true
end

function RecoveryDiscoveryIntegrationService:_release(lockKeys: {string})
	for _, lockKey in lockKeys do self._activeLocks[lockKey] = nil end
end

function RecoveryDiscoveryIntegrationService:_registerUnlocked(recovery: any, receipt: any)
	local inspectionCallOk, inspectionRegistration = pcall(
		self._inspectionService.registerRecovery,
		self._inspectionService,
		recovery
	)
	if not inspectionCallOk or type(inspectionRegistration) ~= "table" then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_discovery.inspection_exception")
	end
	if not inspectionRegistration.ok then return inspectionRegistration end
	local inspectionWasCreated = not inspectionRegistration.replayed

	local ledgerCallOk, ledgerRegistration = pcall(
		self._provenanceLedgerService.registerRecovery,
		self._provenanceLedgerService,
		recovery
	)
	if not ledgerCallOk or type(ledgerRegistration) ~= "table" or not ledgerRegistration.ok then
		if inspectionWasCreated then
			local rollbackOk, rollback = pcall(
				self._inspectionService.removeRecovery,
				self._inspectionService,
				recovery.vehicleRecord.uid,
				recovery.auditId
			)
			if not rollbackOk or type(rollback) ~= "table" or not rollback.ok then
				return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_discovery.rollback")
			end
		end
		if not ledgerCallOk or type(ledgerRegistration) ~= "table" then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_discovery.provenance_exception")
		end
		return ledgerRegistration
	end

	self._registrations[recovery.auditId] = {
		fingerprint = canonical(recovery),
		receipt = DeepFreeze.copy(receipt),
	}
	return success(receipt, inspectionRegistration.replayed and ledgerRegistration.replayed)
end

function RecoveryDiscoveryIntegrationService:registerCommittedRecovery(recovery: any)
	local validation = RecoveryResultValidator.validate(recovery)
	if not validation.ok then return validation end
	local receipt = receiptFor(recovery)
	local receiptValidation = RecoveryDiscoveryReceiptValidator.validate(receipt)
	if not receiptValidation.ok then return receiptValidation end
	local fingerprint = canonical(recovery)
	local previous = self._registrations[recovery.auditId]
	if previous ~= nil then
		if previous.fingerprint ~= fingerprint then
			return Result.err(ErrorCodes.CONFLICT, "error.recovery_discovery.operation_reused")
		end
		return success(previous.receipt, true)
	end

	local lockKeys = lockKeysFor(recovery)
	if not self:_acquire(lockKeys) then
		return Result.err(ErrorCodes.CONFLICT, "error.recovery_discovery.operation_locked")
	end
	local callOk, outcome = pcall(function()
		return self:_registerUnlocked(recovery, receipt)
	end)
	self:_release(lockKeys)
	if not callOk or type(outcome) ~= "table" then
		return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.recovery_discovery.integration_exception")
	end
	return outcome
end

function RecoveryDiscoveryIntegrationService:getRegistration(recoveryId: string)
	if not Id.isOperationId(recoveryId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_discovery.recovery_id")
	end
	local registration = self._registrations[recoveryId]
	if registration == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.recovery_discovery.registration") end
	return success(registration.receipt)
end

function RecoveryDiscoveryIntegrationService:beginInspection(playerUserId: number, vehicleInstanceId: string)
	return self._inspectionService:beginInspection(playerUserId, vehicleInstanceId)
end

function RecoveryDiscoveryIntegrationService:performInspectionAction(
	playerUserId: number,
	vehicleInstanceId: string,
	actionDefinitionId: string
)
	return self._inspectionService:performAction(playerUserId, vehicleInstanceId, actionDefinitionId)
end

function RecoveryDiscoveryIntegrationService:getInspectionView(playerUserId: number, vehicleInstanceId: string)
	return self._inspectionService:getView(playerUserId, vehicleInstanceId)
end

return RecoveryDiscoveryIntegrationService
