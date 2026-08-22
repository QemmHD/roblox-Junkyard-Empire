--!strict

local BuildConfig = require(script.Parent.Parent.Config.BuildConfig)
local FeatureFlags = require(script.Parent.Parent.Config.FeatureFlags)
local VehicleTypes = require(script.Parent.Parent.Types.VehicleTypes)
local Result = require(script.Parent.Parent.Util.Result)

local FoundationValidator = {}

local deferredFlags = {
	"RemoteEndpoints",
	"AnalyticsDispatch",
	"Repairs",
	"Disposition",
	"Persistence",
	"Monetization",
	"MultiplayerEconomy",
}

function FoundationValidator.validate()
	if BuildConfig.Environment ~= "Development" then
		return Result.err("FOUNDATION_ENVIRONMENT", "error.foundation.environment")
	end

	if BuildConfig.DebugEnabled ~= true then
		return Result.err("FOUNDATION_DEBUG_DISABLED", "error.foundation.debug_disabled")
	end

	for _, versionName in { "ContentVersion", "SchemaVersion", "FeatureFlagVersion" } do
		local value = BuildConfig[versionName]
		if type(value) ~= "number" or value < 1 or value % 1 ~= 0 then
			return Result.err("FOUNDATION_VERSION", "error.foundation.invalid_version")
		end
	end

	if BuildConfig.Phase ~= 1
		or FeatureFlags.CoreDomainPrototype ~= true
		or FeatureFlags.Acquisition ~= true
		or FeatureFlags.Inspection ~= true
		or FeatureFlags.EconomyMutations ~= true then
		return Result.err("FOUNDATION_PHASE_ONE_FLAGS", "error.foundation.phase_one_flags")
	end

	for _, flagName in deferredFlags do
		if FeatureFlags[flagName] ~= false then
			return Result.err("FOUNDATION_SCOPE_LOCK", "error.foundation.scope_lock")
		end
	end

	if not VehicleTypes.canTransition("Candidate", "Reserved") then
		return Result.err("FOUNDATION_TRANSITION_MISSING", "error.foundation.transition_missing")
	end

	if VehicleTypes.canTransition("Candidate", "Sold") then
		return Result.err("FOUNDATION_TRANSITION_UNSAFE", "error.foundation.transition_unsafe")
	end

	return Result.ok({
		checks = 7 + #deferredFlags,
		environment = BuildConfig.Environment,
		buildVersion = BuildConfig.BuildVersion,
	})
end

return table.freeze(FoundationValidator)
