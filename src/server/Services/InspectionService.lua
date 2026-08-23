--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local InspectionConfig = require(Shared.Config.InspectionConfig)
local InspectionTypes = require(Shared.Types.InspectionTypes)
local DeepFreeze = require(Shared.Util.DeepFreeze)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local Id = require(Shared.Util.Id)
local Result = require(Shared.Util.Result)
local ValueValidator = require(Shared.Validation.ValueValidator)
local InspectionConfigValidator = require(Shared.Validation.InspectionConfigValidator)
local InspectionProgressValidator = require(Shared.Validation.InspectionProgressValidator)
local RecoveryResultValidator = require(Shared.Validation.RecoveryResultValidator)
local DiscoveryProjectionService = require(script.Parent.DiscoveryProjectionService)

local InspectionService = {}
InspectionService.__index = InspectionService

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function response(progress: any, view: any, replayed: boolean?)
	local result = Result.ok({ progress = DeepFreeze.copy(progress), view = view })
	if replayed then result.replayed = true end
	return result
end

function InspectionService.new(options: any)
	assert(type(options) == "table" and type(options.contentRegistry) == "table", "contentRegistry required")
	local config = options.inspectionConfig or InspectionConfig
	local configValidation = InspectionConfigValidator.validate(config)
	assert(configValidation.ok, "valid inspectionConfig required")
	local self = setmetatable({}, InspectionService)
	self._contentRegistry = options.contentRegistry
	self._config = config
	self._clock = options.clock or os.time
	self._recoveriesByVehicleId = {}
	self._progressByPlayerId = {}
	self._actionsById = {}
	self._beforeActionCommit = nil
	for _, action in config.Actions do self._actionsById[action.actionDefinitionId] = action end
	return self
end

function InspectionService:setBeforeActionCommit(hook: any)
	if type(hook) ~= "function" then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection.action_hook")
	end
	if self._beforeActionCommit ~= nil then
		return Result.err(ErrorCodes.CONFLICT, "error.inspection.action_hook_registered")
	end
	self._beforeActionCommit = hook
	return Result.ok(true)
end

function InspectionService:_recoveryFor(playerUserId: number, vehicleId: string)
	local recovery = self._recoveriesByVehicleId[vehicleId]
	if recovery == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.inspection.recovery") end
	if recovery.playerUserId ~= playerUserId then return Result.err(ErrorCodes.UNAUTHORIZED, "error.inspection.owner") end
	return Result.ok(recovery)
end

function InspectionService:_snapshot(recovery: any, progress: any, replayed: boolean?)
	local view = DiscoveryProjectionService.build(recovery, progress, self._contentRegistry, self._config)
	if not view.ok then return view end
	return response(progress, view.value, replayed)
end

function InspectionService:registerRecovery(recovery: any)
	local validation = RecoveryResultValidator.validate(recovery)
	if not validation.ok then return validation end
	if self._contentRegistry.vehicles[recovery.vehicleRecord.definitionId] == nil then
		return Result.err(ErrorCodes.NOT_FOUND, "error.inspection.vehicle_definition")
	end
	for _, partRecord in recovery.partRecords do
		if self._contentRegistry.parts[partRecord.definitionId] == nil then
			return Result.err(ErrorCodes.NOT_FOUND, "error.inspection.part_definition")
		end
	end
	local vehicleId = recovery.vehicleRecord.uid
	local existing = self._recoveriesByVehicleId[vehicleId]
	if existing ~= nil then
		if existing.auditId ~= recovery.auditId or existing.playerUserId ~= recovery.playerUserId then
			return Result.err(ErrorCodes.CONFLICT, "error.inspection.vehicle_conflict")
		end
		local replay = Result.ok({ vehicleId = vehicleId, recoveryAuditId = recovery.auditId })
		replay.replayed = true
		return replay
	end
	self._recoveriesByVehicleId[vehicleId] = DeepFreeze.copy(recovery)
	return Result.ok({ vehicleId = vehicleId, recoveryAuditId = recovery.auditId })
end

function InspectionService:beginInspection(playerUserId: number, vehicleId: string)
	if not ValueValidator.isNonNegativeInteger(playerUserId) or playerUserId <= 0 or not Id.isUniqueId(vehicleId, "veh") then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection.begin")
	end
	local recoveryResult = self:_recoveryFor(playerUserId, vehicleId)
	if not recoveryResult.ok then return recoveryResult end
	local recovery = recoveryResult.value
	local playerProgress = self._progressByPlayerId[playerUserId]
	local existing = playerProgress and playerProgress[vehicleId]
	if existing ~= nil then return self:_snapshot(recovery, existing, true) end
	local now = self._clock()
	if not ValueValidator.isNonNegativeInteger(now) then return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.inspection.clock") end
	local progress = {
		schemaVersion = InspectionTypes.CURRENT_SCHEMA_VERSION,
		playerUserId = playerUserId,
		vehicleId = vehicleId,
		recoveryAuditId = recovery.auditId,
		revealedFactDefinitionIds = {},
		completedActionDefinitionIds = {},
		revision = 0,
		startedAt = now,
		updatedAt = now,
	}
	local validation = InspectionProgressValidator.validateAgainstConfig(progress, self._config)
	if not validation.ok then return validation end
	if playerProgress == nil then playerProgress = {} self._progressByPlayerId[playerUserId] = playerProgress end
	playerProgress[vehicleId] = progress
	return self:_snapshot(recovery, progress)
