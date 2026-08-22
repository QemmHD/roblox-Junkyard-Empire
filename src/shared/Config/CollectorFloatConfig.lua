--!strict

local CollectorFloatConfig = {
	Version = 1,
	PercentileScale = 100,
	EstimatedRarityBands = table.freeze({
		table.freeze({ bandDefinitionId = "range_top_0_1_percent", maximumPercentileExclusive = 0.1 }),
		table.freeze({ bandDefinitionId = "range_top_1_percent", maximumPercentileExclusive = 1 }),
		table.freeze({ bandDefinitionId = "range_top_5_percent", maximumPercentileExclusive = 5 }),
		table.freeze({ bandDefinitionId = "range_top_15_percent", maximumPercentileExclusive = 15 }),
		table.freeze({ bandDefinitionId = "range_typical", maximumPercentileExclusive = 100.0000001 }),
	}),
}

return table.freeze(CollectorFloatConfig)
