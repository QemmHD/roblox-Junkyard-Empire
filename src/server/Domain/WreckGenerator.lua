--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local IroncladMule = require(Shared.Definitions.IroncladMule)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)

local WreckGenerator = {}

local MAX_SEED = 2_000_000_000

local function step(seed: number, salt: number, modulus: number): number
	return (seed * 48271 + salt * 69621 + 12345) % modulus
end

local function deterministicId(prefix: string, seed: number, salt: number): string
	return string.format(
		"%s_%08x-%04x-4%03x-8%03x-%06x%06x",
		prefix,
		step(seed, salt, 0x7fffffff),
		step(seed, salt + 1, 0xffff),
		step(seed, salt + 2, 0xfff),
		step(seed, salt + 3, 0xfff),
		step(seed, salt + 4, 0xffffff),
		step(seed, salt + 5, 0xffffff)
	)
end

local function condition(seed: number, salt: number, minimum: number, spread: number): number
	return (minimum + step(seed, salt, spread + 1)) / 100
end

function WreckGenerator.generate(seed: any, timestamp: any)
	if not ValueValidator.isNonNegativeInteger(seed) or seed > MAX_SEED
		or not ValueValidator.isNonNegativeInteger(timestamp) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.wreck.generation_input")
	end

	local faultIndex = step(seed, 10, #IroncladMule.FaultDefinitionIds) + 1
	local positiveIndex = step(seed, 20, #IroncladMule.PositiveTraitDefinitionIds) + 1
	local record = {
		schemaVersion = 1,
		uid = deterministicId("veh", seed, 100),
		definitionId = IroncladMule.DefinitionId,
		contentVersion = IroncladMule.ContentVersion,
		generationSeed = seed,
		state = "Candidate",
		ownerUserId = IroncladMule.SystemOwnerUserId,
		configuration = {
			trimDefinitionId = IroncladMule.TrimDefinitionId,
			optionDefinitionIds = {},
		},
		acquisition = {
			sourceDefinitionId = IroncladMule.SourceDefinitionId,
			acquiredAt = 0,
			operationId = nil,
		},
		condition = {
			body = condition(seed, 30, 25, 30),
			powertrain = condition(seed, 40, 30, 30),
			interior = condition(seed, 50, 25, 35),
		},
		mileage = 80_000 + step(seed, 60, 120_001),
		originality = condition(seed, 70, 60, 30),
		installedPartIds = {},
		discoveries = { revealedTraitDefinitionIds = {} },
		restoration = { completedRepairDefinitionIds = {} },
		customization = { appliedDefinitionIds = {} },
		valuation = {
			currencyDefinitionId = "cash",
			estimatedMinimum = 700,
			estimatedMaximum = 1900,
			valuedAt = timestamp,
		},
		provenance = {
			tagDefinitionIds = { generated_wreck = true },
			historyEventIds = { deterministicId("history", seed, 200) },
		},
		createdAt = timestamp,
		updatedAt = timestamp,
	}

	local validation = VehicleRecordValidator.validate(record)
	if not validation.ok then
		return validation
	end

	return Result.ok({
		record = record,
		askingPrice = IroncladMule.AcquisitionPrice,
		faultDefinitionId = IroncladMule.FaultDefinitionIds[faultIndex],
		positiveTraitDefinitionId = IroncladMule.PositiveTraitDefinitionIds[positiveIndex],
	})
end

return table.freeze(WreckGenerator)
