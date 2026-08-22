--!strict

local CustodyJournalConfig = {
	Version = 1,
	MaxEntries = 256,
	MaxPendingEntries = 64,
}

return table.freeze(CustodyJournalConfig)
