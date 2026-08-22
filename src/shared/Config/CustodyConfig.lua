--!strict

local CustodyConfig = {
	Version = 1,
	TransferableVehicleStates = table.freeze({
		InTransit = true,
		Stored = true,
		Displayed = true,
		Listed = true,
	}),
}

return table.freeze(CustodyConfig)
