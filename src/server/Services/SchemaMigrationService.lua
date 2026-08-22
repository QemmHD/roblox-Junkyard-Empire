--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)

local SchemaMigrationService = {}
SchemaMigrationService.__index = SchemaMigrationService

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

function SchemaMigrationService.new(targetVersion: number, migrations: {[number]: (any) -> any}, validator: (any) -> any)
	assert(ValueValidator.isNonNegativeInteger(targetVersion) and targetVersion >= 1, "target version must be positive")
	assert(type(migrations) == "table" and type(validator) == "function", "migration registry and validator are required")
	local self = setmetatable({}, SchemaMigrationService)
	self._targetVersion = targetVersion
	self._migrations = migrations
	self._validator = validator
	return self
end

function SchemaMigrationService:migrate(serialized: any)
	if type(serialized) ~= "table" or not ValueValidator.isNonNegativeInteger(serialized.schemaVersion) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.migration.input")
	end
	if serialized.schemaVersion > self._targetVersion then
		return Result.err(ErrorCodes.SCHEMA_UNSUPPORTED, "error.migration.future_schema")
	end

	local working = copy(serialized)
	while working.schemaVersion < self._targetVersion do
		local fromVersion = working.schemaVersion
		local migration = self._migrations[fromVersion]
		if type(migration) ~= "function" then
			return Result.err(ErrorCodes.MIGRATION_REQUIRED, "error.migration.missing_step")
		end
		local ok, migrated = pcall(migration, copy(working))
		if not ok or type(migrated) ~= "table" or migrated.schemaVersion ~= fromVersion + 1 then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.migration.step_failed")
		end
		working = migrated
	end

	local validation = self._validator(working)
	if not validation.ok then return validation end
	return Result.ok(working)
end

return SchemaMigrationService
