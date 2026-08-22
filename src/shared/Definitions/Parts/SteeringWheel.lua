--!strict

return table.freeze({
	schemaVersion = 1,
	definitionId = "ironclad_mule_steering_wheel_01",
	contentVersion = 1,
	displayNameKey = "part.ironclad_mule.steering_wheel.name",
	categoryDefinitionId = "interior",
	compatibleVehicleDefinitionIds = table.freeze({ "ironclad_mule_01" }),
	compatibleSlotDefinitionIds = table.freeze({ "steering_wheel_slot" }),
	minFloat = 0.005,
	maxFloat = 0.88,
	baseValue = 145,
	resaleFloor = 18,
	partSignificance = 0.38,
	collectorDemand = 0.48,
	matchingNumbersEligible = false,
	allowedOriginalityTypes = table.freeze({ "FactoryOriginal", "PeriodCorrect", "OEMReplacement", "Reproduction", "Aftermarket", "Custom" }),
	tags = table.freeze({ interior = true, touch_point = true }),
})
