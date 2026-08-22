--!strict

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FeatureFlags = require(Shared.Config.FeatureFlags)
local PhaseThreeConfig = require(Shared.Config.PhaseThreeConfig)

if not FeatureFlags.CraneRecoveryVerticalSlice then
	return
end

local AudioController = require(script.Parent.Controllers.AudioController)
local RecoveryPresentationController = require(script.Parent.Controllers.RecoveryPresentationController)
local RecoveryUIController = require(script.Parent.Controllers.RecoveryUIController)

local player = Players.LocalPlayer
local remoteFolder = ReplicatedStorage:WaitForChild(PhaseThreeConfig.RemoteFolderName)
local intentRemote = remoteFolder:WaitForChild(PhaseThreeConfig.IntentRemoteName) :: RemoteFunction
local stateRemote = remoteFolder:WaitForChild(PhaseThreeConfig.StateRemoteName) :: RemoteEvent
local audio = AudioController.new()
local ui = RecoveryUIController.new(audio)
local presentation = RecoveryPresentationController.new(ui, audio)

local currentState: any = nil
local currentRecoveryOperationId: string? = nil
local requestInFlight = false

local errorMessages = {
	UNAUTHORIZED = "Recovery rejected: source access or development cash is insufficient.",
	INVALID_STATE = "Recovery rejected: resolve the current intake vehicle first.",
	CONFLICT = "That operation was already used. No duplicate reward was created.",
	RATE_LIMITED = "Control input throttled. Wait a moment before trying again.",
	VALIDATION_FAILED = "Malformed control request rejected by the server.",
	NOT_FOUND = "The requested recovery or property plan is unavailable.",
	INTERNAL_FAILURE = "The server protected the transaction. Try again after the current sequence settles.",
}

local function newOperationId(): string
	return "op_" .. string.lower(HttpService:GenerateGUID(false))
end

local function invoke(intentName: string, payload: any): any
	local ok, response = pcall(function()
		return intentRemote:InvokeServer(intentName, payload)
	end)
	if not ok or type(response) ~= "table" then
		return { ok = false, code = "INTERNAL_FAILURE", messageKey = "error.remote.unavailable" }
	end
	return response
end

local function showError(response: any)
	ui:showToast(errorMessages[response.code] or "The server rejected that action safely.", "negative")
end

local function acceptState(state: any)
	currentState = state
	ui:setState(state)
	if state.intake then currentRecoveryOperationId = state.intake.recoveryOperationId end
end