end

function InspectionService:performAction(playerUserId: number, vehicleId: string, actionDefinitionId: string)
	if not ValueValidator.isNonNegativeInteger(playerUserId) or playerUserId <= 0
		or not Id.isUniqueId(vehicleId, "veh") or not Id.isDefinitionId(actionDefinitionId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection.action")
	end
	local action = self._actionsById[actionDefinitionId]
	if action == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.inspection.action_definition") end
	local recoveryResult = self:_recoveryFor(playerUserId, vehicleId)
	if not recoveryResult.ok then return recoveryResult end
	local playerProgress = self._progressByPlayerId[playerUserId]
	local progress = playerProgress and playerProgress[vehicleId]
	if progress == nil then return Result.err(ErrorCodes.INVALID_STATE, "error.inspection.not_started") end
	if progress.completedActionDefinitionIds[actionDefinitionId] then
		return self:_snapshot(recoveryResult.value, progress, true)
	end
	for _, requiredActionDefinitionId in action.requiredActionDefinitionIds do
		if not progress.completedActionDefinitionIds[requiredActionDefinitionId] then
			return Result.err(ErrorCodes.INVALID_STATE, "error.inspection.prerequisite")
		end
	end

	local now = self._clock()
	if not ValueValidator.isNonNegativeInteger(now) then return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.inspection.clock") end
	local nextProgress = copy(progress)
	nextProgress.completedActionDefinitionIds[actionDefinitionId] = true
	for _, factDefinitionId in action.revealFactDefinitionIds do nextProgress.revealedFactDefinitionIds[factDefinitionId] = true end
	nextProgress.revision += 1
	nextProgress.updatedAt = math.max(nextProgress.updatedAt, now)
	local validation = InspectionProgressValidator.validateAgainstConfig(nextProgress, self._config)
	if not validation.ok then return validation end
	if self._beforeActionCommit ~= nil then
		local hookOk, hookOutcome = pcall(self._beforeActionCommit, DeepFreeze.copy({
			playerUserId = playerUserId,
			vehicleId = vehicleId,
			recoveryAuditId = recoveryResult.value.auditId,
			actionDefinitionId = actionDefinitionId,
			currentRevision = progress.revision,
			nextRevision = nextProgress.revision,
		}))
		if not hookOk or type(hookOutcome) ~= "table" or type(hookOutcome.ok) ~= "boolean" then
			return Result.err(ErrorCodes.INTERNAL_FAILURE, "error.inspection.action_hook_exception")
		end
		if not hookOutcome.ok then return hookOutcome end
	end
	local snapshot = self:_snapshot(recoveryResult.value, nextProgress)
	if not snapshot.ok then return snapshot end
	playerProgress[vehicleId] = nextProgress
	return snapshot
end

function InspectionService:getView(playerUserId: number, vehicleId: string)
	if not ValueValidator.isNonNegativeInteger(playerUserId) or playerUserId <= 0 or not Id.isUniqueId(vehicleId, "veh") then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection.view")
	end
	local recoveryResult = self:_recoveryFor(playerUserId, vehicleId)
	if not recoveryResult.ok then return recoveryResult end
	local playerProgress = self._progressByPlayerId[playerUserId]
	local progress = playerProgress and playerProgress[vehicleId]
	if progress == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.inspection.progress") end
	return self:_snapshot(recoveryResult.value, progress)
end

function InspectionService:clearPlayer(playerUserId: number)
	if not ValueValidator.isNonNegativeInteger(playerUserId) or playerUserId <= 0 then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection.player")
	end
	self._progressByPlayerId[playerUserId] = nil
	return Result.ok(true)
end

function InspectionService:removeRecovery(vehicleId: string, recoveryAuditId: string)
	if not Id.isUniqueId(vehicleId, "veh") or not Id.isOperationId(recoveryAuditId) then
		return Result.err(ErrorCodes.VALIDATION_FAILED, "error.inspection.remove")
	end
	local recovery = self._recoveriesByVehicleId[vehicleId]
	if recovery == nil then return Result.err(ErrorCodes.NOT_FOUND, "error.inspection.recovery") end
	if recovery.auditId ~= recoveryAuditId then return Result.err(ErrorCodes.CONFLICT, "error.inspection.audit") end
	self._recoveriesByVehicleId[vehicleId] = nil
	for _, playerProgress in self._progressByPlayerId do playerProgress[vehicleId] = nil end
	return Result.ok(true)
end

return InspectionService
