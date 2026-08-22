--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 2,
	BuildVersion = "0.4.7-custody-startup-recovery",
	ContentVersion = 4,
	SchemaVersion = 2,
	FeatureFlagVersion = 11,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
