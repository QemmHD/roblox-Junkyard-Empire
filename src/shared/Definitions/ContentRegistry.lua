--!strict

local vehiclesFolder = script.Parent.Vehicles
local partsFolder = script.Parent.Parts

local IroncladMule = require(vehiclesFolder.IroncladMule)
local partDefinitions = {
	require(partsFolder.EngineBlock),
	require(partsFolder.Transmission),
	require(partsFolder.Differential),
	require(partsFolder.StarterMotor),
	require(partsFolder.SteelWheel),
	require(partsFolder.SteeringWheel),
}

local vehicles = {
	[IroncladMule.definitionId] = IroncladMule,
}
local parts = {}
for _, definition in partDefinitions do
	parts[definition.definitionId] = definition
end

return table.freeze({
	vehicles = table.freeze(vehicles),
	parts = table.freeze(parts),
})
