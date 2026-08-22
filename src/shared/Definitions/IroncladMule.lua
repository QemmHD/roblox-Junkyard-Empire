--!strict

local definition = require(script.Parent.Vehicles.IroncladMule)

-- Compatibility view for the already-validated acquisition prototype. New
-- foundation code consumes the typed definition through ContentRegistry.
local IroncladMule = {
	DefinitionId = definition.definitionId,
	TrimDefinitionId = definition.trimDefinitionIds[1],
	SourceDefinitionId = "starter_yard_source",
	SourceRegionDefinitionId = "starter_region",
	ContentVersion = definition.contentVersion,
	SystemOwnerUserId = 1,
	AcquisitionPrice = 1200,
	StartingCash = 2500,
	VehicleCapacity = 1,
	FaultDefinitionIds = definition.faultDefinitionIds,
	PositiveTraitDefinitionIds = definition.positiveTraitDefinitionIds,
}

return table.freeze(IroncladMule)
