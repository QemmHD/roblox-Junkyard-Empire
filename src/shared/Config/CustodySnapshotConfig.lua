--!strict

local CustodySnapshotConfig = {
	Version = 1,
	MaxSnapshots = 64,
	MaxPartRecords = 64,
}

return table.freeze(CustodySnapshotConfig)
