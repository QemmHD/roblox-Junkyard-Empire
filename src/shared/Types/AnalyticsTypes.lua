--!strict

export type AnalyticsEvent = {
	name: string,
	version: number,
	timestamp: number,
	userId: number?,
	sessionId: string,
	buildVersion: string,
	properties: {[string]: any},
}

local AnalyticsTypes = {}

return table.freeze(AnalyticsTypes)

