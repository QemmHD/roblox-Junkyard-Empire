--!strict

local facts = table.freeze({
	table.freeze({ factDefinitionId = "vehicle_identity", displayNameKey = "inspection.fact.vehicle_identity" }),
	table.freeze({ factDefinitionId = "basic_condition", displayNameKey = "inspection.fact.basic_condition" }),
	table.freeze({ factDefinitionId = "vehicle_mileage", displayNameKey = "inspection.fact.vehicle_mileage" }),
	table.freeze({ factDefinitionId = "source_history", displayNameKey = "inspection.fact.source_history" }),
	table.freeze({ factDefinitionId = "estimated_value", displayNameKey = "inspection.fact.estimated_value" }),
	table.freeze({ factDefinitionId = "component_inventory", displayNameKey = "inspection.fact.component_inventory" }),
	table.freeze({ factDefinitionId = "component_mechanical_health", displayNameKey = "inspection.fact.component_mechanical_health" }),
	table.freeze({ factDefinitionId = "component_origin", displayNameKey = "inspection.fact.component_origin" }),
	table.freeze({ factDefinitionId = "component_collector_identity", displayNameKey = "inspection.fact.component_collector_identity" }),
})

local actions = table.freeze({
	table.freeze({
		actionDefinitionId = "inspection_walkaround",
		displayNameKey = "inspection.action.walkaround",
		requiredActionDefinitionIds = table.freeze({}),
		revealFactDefinitionIds = table.freeze({ "vehicle_identity", "basic_condition" }),
	}),
	table.freeze({
		actionDefinitionId = "inspection_odometer_check",
		displayNameKey = "inspection.action.odometer_check",
		requiredActionDefinitionIds = table.freeze({ "inspection_walkaround" }),
		revealFactDefinitionIds = table.freeze({ "vehicle_mileage" }),
	}),
	table.freeze({
		actionDefinitionId = "inspection_source_research",
		displayNameKey = "inspection.action.source_research",
		requiredActionDefinitionIds = table.freeze({ "inspection_walkaround" }),
		revealFactDefinitionIds = table.freeze({ "source_history" }),
	}),
	table.freeze({
		actionDefinitionId = "inspection_market_reference",
		displayNameKey = "inspection.action.market_reference",
		requiredActionDefinitionIds = table.freeze({ "inspection_walkaround" }),
		revealFactDefinitionIds = table.freeze({ "estimated_value" }),
	}),
	table.freeze({
		actionDefinitionId = "inspection_component_survey",
		displayNameKey = "inspection.action.component_survey",
		requiredActionDefinitionIds = table.freeze({ "inspection_walkaround" }),
		revealFactDefinitionIds = table.freeze({ "component_inventory", "component_mechanical_health" }),
	}),
	table.freeze({
		actionDefinitionId = "inspection_serial_verification",
		displayNameKey = "inspection.action.serial_verification",
		requiredActionDefinitionIds = table.freeze({ "inspection_component_survey" }),
		revealFactDefinitionIds = table.freeze({ "component_origin" }),
	}),
	table.freeze({
		actionDefinitionId = "inspection_collector_measurement",
		displayNameKey = "inspection.action.collector_measurement",
		requiredActionDefinitionIds = table.freeze({ "inspection_serial_verification" }),
		revealFactDefinitionIds = table.freeze({ "component_collector_identity" }),
	}),
})

return table.freeze({
	SchemaVersion = 1,
	Facts = facts,
	Actions = actions,
	NotablePartTagDefinitionIds = table.freeze({
		rare_factory_variant = true,
	}),
})
