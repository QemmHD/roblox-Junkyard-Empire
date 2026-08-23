--!strict

export type RecoveryEntryStatus = "Recovered" | "Replayed" | "Deferred" | "Quarantined"

export type RecoveryReportEntry = {
	operationId: string,
	status: RecoveryEntryStatus,
	attempted: boolean,
	attemptCount: number,
	code: string?,
	messageKey: string?,
}

export type StartupRecoveryReport = {
	schemaVersion: number,
	runId: string,
	leaseEpoch: number,
	startedAt: number,
	completedAt: number,
	clockDegraded: boolean,
	cancelled: boolean,
	operationBudget: number,
	cursorBeforeOperationId: string?,
	cursorAfterOperationId: string?,
	listedCount: number,
	consideredCount: number,
	attemptedCount: number,
	recoveredCount: number,
	replayedCount: number,
	deferredCount: number,
	quarantinedCount: number,
	skippedQuarantinedCount: number,
	remainingCount: number,
	entries: {RecoveryReportEntry},
}

export type QuarantineRecord = {
	schemaVersion: number,
	operationId: string,
	attemptCount: number,
	code: string,
	messageKey: string,
	quarantinedAt: number,
}

local CustodyRecoveryPlannerTypes = {
	CURRENT_SCHEMA_VERSION = 2,
	QUARANTINE_SCHEMA_VERSION = 1,
	Statuses = table.freeze({
		Recovered = "Recovered",
		Replayed = "Replayed",
		Deferred = "Deferred",
		Quarantined = "Quarantined",
	}),
}

function CustodyRecoveryPlannerTypes.isStatus(value: any): boolean
	return type(value) == "string" and CustodyRecoveryPlannerTypes.Statuses[value] ~= nil
end

return table.freeze(CustodyRecoveryPlannerTypes)
