--!strict

return table.freeze({
	schemaVersion = 1,
	definitionId = "ironclad_mule_starter_01",
	contentVersion = 1,
	displayNameKey = "part.ironclad_mule.starter.name",
	categoryDefinitionId = "electrical",
	compatibleVehicleDefinitionIds = table.freeze({ "ironclad_mule_01" }),
	compatibleSlotDefinitionIds = table.freeze({ "starter_slot" }),
	minFloat = 0.06,
	maxFloat = 0.82,
	baseValue = 95,
	resaleFloor = 12,
	partSignificance = 0.28,
	collectorDemand = 0.18,
	matchingNumbersEligible = false,
	allowedOriginalityTypes = table.freeze({ "FactoryOriginal", "PeriodCorrect", "OEMReplacement", "Reproduction", "Aftermarket" }),
	tags = table.freeze({ electrical = true, service_component = true }),
})
