--!strict

return table.freeze({
	schemaVersion = 1,
	definitionId = "ironclad_mule_steel_wheel_01",
	contentVersion = 1,
	displayNameKey = "part.ironclad_mule.steel_wheel.name",
	categoryDefinitionId = "wheel",
	compatibleVehicleDefinitionIds = table.freeze({ "ironclad_mule_01" }),
	compatibleSlotDefinitionIds = table.freeze({ "wheel_front_left", "wheel_front_right", "wheel_rear_left", "wheel_rear_right" }),
	minFloat = 0,
	maxFloat = 1,
	baseValue = 80,
	resaleFloor = 10,
	partSignificance = 0.22,
	collectorDemand = 0.3,
	matchingNumbersEligible = false,
	allowedOriginalityTypes = table.freeze({ "FactoryOriginal", "PeriodCorrect", "OEMReplacement", "Reproduction", "Aftermarket", "Custom" }),
	tags = table.freeze({ exterior = true, set_collectible = true }),
})
