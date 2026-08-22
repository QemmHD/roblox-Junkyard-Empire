--!strict

export type VehicleState =
	"Candidate"
	| "Reserved"
	| "Acquired"
	| "InTransit"
	| "Stored"
	| "InBay"
	| "Listed"
	| "Sold"
	| "Dismantling"
	| "PartedOut"
	| "Scrapping"
	| "Scrapped"
	| "Displayed"

local VehicleTypes = {}

VehicleTypes.States = table.freeze({
	Candidate = "Candidate",
	Reserved = "Reserved",
	Acquired = "Acquired",
	InTransit = "InTransit",
	Stored = "Stored",
	InBay = "InBay",
	Listed = "Listed",
	Sold = "Sold",
	Dismantling = "Dismantling",
	PartedOut = "PartedOut",
	Scrapping = "Scrapping",
	Scrapped = "Scrapped",
	Displayed = "Displayed",
})

local allowedTransitions: {[string]: {[string]: boolean}} = {
	Candidate = { Reserved = true },
	Reserved = { Candidate = true, Acquired = true },
	Acquired = { InTransit = true },
	InTransit = { Stored = true },
	Stored = {
		InBay = true,
		Listed = true,
		Dismantling = true,
		Scrapping = true,
		Displayed = true,
	},
	InBay = { Stored = true },
	Listed = { Stored = true, Sold = true },
	Displayed = { Stored = true },
	Dismantling = { PartedOut = true },
	Scrapping = { Scrapped = true },
	Sold = {},
	PartedOut = {},
	Scrapped = {},
}

function VehicleTypes.isValidState(state: string): boolean
	return allowedTransitions[state] ~= nil
end

function VehicleTypes.canTransition(fromState: string, toState: string): boolean
	local transitions = allowedTransitions[fromState]
	return transitions ~= nil and transitions[toState] == true
end

return table.freeze(VehicleTypes)

