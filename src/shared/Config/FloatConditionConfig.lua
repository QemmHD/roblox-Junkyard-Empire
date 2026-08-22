--!strict

local BANDS = table.freeze({
	table.freeze({ bandId = "exceptional", displayNameKey = "condition.exceptional", minimum = 0.00, maximumExclusive = 0.07 }),
	table.freeze({ bandId = "excellent", displayNameKey = "condition.excellent", minimum = 0.07, maximumExclusive = 0.15 }),
	table.freeze({ bandId = "used", displayNameKey = "condition.used", minimum = 0.15, maximumExclusive = 0.38 }),
	table.freeze({ bandId = "worn", displayNameKey = "condition.worn", minimum = 0.38, maximumExclusive = 0.45 }),
	table.freeze({ bandId = "salvage", displayNameKey = "condition.salvage", minimum = 0.45, maximumExclusive = 1.0000001 }),
})

local FloatConditionConfig = {
	Version = 1,
	Bands = BANDS,
}

function FloatConditionConfig.classify(value: number): string
	for _, band in BANDS do
		if value >= band.minimum and value < band.maximumExclusive then
			return band.bandId
		end
	end
	return "salvage"
end

return table.freeze(FloatConditionConfig)
