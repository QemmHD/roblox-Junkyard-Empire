--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 2,
	BuildVersion = "0.4.8-custody-recovery-lease",
	ContentVersion = 4,
	SchemaVersion = 2,
	FeatureFlagVersion = 12,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
