--!strict

local RecoveryPartLoopConfig = {
	SchemaVersion = 1,
	DeliveryFromState = "InTransit",
	DeliveryToState = "Stored",
	VehicleDiscoveryActionDefinitionId = "inspection_walkaround",
	PartDiscoveryActionDefinitionId = "inspection_component_survey",
}

return table.freeze(RecoveryPartLoopConfig)
