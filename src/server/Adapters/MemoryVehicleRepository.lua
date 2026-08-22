--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local ErrorCodes = require(Shared.Util.ErrorCodes)
local Result = require(Shared.Util.Result)
local VehicleRecordValidator = require(Shared.Validation.VehicleRecordValidator)

local MemoryVehicleRepository = {}
MemoryVehicleRepository.__index = MemoryVehicleRepository

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, child in value do
		result[copy(key)] = copy(child)
	end
	return result
end

function MemoryVehicleRepository.new()
	local self = setmetatable({}, MemoryVehicleRepository)
	self._records = {}
	return self
end

function MemoryVehicleRepository:save(record: any)
	local validation = VehicleRecordValidator.validate(record)
	if not validation.ok then
		return validation
	end
	self._records[record.uid] = copy(record)
	return Result.ok(true)
end

function MemoryVehicleRepository:load(vehicleId: string)
	local record = self._records[vehicleId]
	if record == nil then
		return Result.err(ErrorCodes.NOT_FOUND, "error.vehicle.not_found")
	end
	return Result.ok(copy(record))
end

function MemoryVehicleRepository:count(): number
	local count = 0
	for _ in self._records do
		count += 1
	end
	return count
end

return MemoryVehicleRepository
