--!strict

return table.freeze({
	schemaVersion = 1,
	definitionId = "ironclad_mule_differential_01",
	contentVersion = 1,
	displayNameKey = "part.ironclad_mule.differential.name",
	categoryDefinitionId = "differential",
	compatibleVehicleDefinitionIds = table.freeze({ "ironclad_mule_01" }),
	compatibleSlotDefinitionIds = table.freeze({ "differential_slot" }),
	minFloat = 0.04,
	maxFloat = 0.98,
	baseValue = 320,
	resaleFloor = 50,
	partSignificance = 0.7,
	collectorDemand = 0.55,
	matchingNumbersEligible = true,
	allowedOriginalityTypes = table.freeze({ "FactoryOriginal", "PeriodCorrect", "OEMReplacement", "Aftermarket" }),
	tags = table.freeze({ serialized_component = true, running_gear = true }),
})
