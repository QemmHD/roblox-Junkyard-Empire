--!strict

local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local TransactionValidator = {}

function TransactionValidator.validate(request: any)
	if type(request) ~= "table"
		or not Id.isOperationId(request.operationId)
		or not Id.isDefinitionId(request.transactionDefinitionId)
		or not Id.isDefinitionId(request.intentDefinitionId)
		or not ValueValidator.isNonNegativeInteger(request.actorUserId)
		or request.actorUserId <= 0
		or not ValueValidator.isNonNegativeInteger(request.createdAt)
		or type(request.payload) ~= "table"
		or not ValueValidator.isSafeData(request.payload) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.transaction.malformed")
	end

	return Result.ok(request)
end

return table.freeze(TransactionValidator)

