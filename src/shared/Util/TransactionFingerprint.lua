--!strict

local CanonicalValue = require(script.Parent.CanonicalValue)

local TransactionFingerprint = {}

function TransactionFingerprint.fromRequest(request: any): string
	return CanonicalValue.encode({
		transactionDefinitionId = request.transactionDefinitionId,
		intentDefinitionId = request.intentDefinitionId,
		actorUserId = request.actorUserId,
		payload = request.payload,
	})
end

return table.freeze(TransactionFingerprint)
