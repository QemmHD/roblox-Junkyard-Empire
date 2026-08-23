--!strict

local BuildConfig = require(script.Parent.Parent.Config.BuildConfig)
local FeatureFlags = require(script.Parent.Parent.Config.FeatureFlags)
local ContentRegistry = require(script.Parent.Parent.Definitions.ContentRegistry)
local InspectionConfig = require(script.Parent.Parent.Config.InspectionConfig)
local VehicleTypes = require(script.Parent.Parent.Types.VehicleTypes)
local Result = require(script.Parent.Parent.Util.Result)
local ContentRegistryValidator = require(script.Parent.ContentRegistryValidator)
local InspectionConfigValidator = require(script.Parent.InspectionConfigValidator)

local FoundationValidator = {}

local alwaysDeferredFlags = {
	"CoreDomainPrototype",
	"AnalyticsDispatch",
	"Inspection",
	"Repairs",
	"Persistence",
	"EconomyMutations",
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

	if (BuildConfig.Phase < 1 or BuildConfig.Phase > 3)
		or FeatureFlags.FoundationArchitecture ~= true
		or FeatureFlags.FoundationDiagnostics ~= true then
		return Result.err("FOUNDATION_PHASE_ONE_FLAGS", "error.foundation.phase_one_flags")
	end
	if BuildConfig.Phase >= 2 and FeatureFlags.WreckProbabilityInfrastructure ~= true then
		return Result.err("FOUNDATION_PHASE_TWO_FLAGS", "error.foundation.phase_two_flags")
	end
	if FeatureFlags.CollectorDiscoveryInfrastructure ~= true then
		return Result.err("FOUNDATION_DISCOVERY_FLAGS", "error.foundation.discovery_flags")
	end
	if FeatureFlags.ProvenanceInfrastructure ~= true then
		return Result.err("FOUNDATION_PROVENANCE_FLAGS", "error.foundation.provenance_flags")
	end
	if FeatureFlags.AtomicCustodyInfrastructure ~= true then
		return Result.err("FOUNDATION_CUSTODY_FLAGS", "error.foundation.custody_flags")
	end
	if FeatureFlags.PartRemovalInfrastructure ~= true then
		return Result.err("FOUNDATION_PART_REMOVAL_FLAGS", "error.foundation.part_removal_flags")
	end
	if FeatureFlags.RecoveryDiscoveryIntegrationInfrastructure ~= true then
		return Result.err("FOUNDATION_RECOVERY_DISCOVERY_FLAGS", "error.foundation.recovery_discovery_flags")
	end
	if FeatureFlags.RecoveryPartLoopInfrastructure ~= true then
		return Result.err("FOUNDATION_RECOVERY_PART_LOOP_FLAGS", "error.foundation.recovery_part_loop_flags")
	end

	for _, flagName in alwaysDeferredFlags do
		if FeatureFlags[flagName] ~= false then
			return Result.err("FOUNDATION_SCOPE_LOCK", "error.foundation.scope_lock")
		end
	end
	if BuildConfig.Phase <= 2 then
		for _, flagName in { "RemoteEndpoints", "Acquisition", "Disposition" } do
			if FeatureFlags[flagName] ~= false then
				return Result.err("FOUNDATION_SCOPE_LOCK", "error.foundation.scope_lock")
			end
		end
	elseif FeatureFlags.CraneRecoveryVerticalSlice ~= true
		or FeatureFlags.PropertyUpgradePrototype ~= true
		or FeatureFlags.RemoteEndpoints ~= true
		or FeatureFlags.Acquisition ~= true
		or FeatureFlags.Disposition ~= true then
		return Result.err("FOUNDATION_PHASE_THREE_FLAGS", "error.foundation.phase_three_flags")
	end

	local contentValidation = ContentRegistryValidator.validate(ContentRegistry)
	if not contentValidation.ok then
		return contentValidation
	end
	local inspectionValidation = InspectionConfigValidator.validate(InspectionConfig)
	if not inspectionValidation.ok then return inspectionValidation end

	if not VehicleTypes.canTransition("Candidate", "Reserved") then
		return Result.err("FOUNDATION_TRANSITION_MISSING", "error.foundation.transition_missing")
	end

	if VehicleTypes.canTransition("Candidate", "Sold") then
		return Result.err("FOUNDATION_TRANSITION_UNSAFE", "error.foundation.transition_unsafe")
	end

	return Result.ok({
		checks = 20 + #alwaysDeferredFlags,
		environment = BuildConfig.Environment,
		buildVersion = BuildConfig.BuildVersion,
		vehicleDefinitionCount = contentValidation.value.vehicleCount,
		partDefinitionCount = contentValidation.value.partCount,
	})
end

return table.freeze(FoundationValidator)
