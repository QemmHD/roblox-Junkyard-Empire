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
if BuildConfig.DebugEnabled then
	local FoundationContractTest = require(script.Parent.Tests.FoundationContractTest)
	testCount = FoundationContractTest.run()
end

print(string.format(
	"[JunkyardEmpire] Foundation ready | environment=%s build=%s schema=%d content=%d tests=%d",
	BuildConfig.Environment,
	BuildConfig.BuildVersion,
	BuildConfig.SchemaVersion,
	BuildConfig.ContentVersion,
	testCount
))

