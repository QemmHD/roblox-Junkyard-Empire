--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FeatureFlags = require(Shared.Config.FeatureFlags)

if not FeatureFlags.CoreDomainPrototype then
	return
end

local AnalyticsDispatcher = require(script.Parent.Services.AnalyticsDispatcher)
local CoreLoopService = require(script.Parent.Services.CoreLoopService)
local IdService = require(script.Parent.Services.IdService)
local MemoryPersistenceAdapter = require(script.Parent.Adapters.MemoryPersistenceAdapter)
local MemoryVehicleRepository = require(script.Parent.Adapters.MemoryVehicleRepository)

local service = CoreLoopService.new({
	persistenceAdapter = MemoryPersistenceAdapter.new(),
	vehicleRepository = MemoryVehicleRepository.new(),
	analyticsDispatcher = AnalyticsDispatcher.new(nil),
})

local prototypeFolder = Instance.new("Folder")
prototypeFolder.Name = "CoreLoopPrototype"
prototypeFolder.Parent = Workspace

local playerParts: {[number]: BasePart} = {}

local function setStage(part: BasePart, prompt: ProximityPrompt, stage: string)
	part:SetAttribute("PrototypeStage", stage)
	if stage == "discover" then
		prompt.ActionText = "Discover Wreck"
	elseif stage == "inspect" then
		prompt.ActionText = "Inspect Wreck"
	elseif stage == "decide" then
		prompt.ActionText = "Acquire for $1,200"
	elseif stage == "owned" then
		prompt.Enabled = false
		part.Color = Color3.fromRGB(72, 122, 76)
	end
end

local function beginPlayer(player: Player)
	local sessionId = IdService.newSessionId()
	local started = service:beginSession(player.UserId, sessionId)
	if not started.ok then
		return
	end
	local seed = player.UserId % 2_000_000_000
	if seed == 0 then seed = 1 end
	local generated = service:generateWreck(player.UserId, seed)
	if not generated.ok then
		service:endSession(player.UserId)
		return
	end

	local part = Instance.new("Part")
	part.Name = "IroncladMuleWreck_" .. tostring(player.UserId)
	part.Anchored = true
	part.Size = Vector3.new(8, 2.5, 4)
	part.Material = Enum.Material.CorrodedMetal
	part.Color = Color3.fromRGB(104, 73, 48)
	part.Position = Vector3.new(0, 3, -14)
	part:SetAttribute("VehicleId", generated.value.vehicleId)
	part:SetAttribute("VehicleDefinitionId", generated.value.vehicleDefinitionId)
	part:SetAttribute("OwnerUserId", 0)
	part:SetAttribute("VehicleState", "Candidate")
	part.Parent = prototypeFolder
	playerParts[player.UserId] = part

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Ironclad Mule Wreck"
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	setStage(part, prompt, "discover")

	prompt.Triggered:Connect(function(triggeringPlayer)
		if triggeringPlayer ~= player then
			return
		end
		local stage = part:GetAttribute("PrototypeStage")
		if stage == "discover" then
			local result = service:discover(player.UserId, generated.value.vehicleId)
			if result.ok then setStage(part, prompt, "inspect") end
		elseif stage == "inspect" then
			local result = service:inspect(player.UserId, generated.value.vehicleId)
			if result.ok then
				part:SetAttribute("RevealedFault", result.value.faultDefinitionId)
				part:SetAttribute("RevealedPositiveTrait", result.value.positiveTraitDefinitionId)
				part:SetAttribute("EstimatedMinimum", result.value.estimatedMinimum)
				part:SetAttribute("EstimatedMaximum", result.value.estimatedMaximum)
				setStage(part, prompt, "decide")
			end
		elseif stage == "decide" then
			local decision = service:evaluateAcquisition(player.UserId, generated.value.vehicleId)
			if decision.ok and decision.value.canAcquire then
				local result = service:acquire(player.UserId, generated.value.vehicleId, IdService.newOperationId())
				if result.ok then
					part:SetAttribute("OwnerUserId", player.UserId)
					part:SetAttribute("VehicleState", result.value.vehicle.state)
					part:SetAttribute("CashRemaining", result.value.profile.currencies.cash)
					setStage(part, prompt, "owned")
				end
			end
		end
	end)
end

local function endPlayer(player: Player)
	service:endSession(player.UserId)
	local part = playerParts[player.UserId]
	if part then part:Destroy() end
	playerParts[player.UserId] = nil
end

Players.PlayerAdded:Connect(beginPlayer)
Players.PlayerRemoving:Connect(endPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(beginPlayer, player)
end

print("[JunkyardEmpire] Phase 1 core-loop prototype ready")
