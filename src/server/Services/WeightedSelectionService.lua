--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local DeterministicRng = require(Shared.Util.DeterministicRng)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)

local WeightedSelectionService = {}

local orderedCache = setmetatable({}, { __mode = "k" })

local function orderedEntries(entries: any, idField: string): {any}
	local byField = orderedCache[entries]
	if byField and byField[idField] then return byField[idField] end
	local ordered = table.clone(entries)
	table.sort(ordered, function(first, second) return first[idField] < second[idField] end)
	if byField == nil then byField = {} orderedCache[entries] = byField end
	byField[idField] = ordered
	return ordered
end

local function choose(ordered: {any}, totalWeight: number, seed: number, namespace: string)
	local rng = DeterministicRng.new(seed, namespace)
	local target = rng:nextNumber() * totalWeight
	local cumulative = 0
	for _, entry in ordered do
		cumulative += entry.weight
		if target < cumulative then return Result.ok(entry) end
	end
	return Result.ok(ordered[#ordered])
end

function WeightedSelectionService.select(entries: any, seed: number, namespace: string, idField: string?)
	local selectionIdField = idField or "entryId"
	if not ValueValidator.isArray(entries) or #entries == 0
		or not ValueValidator.isNonNegativeInteger(seed)
		or type(namespace) ~= "string" or #namespace < 1 or #namespace > 128
		or type(selectionIdField) ~= "string" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.weighted_selection.input")
	end

	local seen = {}
	local totalWeight = 0
	for _, entry in entries do
		local entryId = if type(entry) == "table" then entry[selectionIdField] else nil
		local weight = if type(entry) == "table" then entry.weight else nil
		if type(entryId) ~= "string" or #entryId < 1 or #entryId > 96 or seen[entryId]
			or not ValueValidator.isFiniteNumber(weight) or weight <= 0 or weight > 1_000_000_000 then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.weighted_selection.entry")
		end
		seen[entryId] = true
		totalWeight += weight
		if not ValueValidator.isFiniteNumber(totalWeight) or totalWeight > 1_000_000_000_000 then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.weighted_selection.total")
		end
	end
	local ordered = orderedEntries(entries, selectionIdField)
	return choose(ordered, totalWeight, seed, namespace)
end

function WeightedSelectionService.selectValidated(entries: {any}, seed: number, namespace: string, idField: string?)
	local selectionIdField = idField or "entryId"
	local totalWeight = 0
	for _, entry in entries do totalWeight += entry.weight end
	return choose(orderedEntries(entries, selectionIdField), totalWeight, seed, namespace)
end

return table.freeze(WeightedSelectionService)
