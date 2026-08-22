--!strict

local FloatConditionConfig = require(script.Parent.Parent.Config.FloatConditionConfig)
local RecoveryRarityTypes = require(script.Parent.Parent.Types.RecoveryRarityTypes)
local RecoveryResultTypes = require(script.Parent.Parent.Types.RecoveryResultTypes)
local SalvageGuaranteeTypes = require(script.Parent.Parent.Types.SalvageGuaranteeTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)
local PartRecordValidator = require(script.Parent.PartRecordValidator)
local VehicleRecordValidator = require(script.Parent.VehicleRecordValidator)

local RecoveryResultValidator = {}

local function validGuaranteeState(state: any): boolean
	if type(state) ~= "table" or state.schemaVersion ~= SalvageGuaranteeTypes.CURRENT_SCHEMA_VERSION or type(state.poolCounters) ~= "table" then
		return false
	end
	for poolId, counter in state.poolCounters do
		if not Id.isDefinitionId(poolId) or type(counter) ~= "table"
			or not ValueValidator.isNonNegativeInteger(counter.recoveriesSinceRare)
			or not ValueValidator.isNonNegativeInteger(counter.recoveriesSinceHighValue) then return false end
	end
	return true
end

function RecoveryResultValidator.validate(recovery: any)
	if type(recovery) ~= "table" or recovery.schemaVersion ~= RecoveryResultTypes.CURRENT_SCHEMA_VERSION
		or not Id.isOperationId(recovery.auditId) or recovery.transactionId ~= recovery.auditId
		or not ValueValidator.isNonNegativeInteger(recovery.playerUserId) or recovery.playerUserId <= 0
		or not Id.isDefinitionId(recovery.poolId)
		or not ValueValidator.isNonNegativeInteger(recovery.poolVersion) or recovery.poolVersion < 1
		or not ValueValidator.isNonNegativeInteger(recovery.generationSeed)
		or not Id.isDefinitionId(recovery.selectedVehicleDefinitionId)
		or not Id.isDefinitionId(recovery.selectedTrimDefinitionId)
		or not ValueValidator.isNonNegativeInteger(recovery.createdAt) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_result.identity")
	end
	if not ValueValidator.isFiniteNumber(recovery.overallFloat) or recovery.overallFloat < 0 or recovery.overallFloat > 1
		or recovery.conditionBandId ~= FloatConditionConfig.classify(recovery.overallFloat)
		or not ValueValidator.isFiniteNumber(recovery.mechanicalHealth) or recovery.mechanicalHealth < 0 or recovery.mechanicalHealth > 1 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_result.condition")
	end

	local vehicleValidation = VehicleRecordValidator.validate(recovery.vehicleRecord)
	if not vehicleValidation.ok then return vehicleValidation end
	local vehicle = recovery.vehicleRecord
	if vehicle.definitionId ~= recovery.selectedVehicleDefinitionId
		or vehicle.configuration.trimDefinitionId ~= recovery.selectedTrimDefinitionId
		or vehicle.ownerUserId ~= recovery.playerUserId or vehicle.state ~= "InTransit"
		or vehicle.acquisition.sourceDefinitionId ~= recovery.poolId
		or vehicle.acquisition.operationId ~= recovery.auditId then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_result.vehicle_link")
	end

	if not ValueValidator.isArray(recovery.partRecords) or not ValueValidator.isArray(recovery.partRecordIds)
		or #recovery.partRecords ~= #recovery.partRecordIds then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_result.parts")
	end
	local seen = {}
	for index, part in recovery.partRecords do
		local validation = PartRecordValidator.validate(part)
		if not validation.ok then return validation end
		if recovery.partRecordIds[index] ~= part.uid or seen[part.uid]
			or part.location.ownerUserId ~= recovery.playerUserId
			or part.location.state ~= "Installed" or part.location.vehicleId ~= vehicle.uid
			or vehicle.installedPartIds[part.location.slotDefinitionId] ~= part.uid then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_result.part_link")
		end
		seen[part.uid] = true
	end

	if type(recovery.originality) ~= "table"
		or not ValueValidator.isNonNegativeInteger(recovery.originality.originalPartCount)
		or not ValueValidator.isNonNegativeInteger(recovery.originality.matchingPartCount)
		or recovery.originality.matchingPartCount > recovery.originality.originalPartCount
		or type(recovery.history) ~= "table" or not Id.isDefinitionId(recovery.history.historyDefinitionId)
		or not RecoveryRarityTypes.isTier(recovery.history.rarityTier)
		or type(recovery.rarity) ~= "table"
		or not RecoveryRarityTypes.isTier(recovery.rarity.familyTier)
		or not RecoveryRarityTypes.isTier(recovery.rarity.trimTier)
		or not RecoveryRarityTypes.isTier(recovery.rarity.resultTier)
		or recovery.rarity.resultRank ~= RecoveryRarityTypes.rank(recovery.rarity.resultTier) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_result.metadata")
	end

	local value = recovery.preliminaryValue
	if type(value) ~= "table"
		or not ValueValidator.isNonNegativeInteger(value.estimatedValue)
		or not ValueValidator.isNonNegativeInteger(value.estimatedMinimum)
		or not ValueValidator.isNonNegativeInteger(value.estimatedMaximum)
		or value.estimatedMinimum > value.estimatedValue or value.estimatedValue > value.estimatedMaximum
		or not ValueValidator.isNonNegativeInteger(value.quickSellValue)
		or not ValueValidator.isNonNegativeInteger(value.recoveryCost) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_result.value")
	end
	local guarantee = recovery.guarantee
	if type(guarantee) ~= "table" or type(guarantee.activated) ~= "boolean"
		or not ValueValidator.isArray(guarantee.reasons)
		or not validGuaranteeState(guarantee.stateBefore)
		or not validGuaranteeState(guarantee.stateAfter)
		or not ValueValidator.isNonNegativeInteger(guarantee.attemptsUsed) or guarantee.attemptsUsed < 1 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.recovery_result.guarantee")
	end
	return Result.ok(recovery)
end

return table.freeze(RecoveryResultValidator)
