--!strict

local RecoveryDiscoveryTypes = require(script.Parent.Parent.Types.RecoveryDiscoveryTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local RecoveryDiscoveryReceiptValidator = {}

local ALLOWED_FIELDS = {
	schemaVersion = true,
	recoveryId = true,
	transactionId = true,
	vehicleInstanceId = true,
	vehicleDefinitionId = true,
	ownerUserId = true,
	sourcePoolId = true,
	generatedAt = true,
	structuralCondition = true,
	installedPartInstanceIds = true,
	partInstanceCount = true,
	provenanceEventCount = true,
}

local function exactFields(value: any): boolean
	if type(value) ~= "table" then return false end
	local count = 0
	for key in value do
		if type(key) ~= "string" or not ALLOWED_FIELDS[key] then return false end
		count += 1
	end
	return count == 12
end

function RecoveryDiscoveryReceiptValidator.validate(receipt: any)
	if not exactFields(receipt)
		or receipt.schemaVersion ~= RecoveryDiscoveryTypes.CURRENT_SCHEMA_VERSION
		or not Id.isOperationId(receipt.recoveryId)
		or receipt.transactionId ~= receipt.recoveryId
		or not Id.isUniqueId(receipt.vehicleInstanceId, "veh")
		or not Id.isDefinitionId(receipt.vehicleDefinitionId)
		or not ValueValidator.isNonNegativeInteger(receipt.ownerUserId) or receipt.ownerUserId <= 0
		or not Id.isDefinitionId(receipt.sourcePoolId)
		or not ValueValidator.isNonNegativeInteger(receipt.generatedAt)
		or not ValueValidator.isFiniteNumber(receipt.structuralCondition)
		or receipt.structuralCondition < 0 or receipt.structuralCondition > 1
		or not ValueValidator.isNonNegativeInteger(receipt.partInstanceCount)
		or not ValueValidator.isNonNegativeInteger(receipt.provenanceEventCount)
		or receipt.provenanceEventCount ~= receipt.partInstanceCount + 1
		or type(receipt.installedPartInstanceIds) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_discovery.receipt")
	end

	local partCount = 0
	local seenPartIds = {}
	for slotDefinitionId, partInstanceId in receipt.installedPartInstanceIds do
		if not Id.isDefinitionId(slotDefinitionId)
			or not Id.isUniqueId(partInstanceId, "part")
			or seenPartIds[partInstanceId] then
			return Result.err(ErrorCodes.CONFLICT, "error.recovery_discovery.receipt_parts")
		end
		seenPartIds[partInstanceId] = true
		partCount += 1
	end
	if partCount ~= receipt.partInstanceCount then
		return Result.err(ErrorCodes.CONFLICT, "error.recovery_discovery.receipt_part_count")
	end
	return Result.ok(receipt)
end

return table.freeze(RecoveryDiscoveryReceiptValidator)
