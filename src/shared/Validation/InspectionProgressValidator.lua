--!strict

local InspectionTypes = require(script.Parent.Parent.Types.InspectionTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)
local InspectionConfigValidator = require(script.Parent.InspectionConfigValidator)

local InspectionProgressValidator = {}

local function enabledDefinitionSet(value: any): (boolean, number)
	if type(value) ~= "table" then return false, 0 end
	local count = 0
	for definitionId, enabled in value do
		if not Id.isDefinitionId(definitionId) or enabled ~= true then return false, 0 end
		count += 1
	end
	return true, count
end

function InspectionProgressValidator.validate(progress: any)
	if type(progress) ~= "table" or progress.schemaVersion ~= InspectionTypes.CURRENT_SCHEMA_VERSION
		or not ValueValidator.isNonNegativeInteger(progress.playerUserId) or progress.playerUserId <= 0
		or not Id.isUniqueId(progress.vehicleId, "veh") or not Id.isOperationId(progress.recoveryAuditId)
		or not ValueValidator.isNonNegativeInteger(progress.revision)
		or not ValueValidator.isNonNegativeInteger(progress.startedAt)
		or not ValueValidator.isNonNegativeInteger(progress.updatedAt) or progress.updatedAt < progress.startedAt then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection_progress.identity")
	end
	local factsValid = enabledDefinitionSet(progress.revealedFactDefinitionIds)
	local actionsValid, actionCount = enabledDefinitionSet(progress.completedActionDefinitionIds)
	if not factsValid or not actionsValid or progress.revision ~= actionCount then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection_progress.sets")
	end
	return Result.ok(progress)
end

function InspectionProgressValidator.validateAgainstConfig(progress: any, config: any)
	local progressValidation = InspectionProgressValidator.validate(progress)
	if not progressValidation.ok then return progressValidation end
	local configValidation = InspectionConfigValidator.validate(config)
	if not configValidation.ok then return configValidation end

	local actions = {}
	local facts = {}
	for _, action in config.Actions do actions[action.actionDefinitionId] = action end
	for _, fact in config.Facts do facts[fact.factDefinitionId] = true end

	local expectedFacts = {}
	for actionDefinitionId in progress.completedActionDefinitionIds do
		local action = actions[actionDefinitionId]
		if action == nil then
			return Result.err(ErrorCodes.INVALID_STATE, "error.inspection_progress.unknown_action")
		end
		for _, requiredActionDefinitionId in action.requiredActionDefinitionIds do
			if not progress.completedActionDefinitionIds[requiredActionDefinitionId] then
				return Result.err(ErrorCodes.INVALID_STATE, "error.inspection_progress.prerequisite")
			end
		end
		for _, factDefinitionId in action.revealFactDefinitionIds do expectedFacts[factDefinitionId] = true end
	end
	for factDefinitionId in progress.revealedFactDefinitionIds do
		if not facts[factDefinitionId] or not expectedFacts[factDefinitionId] then
			return Result.err(ErrorCodes.INVALID_STATE, "error.inspection_progress.unearned_fact")
		end
	end
	for factDefinitionId in expectedFacts do
		if not progress.revealedFactDefinitionIds[factDefinitionId] then
			return Result.err(ErrorCodes.INVALID_STATE, "error.inspection_progress.missing_fact")
		end
	end
	return Result.ok(progress)
end

return table.freeze(InspectionProgressValidator)
