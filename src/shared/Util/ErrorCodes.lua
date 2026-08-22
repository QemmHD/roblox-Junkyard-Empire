--!strict

local ErrorCodes = {
	VALIDATION_FAILED = "VALIDATION_FAILED",
	UNAUTHORIZED = "UNAUTHORIZED",
	INVALID_STATE = "INVALID_STATE",
	NOT_FOUND = "NOT_FOUND",
	CONFLICT = "CONFLICT",
	RATE_LIMITED = "RATE_LIMITED",
	PERSISTENCE_UNAVAILABLE = "PERSISTENCE_UNAVAILABLE",
	INTERNAL_FAILURE = "INTERNAL_FAILURE",
	DUPLICATE_OPERATION = "DUPLICATE_OPERATION",
	MIGRATION_REQUIRED = "MIGRATION_REQUIRED",
	SCHEMA_UNSUPPORTED = "SCHEMA_UNSUPPORTED",
	UNKNOWN_EVENT_VERSION = "UNKNOWN_EVENT_VERSION",
}

local knownCodes: {[string]: boolean} = {}
for _, code in ErrorCodes do
	knownCodes[code] = true
end

function ErrorCodes.isKnown(code: string): boolean
	return knownCodes[code] == true
end

return table.freeze(ErrorCodes)

