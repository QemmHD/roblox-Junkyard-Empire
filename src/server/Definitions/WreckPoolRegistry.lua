--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local DeepFreeze = require(Shared.Util.DeepFreeze)
local WreckPoolValidator = require(Shared.Validation.WreckPoolValidator)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)

local poolsFolder = script.Parent.WreckPools
local definitions = {
	require(poolsFolder.MunicipalTowLoad),
	require(poolsFolder.InsuranceRecovery),
	require(poolsFolder.CollectorRecovery),
}

local byId = {}
local ordered = {}
for _, rawDefinition in definitions do
	local validation = WreckPoolValidator.validateAgainstRegistry(rawDefinition, ContentRegistry)
	if not validation.ok then
		error(string.format("invalid wreck pool %s: %s", tostring(rawDefinition.poolId), tostring(validation.messageKey or validation.code)))
	end
	assert(byId[rawDefinition.poolId] == nil, "duplicate wreck pool ID")
	local definition = DeepFreeze.copy(rawDefinition)
	byId[definition.poolId] = definition
	table.insert(ordered, definition)
end
table.sort(ordered, function(a, b) return a.poolId < b.poolId end)

return DeepFreeze.freeze({
	byId = byId,
	ordered = ordered,
})
