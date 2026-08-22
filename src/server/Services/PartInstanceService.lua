--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local DeterministicRng = require(Shared.Util.DeterministicRng)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local PartDefinitionValidator = require(Shared.Validation.PartDefinitionValidator)
local PartRecordValidator = require(Shared.Validation.PartRecordValidator)
local IdService = require(script.Parent.IdService)

local PartInstanceService = {}

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

function PartInstanceService.create(definition: any, input: any)
	local definitionValidation = PartDefinitionValidator.validate(definition)
	if not definitionValidation.ok then return definitionValidation end
	if type(input) ~= "table" or not ValueValidator.isNonNegativeInteger(input.seed)
		or not Id.isDefinitionId(input.instanceKey)
		or not ValueValidator.isNonNegativeInteger(input.timestamp)
		or not ValueValidator.isNonNegativeInteger(input.ownerUserId) or input.ownerUserId <= 0 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_instance.input")
	end
	local namespace = "part_instance:" .. definition.definitionId .. ":" .. input.instanceKey
	local historyId = IdService.newDeterministicUniqueId("history", input.seed, namespace .. ":created")
	local record = {
		schemaVersion = 2,
		uid = IdService.newDeterministicUniqueId("part", input.seed, namespace),
		definitionId = definition.definitionId,
		contentVersion = definition.contentVersion,
		categoryDefinitionId = definition.categoryDefinitionId,
		originalFloat = input.originalFloat,
		wearSeed = DeterministicRng.deriveSeed(input.seed, namespace .. ":wear"),
		wearPatternSeed = DeterministicRng.deriveSeed(input.seed, namespace .. ":pattern"),
		mechanicalHealth = input.mechanicalHealth,
		configurationDefinitionId = input.configurationDefinitionId,
		originalityType = input.originalityType,
		matchingNumbers = input.matchingNumbers,
		originalVehicleId = input.originalVehicleId,
		originalVehicleSerial = input.originalVehicleSerial,
		restoration = { state = "Untouched", visualQuality = 0, historyEventIds = {} },
		discovery = { discoveredAt = nil, originalDiscovererUserId = nil },
		provenance = { tagDefinitionIds = copy(input.provenanceTagDefinitionIds or {}), historyEventIds = { historyId } },
		marketData = { lastSalePrice = nil, highestSalePrice = nil, previousOwnerCount = 0, auctionCount = 0 },
		value = { currencyDefinitionId = "cash", lastEstimatedAmount = nil, valuedAt = input.timestamp },
		location = copy(input.location),
		lockedByOperationId = nil,
		createdAt = input.timestamp,
		updatedAt = input.timestamp,
	}
	local validation = PartRecordValidator.validateAgainstDefinition(record, definition)
	if not validation.ok then return validation end
	return Result.ok(record)
end

function PartInstanceService.validateMutation(previous: any, nextRecord: any, definition: any)
	local previousValidation = PartRecordValidator.validateAgainstDefinition(previous, definition)
	if not previousValidation.ok then return previousValidation end
	local nextValidation = PartRecordValidator.validateAgainstDefinition(nextRecord, definition)
	if not nextValidation.ok then return nextValidation end
	for _, fieldName in {
		"uid", "definitionId", "contentVersion", "categoryDefinitionId", "originalFloat",
		"wearSeed", "wearPatternSeed", "originalityType", "matchingNumbers",
		"originalVehicleId", "originalVehicleSerial", "createdAt",
	} do
		if previous[fieldName] ~= nextRecord[fieldName] then
			return Result.err(ErrorCodes.CONFLICT, "error.part_instance.immutable_field")
		end
	end
	return Result.ok(nextRecord)
end

return table.freeze(PartInstanceService)
