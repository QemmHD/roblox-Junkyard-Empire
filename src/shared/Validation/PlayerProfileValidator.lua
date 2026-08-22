--!strict

local PlayerProfileTypes = require(script.Parent.Parent.Types.PlayerProfileTypes)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)
local ValueValidator = require(script.Parent.ValueValidator)

local PlayerProfileValidator = {}

local function validateDefinitionSet(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for definitionId, enabled in value do
		if not Id.isDefinitionId(definitionId) or type(enabled) ~= "boolean" then
			return false
		end
	end
	return true
end

local function validateReferenceArray(value: any, prefix: string): boolean
	if not ValueValidator.isArray(value) then
		return false
	end
	local seen: {[string]: boolean} = {}
	for _, uid in value do
		if not Id.isUniqueId(uid, prefix) or seen[uid] then
			return false
		end
		seen[uid] = true
	end
	return true
end

function PlayerProfileValidator.classifySchemaVersion(schemaVersion: any): string
	if not ValueValidator.isNonNegativeInteger(schemaVersion) then
		return "invalid"
	end
	if schemaVersion < PlayerProfileTypes.CURRENT_SCHEMA_VERSION then
		return "migration_required"
	end
	if schemaVersion > PlayerProfileTypes.CURRENT_SCHEMA_VERSION then
		return "unsupported"
	end
	return "current"
end

function PlayerProfileValidator.validate(profile: any)
	if type(profile) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.type")
	end

	local versionState = PlayerProfileValidator.classifySchemaVersion(profile.schemaVersion)
	if versionState == "migration_required" then
		return Result.err(ErrorCodes.MIGRATION_REQUIRED, "error.profile.migration_required")
	elseif versionState == "unsupported" then
		return Result.err(ErrorCodes.SCHEMA_UNSUPPORTED, "error.profile.schema_unsupported")
	elseif versionState ~= "current" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.schema")
	end

	if not Id.isProfileId(profile.profileId)
		or not ValueValidator.isNonNegativeInteger(profile.userId)
		or profile.userId <= 0
		or profile.profileId ~= "profile_" .. tostring(profile.userId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.identity")
	end

	for _, timestampName in { "createdAt", "updatedAt", "lastJoinAt" } do
		if not ValueValidator.isNonNegativeInteger(profile[timestampName]) then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.timestamp")
		end
	end

	if type(profile.currencies) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.currencies")
	end
	for currencyId, amount in profile.currencies do
		if not Id.isDefinitionId(currencyId) or not ValueValidator.isNonNegativeInteger(amount) then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.currency_entry")
		end
	end

	if type(profile.progression) ~= "table"
		or not ValueValidator.isNonNegativeInteger(profile.progression.reputation)
		or not Id.isDefinitionId(profile.progression.businessTierDefinitionId)
		or not validateDefinitionSet(profile.progression.unlockedDefinitionIds) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.progression")
	end

	if type(profile.property) ~= "table"
		or not Id.isDefinitionId(profile.property.propertyDefinitionId)
		or not validateDefinitionSet(profile.property.unlockedNodeDefinitionIds)
		or not ValueValidator.isArray(profile.property.vehicleSlotIds) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.property")
	end

	if not validateReferenceArray(profile.vehicleIds, "veh")
		or not validateReferenceArray(profile.partIds, "part") then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.references")
	end

	if type(profile.collection) ~= "table"
		or not validateDefinitionSet(profile.collection.discoveredDefinitionIds)
		or not validateDefinitionSet(profile.collection.milestoneDefinitionIds) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.collection")
	end

	if type(profile.settings) ~= "table"
		or not ValueValidator.isFiniteNumber(profile.settings.musicVolume)
		or profile.settings.musicVolume < 0 or profile.settings.musicVolume > 1
		or not ValueValidator.isFiniteNumber(profile.settings.effectsVolume)
		or profile.settings.effectsVolume < 0 or profile.settings.effectsVolume > 1
		or type(profile.settings.reducedMotion) ~= "boolean"
		or not ValueValidator.isFiniteNumber(profile.settings.steeringSensitivity)
		or profile.settings.steeringSensitivity < 0.25 or profile.settings.steeringSensitivity > 2 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.settings")
	end

	if type(profile.entitlements) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.entitlements")
	end
	for entitlementId, entitlement in profile.entitlements do
		if not Id.isDefinitionId(entitlementId)
			or type(entitlement) ~= "table"
			or not Id.isDefinitionId(entitlement.definitionId)
			or not ValueValidator.isNonNegativeInteger(entitlement.grantedAt)
			or (entitlement.expiresAt ~= nil and not ValueValidator.isNonNegativeInteger(entitlement.expiresAt)) then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.profile.entitlement_entry")
		end
	end

	return Result.ok(profile)
end

return table.freeze(PlayerProfileValidator)

