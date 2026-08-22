--!strict

export type WeightedFloatBucket = {
	entryId: string,
	minimum: number,
	maximum: number,
	weight: number,
}

export type UniformDistribution = {
	kind: "Uniform",
	minimum: number,
	maximum: number,
}

export type WeightedBucketsDistribution = {
	kind: "WeightedBuckets",
	buckets: {WeightedFloatBucket},
}

export type BimodalDistribution = {
	kind: "Bimodal",
	lower: WeightedFloatBucket,
	upper: WeightedFloatBucket,
}

export type TruncatedNormalLikeDistribution = {
	kind: "TruncatedNormalLike",
	minimum: number,
	maximum: number,
	mean: number,
	spread: number,
	samples: number,
}

export type FloatDistribution = UniformDistribution | WeightedBucketsDistribution | BimodalDistribution | TruncatedNormalLikeDistribution

local FloatDistributionTypes = {
	KINDS = table.freeze({
		Uniform = "Uniform",
		WeightedBuckets = "WeightedBuckets",
		Bimodal = "Bimodal",
		TruncatedNormalLike = "TruncatedNormalLike",
	}),
}

function FloatDistributionTypes.isKind(value: any): boolean
	return type(value) == "string" and FloatDistributionTypes.KINDS[value] ~= nil
end

return table.freeze(FloatDistributionTypes)
