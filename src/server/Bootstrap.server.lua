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
local phaseOneTestCount = 0
local masterFoundationTestCount = 0
local phaseTwoTestCount = 0
local phaseThreeTestCount = 0
if BuildConfig.DebugEnabled then
	local FoundationContractTest = require(script.Parent.Tests.FoundationContractTest)
	local PhaseZeroContractTest = require(script.Parent.Tests.PhaseZeroContractTest)
	local PhaseOneCoreLoopTest = require(script.Parent.Tests.PhaseOneCoreLoopTest)
	local MasterFoundationTest = require(script.Parent.Tests.MasterFoundationTest)
	local PhaseTwoWreckPoolTest = require(script.Parent.Tests.PhaseTwoWreckPoolTest)
	local PhaseThreeCraneVerticalSliceTest = require(script.Parent.Tests.PhaseThreeCraneVerticalSliceTest)
	baselineTestCount = FoundationContractTest.run()
	contractTestCount = PhaseZeroContractTest.run()
	phaseOneTestCount = PhaseOneCoreLoopTest.run()
	masterFoundationTestCount = MasterFoundationTest.run()
	phaseTwoTestCount = PhaseTwoWreckPoolTest.run()
	phaseThreeTestCount = PhaseThreeCraneVerticalSliceTest.run()
	testCount = baselineTestCount + contractTestCount + phaseOneTestCount + masterFoundationTestCount + phaseTwoTestCount + phaseThreeTestCount
end

print(string.format(
	"[JunkyardEmpire] Runtime ready | environment=%s build=%s schema=%d content=%d baselineTests=%d contractTests=%d phaseOneTests=%d masterFoundationTests=%d phaseTwoTests=%d phaseThreeTests=%d tests=%d",
	BuildConfig.Environment,
	BuildConfig.BuildVersion,
	BuildConfig.SchemaVersion,
	BuildConfig.ContentVersion,
	baselineTestCount,
	contractTestCount,
	phaseOneTestCount,
	masterFoundationTestCount,
	phaseTwoTestCount,
	phaseThreeTestCount,
	testCount
))
