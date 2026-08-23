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
local collectorDiscoveryTestCount = 0
local provenanceLedgerTestCount = 0
local atomicCustodyTestCount = 0
local partRemovalTestCount = 0
local recoveryDiscoveryIntegrationTestCount = 0
local recoveryPartLoopIntegrationTestCount = 0
local phaseThreeTestCount = 0
local craneRecoveryLoopAdapterTestCount = 0
if BuildConfig.DebugEnabled then
	local FoundationContractTest = require(script.Parent.Tests.FoundationContractTest)
	local PhaseZeroContractTest = require(script.Parent.Tests.PhaseZeroContractTest)
	local PhaseOneCoreLoopTest = require(script.Parent.Tests.PhaseOneCoreLoopTest)
	local MasterFoundationTest = require(script.Parent.Tests.MasterFoundationTest)
	local PhaseTwoWreckPoolTest = require(script.Parent.Tests.PhaseTwoWreckPoolTest)
	local CollectorDiscoveryFoundationTest = require(script.Parent.Tests.CollectorDiscoveryFoundationTest)
	local ProvenanceLedgerFoundationTest = require(script.Parent.Tests.ProvenanceLedgerFoundationTest)
	local AtomicCustodyFoundationTest = require(script.Parent.Tests.AtomicCustodyFoundationTest)
	local PartRemovalFoundationTest = require(script.Parent.Tests.PartRemovalFoundationTest)
	local RecoveryDiscoveryIntegrationTest = require(script.Parent.Tests.RecoveryDiscoveryIntegrationTest)
	local RecoveryPartLoopIntegrationTest = require(script.Parent.Tests.RecoveryPartLoopIntegrationTest)
	local PhaseThreeCraneVerticalSliceTest = require(script.Parent.Tests.PhaseThreeCraneVerticalSliceTest)
	local CraneRecoveryLoopAdapterTest = require(script.Parent.Tests.CraneRecoveryLoopAdapterTest)
	baselineTestCount = FoundationContractTest.run()
	contractTestCount = PhaseZeroContractTest.run()
	phaseOneTestCount = PhaseOneCoreLoopTest.run()
	masterFoundationTestCount = MasterFoundationTest.run()
	phaseTwoTestCount = PhaseTwoWreckPoolTest.run()
	collectorDiscoveryTestCount = CollectorDiscoveryFoundationTest.run()
	provenanceLedgerTestCount = ProvenanceLedgerFoundationTest.run()
	atomicCustodyTestCount = AtomicCustodyFoundationTest.run()
	partRemovalTestCount = PartRemovalFoundationTest.run()
	recoveryDiscoveryIntegrationTestCount = RecoveryDiscoveryIntegrationTest.run()
	recoveryPartLoopIntegrationTestCount = RecoveryPartLoopIntegrationTest.run()
	phaseThreeTestCount = PhaseThreeCraneVerticalSliceTest.run()
	craneRecoveryLoopAdapterTestCount = CraneRecoveryLoopAdapterTest.run()
	testCount = baselineTestCount + contractTestCount + phaseOneTestCount + masterFoundationTestCount + phaseTwoTestCount + collectorDiscoveryTestCount + provenanceLedgerTestCount + atomicCustodyTestCount + partRemovalTestCount + recoveryDiscoveryIntegrationTestCount + recoveryPartLoopIntegrationTestCount + phaseThreeTestCount + craneRecoveryLoopAdapterTestCount
end

print(string.format(
	"[JunkyardEmpire] Runtime ready | environment=%s build=%s schema=%d content=%d baselineTests=%d contractTests=%d phaseOneTests=%d masterFoundationTests=%d phaseTwoTests=%d collectorDiscoveryTests=%d provenanceLedgerTests=%d atomicCustodyTests=%d partRemovalTests=%d recoveryDiscoveryIntegrationTests=%d recoveryPartLoopIntegrationTests=%d phaseThreeTests=%d craneRecoveryLoopAdapterTests=%d tests=%d",
	BuildConfig.Environment,
	BuildConfig.BuildVersion,
	BuildConfig.SchemaVersion,
	BuildConfig.ContentVersion,
	baselineTestCount,
	contractTestCount,
	phaseOneTestCount,
	masterFoundationTestCount,
	phaseTwoTestCount,
	collectorDiscoveryTestCount,
	provenanceLedgerTestCount,
	atomicCustodyTestCount,
	partRemovalTestCount,
	recoveryDiscoveryIntegrationTestCount,
	recoveryPartLoopIntegrationTestCount,
	phaseThreeTestCount,
	craneRecoveryLoopAdapterTestCount,
	testCount
))
