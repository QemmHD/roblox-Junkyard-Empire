--!strict

local PhaseThreeConfig = {
	RuntimeFolderName = "JunkyardEmpirePhase3Runtime",
	RemoteFolderName = "JunkyardEmpireRemotes",
	IntentRemoteName = "RecoveryIntent",
	StateRemoteName = "RecoveryState",
	InitialCash = 6_500,
	InitialAccessTier = 3,
	InitialStorageCapacity = 1,
	MaximumStorageCapacity = 2,
	TerminalDistance = 18,
	UpgradeDistance = 18,
	Presentation = table.freeze({
		FirstRevealSeconds = 5.8,
		RepeatRevealSeconds = 4.8,
		MinimumSkipSeconds = 1.6,
		ReducedMotionRevealSeconds = 0.35,
		DeliverySeconds = 6.1,
		ReducedMotionDeliverySeconds = 1.15,
	}),
	Upgrade = table.freeze({
		upgradeId = "exterior_storage_expansion",
		displayName = "Exterior Storage Expansion",
		cost = 2_200,
		capacityAdded = 1,
	}),
	SourcePresentation = table.freeze({
		municipal_tow_load = table.freeze({
			displayName = "MUNICIPAL TOW LOAD",
			shortName = "MUNICIPAL",
			segment = "ENTRY LOT",
			tone = "warning",
			character = "Cheap · damaged · common · hidden-gem upside",
			detail = "Local impounds and abandoned work vehicles. Rough inventory, low entry cost, and occasional overlooked value.",
		}),
		insurance_recovery = table.freeze({
			displayName = "INSURANCE RECOVERY",
			shortName = "INSURANCE",
			segment = "BALANCED LOT",
			tone = "technical",
			character = "Balanced · accident risk · stronger configurations",
			detail = "Regional insurance disposals. More complete vehicles, but structural accident damage remains a real risk.",
		}),
		collector_recovery = table.freeze({
			displayName = "COLLECTOR RECOVERY",
			shortName = "COLLECTOR",
			segment = "HIGH UPSIDE",
			tone = "positive",
			character = "Premium · rare history · condition still uncertain",
			detail = "Brokered estate and enthusiast inventory. Better configuration and history odds without guaranteed condition.",
		}),
	}),
	VisualFamilies = table.freeze({
		table.freeze({ id = "cinder_compact", displayName = "Cinder Compact", bodyStyle = "compact_hatch" }),
		table.freeze({ id = "brassline_sedan", displayName = "Brassline Sedan", bodyStyle = "sedan" }),
		table.freeze({ id = "foundry_coupe", displayName = "Foundry Coupe", bodyStyle = "muscle_coupe" }),
		table.freeze({ id = "harbor_pickup", displayName = "Harbor Pickup", bodyStyle = "pickup" }),
		table.freeze({ id = "railbird_sport", displayName = "Railbird Sport", bodyStyle = "sports_coupe" }),
	}),
}

return table.freeze(PhaseThreeConfig)
