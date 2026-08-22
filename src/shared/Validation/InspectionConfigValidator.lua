--!strict

local InspectionTypes = require(script.Parent.Parent.Types.InspectionTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local InspectionConfigValidator = {}

local function definitionIdArray(value: any): boolean
	if not ValueValidator.isArray(value) then return false end
	local seen = {}
	for _, definitionId in value do
		if not Id.isDefinitionId(definitionId) or seen[definitionId] then return false end
		seen[definitionId] = true
	end
	return true
end

function InspectionConfigValidator.validate(config: any)
	if type(config) ~= "table" or config.SchemaVersion ~= InspectionTypes.CURRENT_SCHEMA_VERSION
		or not ValueValidator.isArray(config.Facts) or #config.Facts == 0
		or not ValueValidator.isArray(config.Actions) or #config.Actions == 0
		or type(config.NotablePartTagDefinitionIds) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection_config.shape")
	end

	local facts = {}
	for _, fact in config.Facts do
		if type(fact) ~= "table" or not Id.isDefinitionId(fact.factDefinitionId)
			or not Id.isLocalizationKey(fact.displayNameKey) or facts[fact.factDefinitionId] then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection_config.fact")
		end
		facts[fact.factDefinitionId] = true
	end
	for tagDefinitionId, enabled in config.NotablePartTagDefinitionIds do
		if not Id.isDefinitionId(tagDefinitionId) or enabled ~= true then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection_config.notable_tag")
		end
	end

	local actions = {}
	local revealedByAction = {}
	local rootCount = 0
	for _, action in config.Actions do
		if type(action) ~= "table" or not Id.isDefinitionId(action.actionDefinitionId)
			or not Id.isLocalizationKey(action.displayNameKey) or actions[action.actionDefinitionId]
			or not definitionIdArray(action.requiredActionDefinitionIds)
			or not definitionIdArray(action.revealFactDefinitionIds) or #action.revealFactDefinitionIds == 0 then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection_config.action")
		end
		if #action.requiredActionDefinitionIds == 0 then rootCount += 1 end
		actions[action.actionDefinitionId] = action
		for _, factDefinitionId in action.revealFactDefinitionIds do
			if not facts[factDefinitionId] or revealedByAction[factDefinitionId] then
				return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection_config.fact_reference")
			end
			revealedByAction[factDefinitionId] = true
		end
	end
	if rootCount == 0 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection_config.no_root")
	end
	for factDefinitionId in facts do
		if not revealedByAction[factDefinitionId] then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection_config.unreachable_fact")
		end
	end

	for actionDefinitionId, action in actions do
		for _, requiredActionDefinitionId in action.requiredActionDefinitionIds do
			if requiredActionDefinitionId == actionDefinitionId or not actions[requiredActionDefinitionId] then
				return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection_config.action_reference")
			end
		end
	end

	local visiting = {}
	local visited = {}
	local function visit(actionDefinitionId: string): boolean
		if visiting[actionDefinitionId] then return false end
		if visited[actionDefinitionId] then return true end
		visiting[actionDefinitionId] = true
		for _, requiredActionDefinitionId in actions[actionDefinitionId].requiredActionDefinitionIds do
			if not visit(requiredActionDefinitionId) then return false end
		end
		visiting[actionDefinitionId] = nil
		visited[actionDefinitionId] = true
		return true
	end
	for actionDefinitionId in actions do
		if not visit(actionDefinitionId) then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection_config.cycle")
		end
	end

	return Result.ok({ factCount = #config.Facts, actionCount = #config.Actions })
end

return table.freeze(InspectionConfigValidator)
