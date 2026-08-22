--!strict

return table.freeze({
	schemaVersion = 1,
	definitionId = "ironclad_mule_transmission_01",
	contentVersion = 1,
	displayNameKey = "part.ironclad_mule.transmission.name",
	categoryDefinitionId = "transmission",
	compatibleVehicleDefinitionIds = table.freeze({ "ironclad_mule_01" }),
	compatibleSlotDefinitionIds = table.freeze({ "transmission_slot" }),
	minFloat = 0.025,
	maxFloat = 0.95,
	baseValue = 480,
	resaleFloor = 65,
	partSignificance = 0.82,
	collectorDemand = 0.62,
	matchingNumbersEligible = true,
	allowedOriginalityTypes = table.freeze({ "FactoryOriginal", "PeriodCorrect", "OEMReplacement", "Aftermarket" }),
	tags = table.freeze({ serialized_component = true, powertrain = true }),
})
