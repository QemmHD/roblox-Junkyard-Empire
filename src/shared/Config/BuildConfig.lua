--!strict

local BuildConfig = {
	Environment = "Development",
	Phase = 2,
	BuildVersion = "0.4.6-custody-snapshot-repository",
	ContentVersion = 4,
	SchemaVersion = 2,
	FeatureFlagVersion = 10,
	DataStoreNamespace = "JunkyardEmpire_Development_v1",
	DebugEnabled = true,
}

return table.freeze(BuildConfig)
