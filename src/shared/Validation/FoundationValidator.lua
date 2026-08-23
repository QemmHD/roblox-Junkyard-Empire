--!strict

local BuildConfig = require(script.Parent.Parent.Config.BuildConfig)
local FeatureFlags = require(script.Parent.Parent.Config.FeatureFlags)
local ContentRegistry = require(script.Parent.Parent.Definitions.ContentRegistry)
local InspectionConfig = require(script.Parent.Parent.Config.InspectionConfig)
local CustodyRecoveryLeaseConfig = require(script.Parent.Parent.Config.CustodyRecoveryLeaseConfig)
local VehicleTypes = require(script.Parent.Parent.Types.VehicleTypes)
local Result = require(script.Parent.Parent.Util.Result)
local ContentRegistryValidator = require(script.Parent.ContentRegistryValidator)
local InspectionConfigValidator = require(script.Parent.InspectionConfigValidator)

local FoundationValidator = {}

local deferredFlags = {
	"CoreDomainPrototype",
	"RemoteEndpoints",
	"AnalyticsDispatch",
	"Acquisition",
	"Inspection",
	"Repairs",
	"Disposition",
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

	if (BuildConfig.Phase ~= 1 and BuildConfig.Phase ~= 2)
		or FeatureFlags.FoundationArchitecture ~= true
		or FeatureFlags.FoundationDiagnostics ~= true then
		return Result.err("FOUNDATION_PHASE_ONE_FLAGS", "error.foundation.phase_one_flags")
	end
	if BuildConfig.Phase == 2 and FeatureFlags.WreckProbabilityInfrastructure ~= true then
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
	if FeatureFlags.CustodyJournalInfrastructure ~= true then
		return Result.err("FOUNDATION_CUSTODY_JOURNAL_FLAGS", "error.foundation.custody_journal_flags")
	end
	if FeatureFlags.CustodyStateHydrationInfrastructure ~= true then
		return Result.err("FOUNDATION_CUSTODY_HYDRATION_FLAGS", "error.foundation.custody_hydration_flags")
	end
	if FeatureFlags.CustodySnapshotInfrastructure ~= true then
		return Result.err("FOUNDATION_CUSTODY_SNAPSHOT_FLAGS", "error.foundation.custody_snapshot_flags")
	end
	if FeatureFlags.CustodyStartupRecoveryInfrastructure ~= true then
		return Result.err("FOUNDATION_CUSTODY_STARTUP_RECOVERY_FLAGS", "error.foundation.custody_startup_recovery_flags")
	end
	if FeatureFlags.CustodyRecoveryLeaseInfrastructure ~= true then
		return Result.err("FOUNDATION_CUSTODY_RECOVERY_LEASE_FLAGS", "error.foundation.custody_recovery_lease_flags")
	end
	if CustodyRecoveryLeaseConfig.Version ~= 1
		or type(CustodyRecoveryLeaseConfig.MaxEpoch) ~= "number"
		or CustodyRecoveryLeaseConfig.MaxEpoch < 1
		or CustodyRecoveryLeaseConfig.MaxEpoch % 1 ~= 0 then
		return Result.err("FOUNDATION_CUSTODY_RECOVERY_LEASE_CONFIG", "error.foundation.custody_recovery_lease_config")
	end

	for _, flagName in deferredFlags do
		if FeatureFlags[flagName] ~= false then
			return Result.err("FOUNDATION_SCOPE_LOCK", "error.foundation.scope_lock")
		end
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
		checks = 14 + #deferredFlags,
		environment = BuildConfig.Environment,
		buildVersion = BuildConfig.BuildVersion,
		vehicleDefinitionCount = contentValidation.value.vehicleCount,
		partDefinitionCount = contentValidation.value.partCount,
	})
end

return table.freeze(FoundationValidator)
