--!strict

local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Result = require(script.Parent.Parent.Util.Result)
local PartDefinitionValidator = require(script.Parent.PartDefinitionValidator)
local VehicleDefinitionValidator = require(script.Parent.VehicleDefinitionValidator)

local ContentRegistryValidator = {}

local function contains(values: {string}, expected: string): boolean
	for _, value in values do
		if value == expected then return true end
	end
	return false
end

function ContentRegistryValidator.validate(registry: any)
	if type(registry) ~= "table" or type(registry.vehicles) ~= "table" or type(registry.parts) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.content_registry.type")
	end

	local definitionIds = {}
	local vehicleCount = 0
	local partCount = 0
	for key, definition in registry.vehicles do
		local validation = VehicleDefinitionValidator.validate(definition)
		if not validation.ok or key ~= definition.definitionId or definitionIds[key] then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.content_registry.vehicle")
		end
		definitionIds[key] = true
		vehicleCount += 1
	end
	for key, definition in registry.parts do
		local validation = PartDefinitionValidator.validate(definition)
		if not validation.ok or key ~= definition.definitionId or definitionIds[key] then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.content_registry.part")
		end
		definitionIds[key] = true
		partCount += 1
	end
	if vehicleCount == 0 or partCount == 0 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.content_registry.empty")
	end

	for vehicleId, vehicle in registry.vehicles do
		for _, slot in vehicle.partSlots do
			local part = registry.parts[slot.defaultPartDefinitionId]
			if part == nil
				or not contains(part.compatibleVehicleDefinitionIds, vehicleId)
				or not contains(part.compatibleSlotDefinitionIds, slot.slotDefinitionId)
				or part.categoryDefinitionId ~= slot.categoryDefinitionId
				or (slot.matchingNumbersEligible and not part.matchingNumbersEligible) then
				return Result.err(ErrorCodes.VALIDATION_FAILED, "error.content_registry.slot_reference")
			end
		end
	end
	for _, part in registry.parts do
		for _, vehicleId in part.compatibleVehicleDefinitionIds do
			if registry.vehicles[vehicleId] == nil then
				return Result.err(ErrorCodes.VALIDATION_FAILED, "error.content_registry.vehicle_reference")
			end
		end
	end

	return Result.ok({ vehicleCount = vehicleCount, partCount = partCount })
end

return table.freeze(ContentRegistryValidator)
