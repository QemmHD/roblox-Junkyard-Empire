--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FeatureFlags = require(Shared.Config.FeatureFlags)
local PhaseThreeConfig = require(Shared.Config.PhaseThreeConfig)

if not FeatureFlags.CraneRecoveryVerticalSlice then
	return
end

local WreckPoolRegistry = require(script.Parent.Definitions.WreckPoolRegistry)
local AnalyticsDispatcher = require(script.Parent.Services.AnalyticsDispatcher)
local DevelopmentMemoryAnalytics = require(script.Parent.Services.DevelopmentMemoryAnalytics)
local IdService = require(script.Parent.Services.IdService)
local InspectionService = require(script.Parent.Services.InspectionService)
local PartRemovalService = require(script.Parent.Services.PartRemovalService)
local PhaseThreeWorldBuilder = require(script.Parent.Services.PhaseThreeWorldBuilder)
local ProvenanceLedgerService = require(script.Parent.Services.ProvenanceLedgerService)
local RecoveryDiscoveryIntegrationService = require(script.Parent.Services.RecoveryDiscoveryIntegrationService)
local RecoveryExperienceService = require(script.Parent.Services.RecoveryExperienceService)
local RecoveryPartLoopService = require(script.Parent.Services.RecoveryPartLoopService)
local RemoteSecurityService = require(script.Parent.Services.RemoteSecurityService)
local ServerSeedService = require(script.Parent.Services.ServerSeedService)

local ContentRegistry = require(Shared.Definitions.ContentRegistry)

local existingRemotes = ReplicatedStorage:FindFirstChild(PhaseThreeConfig.RemoteFolderName)
if existingRemotes then existingRemotes:Destroy() end
local remoteFolder = Instance.new("Folder")
remoteFolder.Name = PhaseThreeConfig.RemoteFolderName
remoteFolder:SetAttribute("PhaseThreeApprovedIntentBoundary", true)
remoteFolder.Parent = ReplicatedStorage

local intentRemote = Instance.new("RemoteFunction")
intentRemote.Name = PhaseThreeConfig.IntentRemoteName
intentRemote.Parent = remoteFolder
local stateRemote = Instance.new("RemoteEvent")
stateRemote.Name = PhaseThreeConfig.StateRemoteName
stateRemote.Parent = remoteFolder

local memoryAnalytics = DevelopmentMemoryAnalytics.new()
local analyticsDispatcher = AnalyticsDispatcher.new(function(event)
	memoryAnalytics:write(event)
end)
local seedService = ServerSeedService.new()
local world = PhaseThreeWorldBuilder.new()
local worldRefs = world:build()
local security = RemoteSecurityService.new()
local activeLotUserId: number? = nil
local activeSequences: {[number]: boolean} = {}

local provenanceLedger = ProvenanceLedgerService.new()
local inspection = InspectionService.new({ contentRegistry = ContentRegistry })
local recoveryDiscovery = RecoveryDiscoveryIntegrationService.new({
	inspectionService = inspection,
	provenanceLedgerService = provenanceLedger,
})
local partRemoval = PartRemovalService.new({
	provenanceLedger = provenanceLedger,
	contentRegistry = ContentRegistry,
})
local recoveryPartLoop = RecoveryPartLoopService.new({
	recoveryDiscoveryIntegration = recoveryDiscovery,
	inspectionService = inspection,
	provenanceLedgerService = provenanceLedger,
	partRemovalService = partRemoval,
	contentRegistry = ContentRegistry,
})

local experience = RecoveryExperienceService.new({
	poolRegistry = WreckPoolRegistry,
	contentRegistry = ContentRegistry,
	seedSource = function() return seedService:nextSeed() end,
	analyticsDispatcher = analyticsDispatcher,
	recoveryPartLoopService = recoveryPartLoop,
})

local function clientResult(result: any): any
	if result.ok then
		return { ok = true, value = result.value, replayed = result.replayed == true }
	end
	return { ok = false, code = result.code, messageKey = result.messageKey, replayed = result.replayed == true }
end

local function send(player: Player, kind: string, value: any?)
	if player.Parent == Players then
		stateRemote:FireClient(player, { kind = kind, value = value })
	end
end

local function isNear(player: Player, target: BasePart?, maximumDistance: number): boolean
	if target == nil then return false end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root:IsA("BasePart") and (root.Position - target.Position).Magnitude <= maximumDistance
end

local function beginPlayer(player: Player)
	local begun = experience:beginSession(player.UserId, IdService.newSessionId())
	if begun.ok then send(player, "state_updated", begun.value) end
end

local function revealWait(userId: number, recoveryOperationId: string, duration: number): number
	local elapsed = 0
	while elapsed < duration do
		local step = math.min(0.1, duration - elapsed)
		task.wait(step)
		elapsed += step
		if elapsed >= PhaseThreeConfig.Presentation.MinimumSkipSeconds
			and experience:isSkipRequested(userId, recoveryOperationId) then
			break
		end
	end
	return elapsed
end

