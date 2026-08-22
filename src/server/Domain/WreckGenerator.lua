--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local IroncladMule = require(Shared.Definitions.IroncladMule)
local DeterministicRng = require(Shared.Util.DeterministicRng)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local VehicleInstanceService = require(script.Parent.Parent.Services.VehicleInstanceService)

local WreckGenerator = {}
local MAX_SEED = 2_000_000_000

local function clamp(value: number, minimum: number, maximum: number): number
	return math.max(minimum, math.min(maximum, value))
end

function WreckGenerator.generate(seed: any, timestamp: any)
	if not ValueValidator.isNonNegativeInteger(seed) or seed > MAX_SEED
		or not ValueValidator.isNonNegativeInteger(timestamp) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck.generation_input")
	end

	local definition = ContentRegistry.vehicles[IroncladMule.DefinitionId]
	if definition == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.wreck.definition_missing") end
	local rng = DeterministicRng.new(seed, "wreck:" .. definition.definitionId)
	local baseCondition = rng:nextInteger(30, 50) / 100
	local condition = {}
	for _, zoneDefinitionId in definition.conditionZoneDefinitionIds do
		local zoneRng = rng:fork("condition:" .. zoneDefinitionId)
		condition[zoneDefinitionId] = clamp(baseCondition + zoneRng:nextInteger(0, 20) / 100 - 0.1, 0.2, 0.7)
	end
	local productionYear = rng:nextInteger(definition.productionYearMinimum, definition.productionYearMaximum)
	local colorDefinitionId = definition.colorDefinitionIds[rng:nextInteger(1, #definition.colorDefinitionIds)]
	local created = VehicleInstanceService.create(definition, {
		seed = seed,
		timestamp = timestamp,
		ownerUserId = IroncladMule.SystemOwnerUserId,
		state = "Candidate",
		sourceDefinitionId = IroncladMule.SourceDefinitionId,
		sourceRegionDefinitionId = IroncladMule.SourceRegionDefinitionId,
		trimDefinitionId = IroncladMule.TrimDefinitionId,
		productionYear = productionYear,
		condition = condition,
		mileage = rng:nextInteger(80_000, 200_000),
		originality = rng:nextInteger(60, 90) / 100,
		originalColorDefinitionId = colorDefinitionId,
		matchingNumbersPotential = rng:nextBoolean(0.35),
		estimatedMinimum = 700,
		estimatedMaximum = 1900,
		provenanceTagDefinitionIds = { generated_wreck = true },
	})
	if not created.ok then return created end

	local faultRng = rng:fork("hidden_fault")
	local positiveRng = rng:fork("positive_trait")
	return Result.ok({
		record = created.value,
		askingPrice = IroncladMule.AcquisitionPrice,
		faultDefinitionId = IroncladMule.FaultDefinitionIds[faultRng:nextInteger(1, #IroncladMule.FaultDefinitionIds)],
		positiveTraitDefinitionId = IroncladMule.PositiveTraitDefinitionIds[positiveRng:nextInteger(1, #IroncladMule.PositiveTraitDefinitionIds)],
	})
end

return table.freeze(WreckGenerator)
