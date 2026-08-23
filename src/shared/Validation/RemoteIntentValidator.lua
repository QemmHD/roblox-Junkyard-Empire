--!strict

local IntentSchemas = require(script.Parent.Parent.Net.IntentSchemas)
local ErrorCodes = require(script.Parent.Parent.Util.ErrorCodes)
local Id = require(script.Parent.Parent.Util.Id)
local Result = require(script.Parent.Parent.Util.Result)

local RemoteIntentValidator = {}

local validators = {
	operation_id = Id.isOperationId,
	definition_id = Id.isDefinitionId,
	boolean = function(value: any): boolean
		return type(value) == "boolean"
	end,
	vehicle_id = function(value: any): boolean
		return Id.isUniqueId(value, "veh")
	end,
}

function RemoteIntentValidator.validate(intentName: any, payload: any)
	if not Id.isDefinitionId(intentName) or type(payload) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.remote.malformed")
	end

	local schema = IntentSchemas[intentName]
	if schema == nil then
		return Result.err(ErrorCodes.NOT_FOUND, "error.remote.intent_unknown")
	end

	for argumentName in payload do
		if schema.arguments[argumentName] == nil then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.remote.argument_unknown")
		end
	end

	for argumentName, argumentSchema in schema.arguments do
		local value = payload[argumentName]
		if argumentSchema.required and value == nil then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.remote.argument_missing")
		end
		if value ~= nil and type(value) ~= argumentSchema.valueType then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.remote.argument_type")
		end
		local validator = validators[argumentSchema.validator]
		if value ~= nil and (validator == nil or not validator(value)) then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.remote.argument_value")
		end
	end

	return Result.ok({
		intentName = intentName,
		version = schema.version,
		payload = payload,
	})
end

return table.freeze(RemoteIntentValidator)
