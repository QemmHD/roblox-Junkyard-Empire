--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local InspectionTypes = require(Shared.Types.InspectionTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local InspectionProgressValidator = require(Shared.Validation.InspectionProgressValidator)
local RecoveryResultValidator = require(Shared.Validation.RecoveryResultValidator)
local CollectorFloatService = require(script.Parent.CollectorFloatService)

local DiscoveryProjectionService = {}

local function sortedEnabledIds(values: {[string]: boolean}): {string}
	local result = {}
	for definitionId, enabled in values do
		if enabled then table.insert(result, definitionId) end
	end
	table.sort(result)
	return result
end

local function prerequisitesMet(action: any, completedActions: {[string]: boolean}): boolean
	for _, requiredActionDefinitionId in action.requiredActionDefinitionIds do
		if not completedActions[requiredActionDefinitionId] then return false end
	end
	return true
end

local function notableTags(partRecord: any, config: any): {string}
	local result = {}
	for tagDefinitionId in partRecord.provenance.tagDefinitionIds do
		if config.NotablePartTagDefinitionIds[tagDefinitionId] then table.insert(result, tagDefinitionId) end
	end
	table.sort(result)
	return result
end

function DiscoveryProjectionService.build(recovery: any, progress: any, registry: any, config: any)
	local recoveryValidation = RecoveryResultValidator.validate(recovery)
	if not recoveryValidation.ok then return recoveryValidation end
	local progressValidation = InspectionProgressValidator.validateAgainstConfig(progress, config)
	if not progressValidation.ok then return progressValidation end
	if progress.playerUserId ~= recovery.playerUserId or progress.vehicleId ~= recovery.vehicleRecord.uid
		or progress.recoveryAuditId ~= recovery.auditId then
		return Result.err(ErrorCodes.UNAUTHORIZED, "error.discovery_projection.owner")
	end

	local vehicleDefinition = registry.vehicles[recovery.vehicleRecord.definitionId]
	if vehicleDefinition == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.discovery_projection.vehicle_definition") end
	local facts = progress.revealedFactDefinitionIds
	local known = {}
	if facts.vehicle_identity then
		known.vehicleIdentity = {
			vehicleDefinitionId = vehicleDefinition.definitionId,
			displayNameKey = vehicleDefinition.displayNameKey,
			manufacturerDefinitionId = vehicleDefinition.manufacturerDefinitionId,
			bodyStyleDefinitionId = vehicleDefinition.bodyStyleDefinitionId,
			trimDefinitionId = recovery.vehicleRecord.configuration.trimDefinitionId,
			productionYear = recovery.vehicleRecord.productionYear,
		}
	end
	if facts.basic_condition then
		known.basicCondition = { conditionBandId = recovery.conditionBandId }
	end
	if facts.vehicle_mileage then
		known.mileage = recovery.vehicleRecord.mileage
	end
	if facts.source_history then
		known.sourceHistory = {
			historyDefinitionId = recovery.history.historyDefinitionId,
			sourceDefinitionId = recovery.vehicleRecord.acquisition.sourceDefinitionId,
			sourceRegionDefinitionId = recovery.vehicleRecord.acquisition.sourceRegionDefinitionId,
			tagDefinitionIds = sortedEnabledIds(recovery.vehicleRecord.provenance.tagDefinitionIds),
		}
	end
	if facts.estimated_value then
		known.estimatedValue = {
			currencyDefinitionId = recovery.vehicleRecord.valuation.currencyDefinitionId,
			minimum = recovery.vehicleRecord.valuation.estimatedMinimum,
			maximum = recovery.vehicleRecord.valuation.estimatedMaximum,
		}
	end

	if facts.component_inventory then
		local partsBySlot = {}
		for _, partRecord in recovery.partRecords do partsBySlot[partRecord.location.slotDefinitionId] = partRecord end
		local components = {}
		for _, slot in vehicleDefinition.partSlots do
			local partRecord = partsBySlot[slot.slotDefinitionId]
			local component = {
				slotDefinitionId = slot.slotDefinitionId,
				categoryDefinitionId = slot.categoryDefinitionId,
				present = partRecord ~= nil,
			}
			if partRecord ~= nil then
				local partDefinition = registry.parts[partRecord.definitionId]
				if partDefinition == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.discovery_projection.part_definition") end
				component.itemInstanceId = partRecord.uid
				component.partDefinitionId = partDefinition.definitionId
				component.displayNameKey = partDefinition.displayNameKey
				if facts.component_mechanical_health then component.mechanicalHealth = partRecord.mechanicalHealth end
				if facts.component_origin then
					component.origin = {
						originalityType = partRecord.originalityType,
						matchingNumbers = partRecord.matchingNumbers,
						isOriginalToVehicle = partRecord.originalVehicleId == recovery.vehicleRecord.uid,
						originalVehicleSerial = if partRecord.originalVehicleId == recovery.vehicleRecord.uid then partRecord.originalVehicleSerial else nil,
					}
				end
				if facts.component_collector_identity then
					local metrics = CollectorFloatService.evaluate(partRecord, partDefinition)
					if not metrics.ok then return metrics end
					component.collectorIdentity = {
						originalFloat = partRecord.originalFloat,
						metrics = metrics.value,
						notableTraitDefinitionIds = notableTags(partRecord, config),
					}
				end
			end
			table.insert(components, component)
		end
		known.components = components
	end

	local unknownFactDefinitionIds = {}
	for _, fact in config.Facts do
		if not facts[fact.factDefinitionId] then table.insert(unknownFactDefinitionIds, fact.factDefinitionId) end
	end
	local availableActionDefinitionIds = {}
	local lockedActionDefinitionIds = {}
	for _, action in config.Actions do
		if not progress.completedActionDefinitionIds[action.actionDefinitionId] then
			if prerequisitesMet(action, progress.completedActionDefinitionIds) then
				table.insert(availableActionDefinitionIds, action.actionDefinitionId)
			else
				table.insert(lockedActionDefinitionIds, action.actionDefinitionId)
			end
		end
	end

	return Result.ok(DeepFreeze.copy({
		schemaVersion = InspectionTypes.VIEW_SCHEMA_VERSION,
		vehicleId = progress.vehicleId,
		revision = progress.revision,
		completedActionDefinitionIds = sortedEnabledIds(progress.completedActionDefinitionIds),
		unknownFactDefinitionIds = unknownFactDefinitionIds,
		availableActionDefinitionIds = availableActionDefinitionIds,
		lockedActionDefinitionIds = lockedActionDefinitionIds,
		known = known,
	}))
end

return table.freeze(DiscoveryProjectionService)
