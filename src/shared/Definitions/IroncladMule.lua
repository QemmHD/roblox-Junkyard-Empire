--!strict

local IroncladMule = {
	DefinitionId = "ironclad_mule_01",
	TrimDefinitionId = "ironclad_mule_utility_trim",
	SourceDefinitionId = "starter_yard_source",
	ContentVersion = 2,
	SystemOwnerUserId = 1,
	AcquisitionPrice = 1200,
	StartingCash = 2500,
	VehicleCapacity = 1,
	FaultDefinitionIds = table.freeze({
		"starter_motor_wear",
		"battery_drain_fault",
	}),
	PositiveTraitDefinitionIds = table.freeze({
		"factory_tow_package",
		"low_owner_history",
	}),
}

return table.freeze(IroncladMule)
