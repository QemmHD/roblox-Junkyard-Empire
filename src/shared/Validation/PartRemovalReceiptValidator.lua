--!strict

local PartRemovalConfig = require(script.Parent.Parent.Config.PartRemovalConfig)
local PartRecordTypes = require(script.Parent.Parent.Types.PartRecordTypes)
local PartRemovalTypes = require(script.Parent.Parent.Types.PartRemovalTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local PartRemovalReceiptValidator = {}

local RECEIPT_KEYS = {
	schemaVersion = true,
	operationId = true,
	vehicleId = true,
	itemInstanceId = true,
	partDefinitionId = true,
	slotDefinitionId = true,
	destinationDefinitionId = true,
	locationState = true,
	remainingInstalledPartCount = true,
	completedAt = true,
}

local function exactFields(value: any): boolean
	if type(value) ~= "table" then return false end
	local count = 0
	for key in value do
		if type(key) ~= "string" or not RECEIPT_KEYS[key] then return false end
		count += 1
	end
	return count == 10
end

function PartRemovalReceiptValidator.validate(receipt: any)
	if not exactFields(receipt)
		or receipt.schemaVersion ~= PartRemovalTypes.RECEIPT_SCHEMA_VERSION
		or not Id.isOperationId(receipt.operationId)
		or not Id.isUniqueId(receipt.vehicleId, "veh")
		or not Id.isUniqueId(receipt.itemInstanceId, "part")
		or not Id.isDefinitionId(receipt.partDefinitionId)
		or not Id.isDefinitionId(receipt.slotDefinitionId)
		or receipt.destinationDefinitionId ~= PartRemovalConfig.DestinationDefinitionId
		or receipt.locationState ~= PartRecordTypes.LocationStates.Inventory
		or not ValueValidator.isNonNegativeInteger(receipt.remainingInstalledPartCount)
		or not ValueValidator.isNonNegativeInteger(receipt.completedAt) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_removal.receipt")
	end
	return Result.ok(receipt)
end

return table.freeze(PartRemovalReceiptValidator)
