--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local SalvageGuaranteeTypes = require(Shared.Types.SalvageGuaranteeTypes)
local RecoveryRarityTypes = require(Shared.Types.RecoveryRarityTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)

local SalvageGuaranteeService = {}

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

function SalvageGuaranteeService.createState()
	return {
		schemaVersion = SalvageGuaranteeTypes.CURRENT_SCHEMA_VERSION,
		poolCounters = {},
	}
end

function SalvageGuaranteeService.validateState(state: any)
	if type(state) ~= "table" or state.schemaVersion ~= SalvageGuaranteeTypes.CURRENT_SCHEMA_VERSION
		or type(state.poolCounters) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.salvage_guarantee.state")
	end
	for poolId, counter in state.poolCounters do
		if not Id.isDefinitionId(poolId) or type(counter) ~= "table"
			or not ValueValidator.isNonNegativeInteger(counter.recoveriesSinceRare)
			or not ValueValidator.isNonNegativeInteger(counter.recoveriesSinceHighValue) then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.salvage_guarantee.counter")
		end
	end
	return Result.ok(state)
end

function SalvageGuaranteeService.getDirective(pool: any, state: any)
	local validation = SalvageGuaranteeService.validateState(state)
	if not validation.ok then return validation end
	local counter = state.poolCounters[pool.poolId] or { recoveriesSinceRare = 0, recoveriesSinceHighValue = 0 }
	local reasons = {}
	local minimumRarityTier = nil
	local minimumPreliminaryValue = nil
	if pool.guarantee.enabled and counter.recoveriesSinceRare >= pool.guarantee.rareAfterRecoveries then
		minimumRarityTier = pool.guarantee.minimumRarityTier
		table.insert(reasons, "rare_threshold")
	end
	if pool.guarantee.enabled and pool.guarantee.highValueAfterRecoveries ~= nil
		and counter.recoveriesSinceHighValue >= pool.guarantee.highValueAfterRecoveries then
		minimumPreliminaryValue = pool.guarantee.highValueThreshold
		table.insert(reasons, "high_value_threshold")
	end
	return Result.ok({
		activated = #reasons > 0,
		minimumRarityTier = minimumRarityTier,
		minimumPreliminaryValue = minimumPreliminaryValue,
		maximumCandidateAttempts = pool.guarantee.maximumCandidateAttempts,
		reasons = reasons,
	})
end

function SalvageGuaranteeService.update(pool: any, state: any, resultRarityTier: string, preliminaryValue: number)
	local validation = SalvageGuaranteeService.validateState(state)
	if not validation.ok then return validation end
	if not RecoveryRarityTypes.isTier(resultRarityTier) or not ValueValidator.isNonNegativeInteger(preliminaryValue) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.salvage_guarantee.outcome")
	end
	local updated = copy(state)
	local previous = updated.poolCounters[pool.poolId] or { recoveriesSinceRare = 0, recoveriesSinceHighValue = 0 }
	local reachedRare = RecoveryRarityTypes.rank(resultRarityTier) >= RecoveryRarityTypes.rank(pool.guarantee.minimumRarityTier)
	updated.poolCounters[pool.poolId] = {
		recoveriesSinceRare = if reachedRare then 0 else previous.recoveriesSinceRare + 1,
		recoveriesSinceHighValue = if preliminaryValue >= pool.guarantee.highValueThreshold then 0 else previous.recoveriesSinceHighValue + 1,
	}
	return Result.ok(updated)
end

function SalvageGuaranteeService.snapshot(state: any)
	local validation = SalvageGuaranteeService.validateState(state)
	if not validation.ok then return validation end
	return Result.ok(DeepFreeze.copy(state))
end

return table.freeze(SalvageGuaranteeService)
