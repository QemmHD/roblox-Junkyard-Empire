--!strict

export type OriginalityType =
	"FactoryOriginal"
	| "PeriodCorrect"
	| "OEMReplacement"
	| "Reproduction"
	| "Aftermarket"
	| "Custom"

export type RestorationState =
	"Untouched"
	| "Cleaned"
	| "Repaired"
	| "Restored"
	| "ProfessionallyRestored"
	| "OverRestored"
	| "Modified"

local PartTypes = {}

PartTypes.OriginalityTypes = table.freeze({
	FactoryOriginal = "FactoryOriginal",
	PeriodCorrect = "PeriodCorrect",
	OEMReplacement = "OEMReplacement",
	Reproduction = "Reproduction",
	Aftermarket = "Aftermarket",
	Custom = "Custom",
})

PartTypes.RestorationStates = table.freeze({
	Untouched = "Untouched",
	Cleaned = "Cleaned",
	Repaired = "Repaired",
	Restored = "Restored",
	ProfessionallyRestored = "ProfessionallyRestored",
	OverRestored = "OverRestored",
	Modified = "Modified",
})

function PartTypes.isOriginalityType(value: any): boolean
	return type(value) == "string" and PartTypes.OriginalityTypes[value] ~= nil
end

function PartTypes.isRestorationState(value: any): boolean
	return type(value) == "string" and PartTypes.RestorationStates[value] ~= nil
end

return table.freeze(PartTypes)
