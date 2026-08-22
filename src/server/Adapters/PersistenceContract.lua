--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)

local PersistenceContract = {}

local requiredMethods = table.freeze({
	"acquireSession",
	"heartbeatSession",
	"releaseSession",
	"load",
	"save",
	"loadVehicle",
	"saveVehicle",
	"loadPart",
	"savePart",
	"appendTransaction",
	"getTransaction",
})

function PersistenceContract.validateAdapter(adapter: any)
	if type(adapter) ~= "table" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.persistence.adapter")
	end
	for _, methodName in requiredMethods do
		if type(adapter[methodName]) ~= "function" then
			return Result.err(ErrorCodes.VALIDATION_FAILED, "error.persistence.method_missing")
		end
	end
	return Result.ok(adapter)
end

return table.freeze(PersistenceContract)