ui:setCallbacks({
	onClose = function(recoveryActive: boolean)
		presentation:setCameraSuppressed(recoveryActive)
	end,
	onSelect = function(poolId: string)
		local response = invoke("view_recovery_source", { poolId = poolId })
		if not response.ok then showError(response) end
	end,
	onActivate = function(poolId: string)
		if requestInFlight then return end
		requestInFlight = true
		ui:setBusy(true)
		audio:play("terminal_button")
		local operationId = newOperationId()
		local response = invoke("request_crane_recovery", {
			operationId = operationId,
			poolId = poolId,
			reducedMotion = GuiService.ReducedMotionEnabled,
		})
		requestInFlight = false
		if response.ok then
			currentRecoveryOperationId = operationId
			acceptState(response.value.state)
			ui:showToast("RESULT COMMITTED  ·  Closing or resetting cannot reroll it.", "technical")
		else
			ui:setBusy(false)
			showError(response)
		end
	end,
	onSkip = function()
		if currentRecoveryOperationId == nil then return end
		local response = invoke("request_reveal_skip", { recoveryOperationId = currentRecoveryOperationId })
		if not response.ok then showError(response) end
	end,
	onStore = function()
		if currentRecoveryOperationId == nil or requestInFlight then return end
		requestInFlight = true
		local response = invoke("request_store_vehicle", {
			operationId = newOperationId(),
			recoveryOperationId = currentRecoveryOperationId,
		})
		requestInFlight = false
		if response.ok then
			audio:play("vehicle_stored")
			acceptState(response.value.state)
			ui:closeDisposition()
			ui:showToast("PROJECT STORED  ·  Assigned to Bay " .. tostring(response.value.slotIndex) .. ". Intake clear.", "positive")
			currentRecoveryOperationId = nil
		else
			showError(response)
		end
	end,
	onQuickSell = function()
		if currentRecoveryOperationId == nil or requestInFlight then return end
		requestInFlight = true
		local response = invoke("request_quick_sell_vehicle", {
			operationId = newOperationId(),
			recoveryOperationId = currentRecoveryOperationId,
		})
		requestInFlight = false
		if response.ok then
			audio:play("vehicle_quick_sold")
			acceptState(response.value.state)
			ui:closeDisposition()
			ui:showToast("QUICK SALE COMPLETE  ·  $" .. tostring(response.value.amount) .. " added. Intake clear.", "positive")
			currentRecoveryOperationId = nil
		else
			showError(response)
		end
	end,
	onUpgrade = function()
		if currentState == nil or requestInFlight then return end
		requestInFlight = true
		local response = invoke("request_property_upgrade", {
			operationId = newOperationId(),
			upgradeId = currentState.upgrade.upgradeId,
		})
		requestInFlight = false
		if response.ok then
			audio:play("property_construction")
			acceptState(response.value.state)
			ui:closeUpgrade()
			ui:showToast("Exterior storage expansion built. Capacity increased physically and numerically.", "positive")
		else
			showError(response)
		end
	end,
})

stateRemote.OnClientEvent:Connect(function(message: any)
	if type(message) ~= "table" or type(message.kind) ~= "string" then return end
	local value = message.value
	if message.kind == "state_updated" then
		acceptState(value)
	elseif message.kind == "terminal_opened" then
		currentState = value
		presentation:setCameraSuppressed(false)
		ui:openTerminal(value)
	elseif message.kind == "disposition_opened" then
		acceptState(value)
		if value.intake then ui:openDisposition(value) else ui:showToast("No vehicle is waiting at intake.", "technical") end
	elseif message.kind == "upgrade_opened" then
		currentState = value
		ui:openUpgrade(value)
	elseif message.kind == "recovery_committed" then
		acceptState(value.state)
		currentRecoveryOperationId = value.commit.recoveryOperationId
		audio:play("electrical_relay")
	elseif message.kind == "reveal_started" then
		currentRecoveryOperationId = value.commit.recoveryOperationId
		presentation:onRevealStarted(value)
	elseif message.kind == "result_locked" then
		acceptState(value.state)
		presentation:onResultLocked(value)
	elseif message.kind == "crane_delivery_started" then
		presentation:onDeliveryStarted(value)
	elseif message.kind == "crane_delivery_completed" then
		acceptState(value.state)
		presentation:onDeliveryCompleted(value)
	elseif message.kind == "presentation_recovered" then
		acceptState(value.state)
		presentation:onPresentationRecovered(value)
	elseif message.kind == "vehicle_stored" or message.kind == "vehicle_quick_sold" then
		acceptState(value.state)
	elseif message.kind == "property_upgrade_purchased" then
		acceptState(value.state)
	end
end)

local function refreshState()
	local response = invoke("request_experience_state", {})
	if response.ok then
		acceptState(response.value)
		if response.value.presentation.stage == "AwaitingDisposition" and response.value.intake then
			ui:openDisposition(response.value)
		elseif response.value.presentation.stage ~= "Idle" then
			ui:showToast("An existing committed recovery is still in progress. Its result has not changed.", "technical")
		end
	end
end

ContextActionService:BindAction("PhaseThreeCloseInterface", function(_, inputState)
	if inputState == Enum.UserInputState.Begin and ui:isTerminalOpen() then
		ui:closeTerminal()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.ButtonB, Enum.KeyCode.Escape)

player.CharacterAdded:Connect(function()
	task.delay(0.6, refreshState)
end)

task.defer(refreshState)
