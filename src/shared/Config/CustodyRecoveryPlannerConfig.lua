--!strict

local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)

local CustodyRecoveryPlannerConfig = {
	Version = 1,
	MaxOperationsPerRun = 64,
	MaxAttemptsPerOperation = 3,
	MaxReports = 64,
	MaxQuarantineEntries = 64,
	RetryableCodes = table.freeze({
		[ErrorCodes.PERSISTENCE_UNAVAILABLE] = true,
		[ErrorCodes.RECOVERY_REQUIRED] = true,
		[ErrorCodes.INTERNAL_FAILURE] = true,
		[ErrorCodes.RATE_LIMITED] = true,
	}),
}

return table.freeze(CustodyRecoveryPlannerConfig)
