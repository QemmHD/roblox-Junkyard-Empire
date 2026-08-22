--!strict

local RecoveryPresentationTypes = {}

RecoveryPresentationTypes.Stages = table.freeze({
	Idle = "Idle",
	Committed = "Committed",
	Revealing = "Revealing",
	Delivering = "Delivering",
	AwaitingDisposition = "AwaitingDisposition",
})

local allowedTransitions = {
	Idle = { Committed = true },
	Committed = { Revealing = true, AwaitingDisposition = true },
	Revealing = { Delivering = true, AwaitingDisposition = true },
	Delivering = { AwaitingDisposition = true },
	AwaitingDisposition = { Idle = true },
}

function RecoveryPresentationTypes.isValidStage(stage: any): boolean
	return type(stage) == "string" and allowedTransitions[stage] ~= nil
end

function RecoveryPresentationTypes.canTransition(fromStage: string, toStage: string): boolean
	local transitions = allowedTransitions[fromStage]
	return transitions ~= nil and transitions[toStage] == true
end

return table.freeze(RecoveryPresentationTypes)
