--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 3,
	BuildVersion = "0.5.3-crane-recovery-loop-adapter",
	ContentVersion = 4,
	SchemaVersion = 2,
	FeatureFlagVersion = 11,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
