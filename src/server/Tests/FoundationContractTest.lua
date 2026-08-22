--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local SourceSyncSentinel = require(Shared.Config.SourceSyncSentinel)
local VehicleTypes = require(Shared.Types.VehicleTypes)
local Result = require(Shared.Util.Result)
local FoundationValidator = require(Shared.Validation.FoundationValidator)

local FoundationContractTest = {}

local function expect(condition: boolean, message: string)
	if not condition then
		error(message, 2)
	end
end

function FoundationContractTest.run(): number
	local checks = 0

	local function check(condition: boolean, message: string)
		expect(condition, message)
		checks += 1
	end

	check(BuildConfig.Environment == "Development", "development environment must be explicit")
	check(BuildConfig.SchemaVersion == 2, "master foundation record schema version must be explicit")
	check(FeatureFlags.Monetization == false, "monetization must remain locked")
	check(FeatureFlags.MultiplayerEconomy == false, "multiplayer economy must remain locked")
	check(SourceSyncSentinel.MappingVersion == 1, "source sync mapping version must be explicit")
	check(SourceSyncSentinel.Marker == "phase0_source_sync_2026_08_22", "source sync sentinel must match filesystem authority")
	check(VehicleTypes.isValidState("Stored"), "Stored must be a valid state")
	check(VehicleTypes.canTransition("Candidate", "Reserved"), "candidate reservation must be legal")
	check(VehicleTypes.canTransition("Stored", "InBay"), "stored vehicle must be able to enter a bay")
	check(not VehicleTypes.canTransition("Candidate", "Sold"), "candidate cannot skip to sold")
	check(not VehicleTypes.canTransition("Sold", "Stored"), "sold is terminal")
	check(Result.ok("value").ok == true, "success result contract failed")
	check(Result.err("TEST", "error.test").ok == false, "failure result contract failed")
	check(FoundationValidator.validate().ok == true, "foundation validator rejected valid configuration")

	return checks
end

return table.freeze(FoundationContractTest)