local function runPresentation(player: Player, recoveryOperationId: string, reducedMotion: boolean, firstRecovery: boolean)
	activeSequences[player.UserId] = true
	local recovered = experience:getCommittedRecovery(recoveryOperationId)
	local beginReveal = experience:beginReveal(player.UserId, recoveryOperationId)
	if not recovered.ok or not beginReveal.ok then
		activeSequences[player.UserId] = nil
		return
	end
	local commit = beginReveal.value.commit
	world:setTerminalActive(true)
	local prepared, prepareError = pcall(function()
		world:prepareDelivery(recovered.value, commit)
	end)
	if not prepared then
		local restored = experience:recoverPresentation(player.UserId, recoveryOperationId)
		if restored.ok then
			pcall(function() world:recoverDelivery(recovered.value, commit) end)
			send(player, "presentation_recovered", restored.value)
		end
		world:setTerminalActive(false)
		activeSequences[player.UserId] = nil
		print("[JunkyardEmpire][Phase3Recovery] presentation recovered before reveal: " .. tostring(prepareError))
		return
	end

	local revealDuration = if reducedMotion
		then PhaseThreeConfig.Presentation.ReducedMotionRevealSeconds
		else (if firstRecovery then PhaseThreeConfig.Presentation.FirstRevealSeconds else PhaseThreeConfig.Presentation.RepeatRevealSeconds)
	send(player, "reveal_started", {
		commit = commit,
		duration = revealDuration,
		reducedMotion = reducedMotion,
	})
	revealWait(player.UserId, recoveryOperationId, revealDuration)

	local beginDelivery = experience:beginDelivery(player.UserId, recoveryOperationId)
	if not beginDelivery.ok then
		local restored = experience:recoverPresentation(player.UserId, recoveryOperationId)
		if restored.ok then world:recoverDelivery(recovered.value, commit) send(player, "presentation_recovered", restored.value) end
		world:setTerminalActive(false)
		activeSequences[player.UserId] = nil
		return
	end
	send(player, "result_locked", beginDelivery.value)
	send(player, "crane_delivery_started", {
		commit = commit,
		reducedMotion = reducedMotion,
	})

	local delivered, deliveryError = pcall(function()
		world:animateDelivery(recovered.value, reducedMotion)
	end)
	local finished
	if delivered then
		finished = experience:completeDelivery(player.UserId, recoveryOperationId)
	else
		pcall(function() world:recoverDelivery(recovered.value, commit) end)
		finished = experience:recoverPresentation(player.UserId, recoveryOperationId)
		print("[JunkyardEmpire][Phase3Recovery] controlled delivery recovered: " .. tostring(deliveryError))
	end
	world:setTerminalActive(false)
	activeSequences[player.UserId] = nil
	if finished.ok then
		send(player, if delivered then "crane_delivery_completed" else "presentation_recovered", finished.value)
	end
end

worldRefs.terminalPrompt.Triggered:Connect(function(player: Player)
	local opened = experience:terminalOpened(player.UserId)
	if opened.ok then send(player, "terminal_opened", opened.value) end
end)

worldRefs.quickSellPrompt.Triggered:Connect(function(player: Player)
	local state = experience:getState(player.UserId)
	if state.ok then send(player, "disposition_opened", state.value) end
end)

worldRefs.upgradePrompt.Triggered:Connect(function(player: Player)
	local state = experience:getState(player.UserId)
	if state.ok then send(player, "upgrade_opened", state.value) end
end)

intentRemote.OnServerInvoke = function(player: Player, intentName: any, payload: any)
	local context = { userId = player.UserId }
	local policy = nil
	if intentName == "request_crane_recovery" then
		policy = {
			validateState = function()
				return activeLotUserId == nil or activeLotUserId == player.UserId
			end,
			validateContext = function()
				return isNear(player, worldRefs.terminal, PhaseThreeConfig.TerminalDistance)
			end,
		}
	elseif intentName == "request_property_upgrade" then
		policy = {
			validateContext = function()
				return isNear(player, worldRefs.upgradeBoard, PhaseThreeConfig.UpgradeDistance)
			end,
		}
	end
	local validated = security:validateIntent(context, intentName, payload, policy)
	if not validated.ok then return clientResult(validated) end
	local safePayload = validated.value.payload

	if intentName == "request_experience_state" then
		return clientResult(experience:getState(player.UserId))
	elseif intentName == "view_recovery_source" then
		return clientResult(experience:viewSource(player.UserId, safePayload.poolId))
	elseif intentName == "request_crane_recovery" then
		local started = experience:startRecovery(player.UserId, safePayload)
		if started.ok and not started.replayed then
			activeLotUserId = player.UserId
			send(player, "recovery_committed", started.value)
			local firstRecovery = started.value.state.recoveryCount == 1
			task.spawn(runPresentation, player, safePayload.operationId, safePayload.reducedMotion, firstRecovery)
		end
		return clientResult(started)
	elseif intentName == "request_reveal_skip" then
		return clientResult(experience:requestSkip(player.UserId, safePayload.recoveryOperationId))
	elseif intentName == "request_store_vehicle" then
		local stored = experience:storeVehicle(player.UserId, safePayload)
		if stored.ok and not stored.replayed then
			world:storeVehicle(stored.value.slotIndex)
			activeLotUserId = nil
			send(player, "vehicle_stored", stored.value)
		end
		return clientResult(stored)
	elseif intentName == "request_quick_sell_vehicle" then
		local sold = experience:quickSellVehicle(player.UserId, safePayload)
		if sold.ok and not sold.replayed then
			world:quickSellVehicle()
			activeLotUserId = nil
			send(player, "vehicle_quick_sold", sold.value)
		end
		return clientResult(sold)
	elseif intentName == "request_property_upgrade" then
		local upgraded = experience:purchaseUpgrade(player.UserId, safePayload)
		if upgraded.ok and not upgraded.replayed then
			world:applyUpgrade()
			send(player, "property_upgrade_purchased", upgraded.value)
		end
		return clientResult(upgraded)
	end
	return { ok = false, code = "NOT_FOUND", messageKey = "error.remote.intent_unknown" }
end

Players.PlayerAdded:Connect(beginPlayer)
for _, player in Players:GetPlayers() do task.spawn(beginPlayer, player) end

print("[JunkyardEmpire] Phase 3 crane recovery vertical slice ready | runtime-only world | development-memory state")
