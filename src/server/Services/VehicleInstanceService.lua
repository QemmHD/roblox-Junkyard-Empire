--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local DeterministicRng = require(Shared.Util.DeterministicRng)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local VehicleDefinitionValidator = require(Shared.Validation.VehicleDefinitionValidator)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)
local IdService = require(script.Parent.IdService)

local VehicleInstanceService = {}

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

function VehicleInstanceService.create(definition: any, input: any)
	local definitionValidation = VehicleDefinitionValidator.validate(definition)
	if not definitionValidation.ok then return definitionValidation end
	if type(input) ~= "table"
		or not ValueValidator.isNonNegativeInteger(input.seed)
		or not ValueValidator.isNonNegativeInteger(input.timestamp)
		or not ValueValidator.isNonNegativeInteger(input.ownerUserId) or input.ownerUserId <= 0
		or not Id.isDefinitionId(input.sourceDefinitionId)
		or not Id.isDefinitionId(input.sourceRegionDefinitionId)
		or not Id.isDefinitionId(input.trimDefinitionId)
		or not ValueValidator.isNonNegativeInteger(input.productionYear)
		or input.productionYear < definition.productionYearMinimum
		or input.productionYear > definition.productionYearMaximum then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.vehicle_instance.input")
	end

	local serialRng = DeterministicRng.new(input.seed, "vehicle_serial:" .. definition.definitionId)
	local vehicleId = IdService.newDeterministicUniqueId("veh", input.seed, "vehicle_instance:" .. definition.definitionId)
	local historyId = IdService.newDeterministicUniqueId("history", input.seed, "vehicle_created:" .. definition.definitionId)
	local vehicleSerial = string.format("IM-%04d-%06X", input.productionYear, serialRng:nextInteger(0, 0xffffff))
	local record = {
		schemaVersion = 2,
		uid = vehicleId,
		definitionId = definition.definitionId,
		contentVersion = definition.contentVersion,
		generationSeed = input.seed,
		vehicleHistorySeed = input.vehicleHistorySeed or DeterministicRng.deriveSeed(input.seed, "vehicle_history"),
		vehicleSerial = vehicleSerial,
		state = input.state or "Candidate",
		ownerUserId = input.ownerUserId,
		configuration = { trimDefinitionId = input.trimDefinitionId, optionDefinitionIds = copy(input.optionDefinitionIds or {}) },
		acquisition = {
			sourceDefinitionId = input.sourceDefinitionId,
			sourceRegionDefinitionId = input.sourceRegionDefinitionId,
			acquiredAt = input.acquiredAt or 0,
			operationId = input.operationId,
		},
		condition = copy(input.condition),
		mileage = input.mileage,
		originality = input.originality,
		colors = {
			originalColorDefinitionId = input.originalColorDefinitionId,
			currentColorDefinitionId = input.currentColorDefinitionId or input.originalColorDefinitionId,
		},
		matchingNumbersPotential = input.matchingNumbersPotential,
		installedPartIds = copy(input.installedPartIds or {}),
		removedPartHistory = {},
		discoveries = { revealedTraitDefinitionIds = {} },
		restoration = { state = "Untouched", completedRepairDefinitionIds = {}, historyEventIds = {} },
		customization = { appliedDefinitionIds = {} },
		valuation = {
			currencyDefinitionId = input.currencyDefinitionId or "cash",
			estimatedMinimum = input.estimatedMinimum,
			estimatedMaximum = input.estimatedMaximum,
			valuedAt = input.timestamp,
		},
		provenance = {
			tagDefinitionIds = copy(input.provenanceTagDefinitionIds or {}),
			historyEventIds = { historyId },
			originalDiscovererUserId = nil,
			discoveredAt = nil,
		},
		marketData = { lastSalePrice = nil, highestSalePrice = nil, previousOwnerCount = 0, auctionCount = 0 },
		lockedByOperationId = nil,
		createdAt = input.timestamp,
		updatedAt = input.timestamp,
	}
	local validation = VehicleRecordValidator.validate(record)
	if not validation.ok then return validation end
	return Result.ok(record)
end

return table.freeze(VehicleInstanceService)
