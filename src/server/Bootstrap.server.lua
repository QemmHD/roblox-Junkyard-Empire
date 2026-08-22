--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildConfig = require(Shared.Config.BuildConfig)
local FoundationValidator = require(Shared.Validation.FoundationValidator)

local validation = FoundationValidator.validate()
if not validation.ok then
	error(string.format("[JunkyardEmpire] Foundation validation failed: %s (%s)", validation.code, validation.messageKey))
end

local testCount = 0
local baselineTestCount = 0
local contractTestCount = 0
if BuildConfig.DebugEnabled then
	local FoundationContractTest = require(script.Parent.Tests.FoundationContractTest)
	local PhaseZeroContractTest = require(script.Parent.Tests.PhaseZeroContractTest)
	baselineTestCount = FoundationContractTest.run()
	contractTestCount = PhaseZeroContractTest.run()
	testCount = baselineTestCount + contractTestCount
end

print(string.format(
	"[JunkyardEmpire] Foundation ready | environment=%s build=%s schema=%d content=%d baselineTests=%d contractTests=%d tests=%d",
	BuildConfig.Environment,
	BuildConfig.BuildVersion,
	BuildConfig.SchemaVersion,
	BuildConfig.ContentVersion,
	baselineTestCount,
	contractTestCount,
	testCount
))
