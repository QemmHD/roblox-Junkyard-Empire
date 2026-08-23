--!strict

local RecoveryPartLoopConfig = require(script.Parent.Parent.Config.RecoveryPartLoopConfig)
local RecoveryPartLoopTypes = require(script.Parent.Parent.Types.RecoveryPartLoopTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local DeliveryReceiptValidator = {}

local RECEIPT_KEYS = {
	schemaVersion = true,
	operationId = true,
	recoveryId = true,
	vehicleId = true,
	ownerUserId = true,
	state = true,
	completedAt = true,
}

local function exactFields(value: any): boolean
	if type(value) ~= "table" then return false end
	local count = 0
	for key in value do
		if type(key) ~= "string" or not RECEIPT_KEYS[key] then return false end
		count += 1
	end
	return count == 7
end

function DeliveryReceiptValidator.validate(receipt: any)
	if not exactFields(receipt)
		or receipt.schemaVersion ~= RecoveryPartLoopTypes.DELIVERY_RECEIPT_SCHEMA_VERSION
		or not Id.isOperationId(receipt.operationId)
		or not Id.isOperationId(receipt.recoveryId)
		or not Id.isUniqueId(receipt.vehicleId, "veh")
		or not ValueValidator.isNonNegativeInteger(receipt.ownerUserId)
		or receipt.ownerUserId <= 0
		or receipt.state ~= RecoveryPartLoopConfig.DeliveryToState
		or not ValueValidator.isNonNegativeInteger(receipt.completedAt) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_part_loop.delivery_receipt")
	end
	return Result.ok(receipt)
end

return table.freeze(DeliveryReceiptValidator)
