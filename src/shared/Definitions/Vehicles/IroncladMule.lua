--!strict

local definition = {
	schemaVersion = 1,
	definitionId = "ironclad_mule_01",
	contentVersion = 3,
	displayNameKey = "vehicle.ironclad_mule.name",
	manufacturerDefinitionId = "ironclad_motors",
	bodyStyleDefinitionId = "compact_pickup",
	productionYearMinimum = 1978,
	productionYearMaximum = 1986,
	baseValue = 1450,
	conditionZoneDefinitionIds = table.freeze({
		"structural",
		"exterior",
		"interior",
		"powertrain",
		"running_gear",
		"electrical",
	}),
	trimDefinitionIds = table.freeze({
		"ironclad_mule_utility_trim",
		"ironclad_mule_fleet_trim",
		"ironclad_mule_survivor_trim",
	}),
	colorDefinitionIds = table.freeze({
		"oxide_red",
		"workshop_green",
		"fleet_cream",
		"industrial_blue",
	}),
	partSlots = table.freeze({
		table.freeze({ slotDefinitionId = "engine_slot", categoryDefinitionId = "engine", defaultPartDefinitionId = "ironclad_mule_engine_block_01", required = true, matchingNumbersEligible = true }),
		table.freeze({ slotDefinitionId = "transmission_slot", categoryDefinitionId = "transmission", defaultPartDefinitionId = "ironclad_mule_transmission_01", required = true, matchingNumbersEligible = true }),
		table.freeze({ slotDefinitionId = "differential_slot", categoryDefinitionId = "differential", defaultPartDefinitionId = "ironclad_mule_differential_01", required = true, matchingNumbersEligible = true }),
		table.freeze({ slotDefinitionId = "starter_slot", categoryDefinitionId = "electrical", defaultPartDefinitionId = "ironclad_mule_starter_01", required = true, matchingNumbersEligible = false }),
		table.freeze({ slotDefinitionId = "wheel_front_left", categoryDefinitionId = "wheel", defaultPartDefinitionId = "ironclad_mule_steel_wheel_01", required = true, matchingNumbersEligible = false }),
		table.freeze({ slotDefinitionId = "wheel_front_right", categoryDefinitionId = "wheel", defaultPartDefinitionId = "ironclad_mule_steel_wheel_01", required = true, matchingNumbersEligible = false }),
		table.freeze({ slotDefinitionId = "wheel_rear_left", categoryDefinitionId = "wheel", defaultPartDefinitionId = "ironclad_mule_steel_wheel_01", required = true, matchingNumbersEligible = false }),
		table.freeze({ slotDefinitionId = "wheel_rear_right", categoryDefinitionId = "wheel", defaultPartDefinitionId = "ironclad_mule_steel_wheel_01", required = true, matchingNumbersEligible = false }),
		table.freeze({ slotDefinitionId = "steering_wheel_slot", categoryDefinitionId = "interior", defaultPartDefinitionId = "ironclad_mule_steering_wheel_01", required = true, matchingNumbersEligible = false }),
	}),
	faultDefinitionIds = table.freeze({
		"starter_motor_wear",
		"battery_drain_fault",
	}),
	positiveTraitDefinitionIds = table.freeze({
		"factory_tow_package",
		"low_owner_history",
	}),
	tags = table.freeze({
		commercial_vehicle = true,
		starter_family = true,
	}),
}

return table.freeze(definition)
