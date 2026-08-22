--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local DeterministicRng = require(Shared.Util.DeterministicRng)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local PartRecordValidator = require(Shared.Validation.PartRecordValidator)
local FloatGenerationService = require(script.Parent.FloatGenerationService)
local PartInstanceService = require(script.Parent.PartInstanceService)
local WeightedSelectionService = require(script.Parent.WeightedSelectionService)

local PartGenerationService = {}

local compatibleCache = setmetatable({}, { __mode = "k" })
local originalityCache = setmetatable({}, { __mode = "k" })

local function clamp(value: number): number
	return math.max(0, math.min(1, value))
end

local function arrayContains(values: {string}, expected: string): boolean
	for _, value in values do if value == expected then return true end end
	return false
end

local function compatibleDefinitions(registry: any, vehicleDefinitionId: string, slot: any): {any}
	local cacheKey = vehicleDefinitionId .. ":" .. slot.slotDefinitionId
	local registryCache = compatibleCache[registry]
	if registryCache and registryCache[cacheKey] then return registryCache[cacheKey] end
	local candidates = {}
	for _, definition in registry.parts do
		if arrayContains(definition.compatibleVehicleDefinitionIds, vehicleDefinitionId)
			and arrayContains(definition.compatibleSlotDefinitionIds, slot.slotDefinitionId)
			and definition.categoryDefinitionId == slot.categoryDefinitionId then
			table.insert(candidates, { entryId = definition.definitionId, weight = 1, definition = definition })
		end
	end
	table.sort(candidates, function(first, second) return first.entryId < second.entryId end)
	if registryCache == nil then registryCache = {} compatibleCache[registry] = registryCache end
	registryCache[cacheKey] = candidates
	return candidates
end

local function allowedOriginalityWeights(pool: any, definition: any): {any}
	local byDefinition = originalityCache[pool]
	if byDefinition and byDefinition[definition.definitionId] then return byDefinition[definition.definitionId] end
	local allowed = {}
	for _, entry in pool.originalityWeights do
		if arrayContains(definition.allowedOriginalityTypes, entry.originalityType) then
			table.insert(allowed, entry)
		end
	end
	if byDefinition == nil then byDefinition = {} originalityCache[pool] = byDefinition end
	byDefinition[definition.definitionId] = allowed
	return allowed
end

function PartGenerationService.rollBlueprints(vehicleDefinition: any, pool: any, seed: number, registry: any, severeDamage: boolean)
	local blueprints = {}
	for _, slot in vehicleDefinition.partSlots do
		local slotNamespace = slot.slotDefinitionId
		local presenceRng = DeterministicRng.new(seed, "wreck_parts:presence:" .. slotNamespace)
		local missingProbability = math.min(0.95, pool.missingPartProbability * (if severeDamage then 1.55 else 1))
		if presenceRng:nextBoolean(missingProbability) then
			table.insert(blueprints, { exists = false, slotDefinitionId = slot.slotDefinitionId })
			continue
		end

		local candidates = compatibleDefinitions(registry, vehicleDefinition.definitionId, slot)
		if #candidates == 0 then
			return Result.err(ErrorCodes.NOT_FOUND, "error.part_generation.compatible_definition")
		end
		local selectedDefinition = if #candidates == 1 then Result.ok(candidates[1]) else WeightedSelectionService.selectValidated(candidates, seed, "wreck_parts:definition:" .. slotNamespace)
		if not selectedDefinition.ok then return selectedDefinition end
		local definition = selectedDefinition.value.definition

		local originalityWeights = allowedOriginalityWeights(pool, definition)
		if #originalityWeights == 0 then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.part_generation.originality")
		end
		local originality = WeightedSelectionService.selectValidated(originalityWeights, seed, "wreck_originality:" .. slotNamespace)
		if not originality.ok then return originality end
		local generatedFloat = FloatGenerationService.generateForDefinitionValidated(
			pool.partFloatDistribution,
			seed,
			"wreck_float:part:" .. slotNamespace,
			definition.minFloat,
			definition.maxFloat
		)
		if not generatedFloat.ok then return generatedFloat end
		local quality = FloatGenerationService.generateValidated(pool.partQualityDistribution, seed, "wreck_parts:quality:" .. slotNamespace)
		if not quality.ok then return quality end
		local severePenalty = 0
		if severeDamage then
			severePenalty = DeterministicRng.new(seed, "wreck_damage:part:" .. slotNamespace):nextNumber() * 0.34 + 0.08
		end
		local mechanicalHealth = clamp((1 - generatedFloat.value) * 0.62 + quality.value * 0.38 - severePenalty)
		local matchingRng = DeterministicRng.new(seed, "wreck_originality:matching:" .. slotNamespace)
		local matchingNumbers = slot.matchingNumbersEligible
			and definition.matchingNumbersEligible
			and originality.value.originalityType == "FactoryOriginal"
			and matchingRng:nextBoolean(pool.matchingNumbersChance)
		local rareVariant = DeterministicRng.new(seed, "wreck_parts:rare_variant:" .. slotNamespace):nextBoolean(pool.rarePartChance)
		table.insert(blueprints, {
			exists = true,
			slotDefinitionId = slot.slotDefinitionId,
			definitionId = definition.definitionId,
			originalFloat = generatedFloat.value,
			mechanicalHealth = mechanicalHealth,
			originalityType = originality.value.originalityType,
			matchingNumbers = matchingNumbers,
			rareVariant = rareVariant,
		})
	end
	return Result.ok(blueprints)
end

function PartGenerationService.materialize(blueprints: {any}, input: any, registry: any)
	local records = {}
	local installedPartIds = {}
	for _, blueprint in blueprints do
		if not blueprint.exists then continue end
		local definition = registry.parts[blueprint.definitionId]
		if definition == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.part_generation.definition") end
		local isFactoryOriginal = blueprint.originalityType == "FactoryOriginal"
		local tags = { ["source_" .. input.poolId] = true }
		if blueprint.rareVariant then tags.rare_factory_variant = true end
		local created = PartInstanceService.create(definition, {
			seed = input.seed,
			instanceKey = blueprint.slotDefinitionId,
			timestamp = input.timestamp,
			ownerUserId = input.ownerUserId,
			originalFloat = blueprint.originalFloat,
			mechanicalHealth = blueprint.mechanicalHealth,
			configurationDefinitionId = input.trimDefinitionId,
			originalityType = blueprint.originalityType,
			matchingNumbers = blueprint.matchingNumbers,
			originalVehicleId = if isFactoryOriginal then input.vehicleId else nil,
			originalVehicleSerial = if isFactoryOriginal then input.vehicleSerial else nil,
			provenanceTagDefinitionIds = tags,
			location = {
				state = "Installed",
				ownerUserId = input.ownerUserId,
				vehicleId = input.vehicleId,
				slotDefinitionId = blueprint.slotDefinitionId,
			},
		})
		if not created.ok then return created end
		local validation = PartRecordValidator.validateAgainstDefinition(created.value, definition)
		if not validation.ok then return validation end
		table.insert(records, created.value)
		installedPartIds[blueprint.slotDefinitionId] = created.value.uid
	end
	table.sort(records, function(first, second) return first.uid < second.uid end)
	return Result.ok({ records = records, installedPartIds = installedPartIds })
end

return table.freeze(PartGenerationService)
