--!strict

return table.freeze({
	schemaVersion = 1,
	definitionId = "ironclad_mule_engine_block_01",
	contentVersion = 1,
	displayNameKey = "part.ironclad_mule.engine_block.name",
	categoryDefinitionId = "engine",
	compatibleVehicleDefinitionIds = table.freeze({ "ironclad_mule_01" }),
	compatibleSlotDefinitionIds = table.freeze({ "engine_slot" }),
	minFloat = 0,
	maxFloat = 0.92,
	baseValue = 700,
	resaleFloor = 90,
	partSignificance = 1,
	collectorDemand = 0.78,
	matchingNumbersEligible = true,
	allowedOriginalityTypes = table.freeze({ "FactoryOriginal", "PeriodCorrect", "OEMReplacement", "Aftermarket" }),
	tags = table.freeze({ serialized_component = true, powertrain = true }),
})
