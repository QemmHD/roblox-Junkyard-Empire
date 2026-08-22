--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local RecoveryRarityTypes = require(Shared.Types.RecoveryRarityTypes)
local RecoveryResultTypes = require(Shared.Types.RecoveryResultTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local DeterministicRng = require(Shared.Util.DeterministicRng)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local RecoveryResultValidator = require(Shared.Validation.RecoveryResultValidator)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)
local PartGenerationService = require(script.Parent.PartGenerationService)
local ProvenanceEventFactory = require(script.Parent.ProvenanceEventFactory)
local RecoveryRollService = require(script.Parent.RecoveryRollService)
local SalvageGuaranteeService = require(script.Parent.SalvageGuaranteeService)
local VehicleInstanceService = require(script.Parent.VehicleInstanceService)

local RecoveryGenerationService = {}

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

function RecoveryGenerationService.generate(pool: any, input: any, registry: any)
	if type(input) ~= "table" or not Id.isOperationId(input.operationId)
		or not ValueValidator.isNonNegativeInteger(input.playerUserId) or input.playerUserId <= 0
		or not ValueValidator.isNonNegativeInteger(input.seed)
		or not ValueValidator.isNonNegativeInteger(input.timestamp) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_generation.input")
	end
	local guaranteeState = input.guaranteeState or SalvageGuaranteeService.createState()
	local rolled = RecoveryRollService.rollBlueprint(pool, input.seed, registry, guaranteeState)
	if not rolled.ok then return rolled end
	local blueprint = rolled.value.blueprint
	local recordSeed = DeterministicRng.deriveSeed(input.seed, string.format("wreck_record:%s:v%d", pool.poolId, pool.version))
	local originalPartCount = blueprint.preliminaryValue.originalPartCount
	local partCount = blueprint.preliminaryValue.partCount
	local vehicleCreated = VehicleInstanceService.create(blueprint.vehicleDefinition, {
		seed = recordSeed,
		timestamp = input.timestamp,
		ownerUserId = input.playerUserId,
		state = "InTransit",
		sourceDefinitionId = pool.poolId,
		sourceRegionDefinitionId = pool.sourceRegionDefinitionId,
		trimDefinitionId = blueprint.trim.trimDefinitionId,
		productionYear = blueprint.productionYear,
		condition = blueprint.condition,
		mileage = blueprint.mileage,
		originality = if partCount > 0 then originalPartCount / partCount else 0,
		originalColorDefinitionId = blueprint.colorDefinitionId,
		matchingNumbersPotential = blueprint.preliminaryValue.matchingPartCount > 0,
		acquiredAt = input.timestamp,
		operationId = input.operationId,
		estimatedMinimum = blueprint.preliminaryValue.estimatedMinimum,
		estimatedMaximum = blueprint.preliminaryValue.estimatedMaximum,
		provenanceTagDefinitionIds = {
			[blueprint.history.historyDefinitionId] = true,
			["source_" .. pool.poolId] = true,
		},
	})
	if not vehicleCreated.ok then return vehicleCreated end
	local vehicleRecord = vehicleCreated.value
	local materialized = PartGenerationService.materialize(blueprint.partBlueprints, {
		seed = recordSeed,
		timestamp = input.timestamp,
		ownerUserId = input.playerUserId,
		poolId = pool.poolId,
		trimDefinitionId = blueprint.trim.trimDefinitionId,
		vehicleId = vehicleRecord.uid,
		vehicleSerial = vehicleRecord.vehicleSerial,
	}, registry)
	if not materialized.ok then return materialized end
	vehicleRecord.installedPartIds = materialized.value.installedPartIds
	local vehicleValidation = VehicleRecordValidator.validate(vehicleRecord)
	if not vehicleValidation.ok then return vehicleValidation end
	local provenanceEvents = {}
	local vehicleGenesis = ProvenanceEventFactory.createGenesis(vehicleRecord, {
		operationId = input.operationId,
		sourceDefinitionId = pool.poolId,
		sourceRegionDefinitionId = pool.sourceRegionDefinitionId,
	})
	if not vehicleGenesis.ok then return vehicleGenesis end
	table.insert(provenanceEvents, vehicleGenesis.value)
	for _, partRecord in materialized.value.records do
		local partGenesis = ProvenanceEventFactory.createGenesis(partRecord, {
			operationId = input.operationId,
			sourceDefinitionId = pool.poolId,
			sourceRegionDefinitionId = pool.sourceRegionDefinitionId,
			relatedVehicleId = vehicleRecord.uid,
		})
		if not partGenesis.ok then return partGenesis end
		table.insert(provenanceEvents, partGenesis.value)
	end

	local partRecordIds = {}
	for _, partRecord in materialized.value.records do table.insert(partRecordIds, partRecord.uid) end
	local directive = blueprint.guaranteeDirective
	local recovery = {
		schemaVersion = RecoveryResultTypes.CURRENT_SCHEMA_VERSION,
		auditId = input.operationId,
		transactionId = input.operationId,
		playerUserId = input.playerUserId,
		poolId = pool.poolId,
		poolVersion = pool.version,
		generationSeed = input.seed,
		selectedVehicleDefinitionId = blueprint.vehicleDefinition.definitionId,
		selectedTrimDefinitionId = blueprint.trim.trimDefinitionId,
		vehicleRecord = vehicleRecord,
		partRecords = materialized.value.records,
		partRecordIds = partRecordIds,
		provenanceEvents = provenanceEvents,
		overallFloat = blueprint.overallFloat,
		conditionBandId = blueprint.conditionBandId,
		mechanicalHealth = blueprint.preliminaryValue.mechanicalHealth,
		originality = {
			originalPartCount = blueprint.preliminaryValue.originalPartCount,
			matchingPartCount = blueprint.preliminaryValue.matchingPartCount,
			rarePartCount = blueprint.preliminaryValue.rarePartCount,
			partCount = blueprint.preliminaryValue.partCount,
		},
		history = {
			historyDefinitionId = blueprint.history.historyDefinitionId,
			rarityTier = blueprint.history.rarityTier,
		},
		rarity = {
			familyTier = blueprint.family.rarityTier,
			trimTier = blueprint.trim.rarityTier,
			resultTier = blueprint.resultRarityTier,
			resultRank = RecoveryRarityTypes.rank(blueprint.resultRarityTier),
		},
		preliminaryValue = copy(blueprint.preliminaryValue),
		guarantee = {
			activated = directive.activated,
			reasons = copy(directive.reasons),
			attemptsUsed = blueprint.guaranteeAttemptsUsed,
			stateBefore = copy(guaranteeState),
			stateAfter = copy(rolled.value.guaranteeStateAfter),
		},
		createdAt = input.timestamp,
	}
	local validation = RecoveryResultValidator.validate(recovery)
	if not validation.ok then return validation end
	return Result.ok(DeepFreeze.copy(recovery))
end

return table.freeze(RecoveryGenerationService)
