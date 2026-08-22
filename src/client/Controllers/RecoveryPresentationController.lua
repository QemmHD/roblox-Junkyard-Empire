--!strict

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PhaseThreeConfig = require(Shared.Config.PhaseThreeConfig)

local RecoveryPresentationController = {}
RecoveryPresentationController.__index = RecoveryPresentationController

function RecoveryPresentationController.new(uiController: any, audioController: any)
	local self = setmetatable({}, RecoveryPresentationController)
	self._ui = uiController
	self._audio = audioController
	self._cameraSuppressed = false
	self._cameraGeneration = 0
	self._fanOrigins = {}
	self._fanAngle = 0
	self._ambientConnection = nil
	self:_startAmbientMotion()
	return self
end

function RecoveryPresentationController:isReducedMotion(): boolean
	return GuiService.ReducedMotionEnabled
end

function RecoveryPresentationController:setCameraSuppressed(suppressed: boolean)
	self._cameraSuppressed = suppressed
	if suppressed then self:restoreCamera() end
end

function RecoveryPresentationController:_marker(name: string): BasePart?
	local runtime = Workspace:FindFirstChild(PhaseThreeConfig.RuntimeFolderName)
	local marker = runtime and runtime:FindFirstChild(name)
	return if marker and marker:IsA("BasePart") then marker else nil
end

function RecoveryPresentationController:_focus(markerName: string, duration: number)
	if self._cameraSuppressed or self:isReducedMotion() then return end
	local marker = self:_marker(markerName)
	local camera = Workspace.CurrentCamera
	if marker == nil or camera == nil then return end
	self._cameraGeneration += 1
	local generation = self._cameraGeneration
	camera.CameraType = Enum.CameraType.Scriptable
	local tween = TweenService:Create(camera, TweenInfo.new(duration, Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut), {
		CFrame = marker.CFrame,
	})
	tween:Play()
	tween.Completed:Connect(function()
		if generation ~= self._cameraGeneration then tween:Cancel() end
	end)
end

function RecoveryPresentationController:restoreCamera()
	self._cameraGeneration += 1
	local camera = Workspace.CurrentCamera
	local player = Players.LocalPlayer
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		if humanoid then camera.CameraSubject = humanoid end
	end
end

function RecoveryPresentationController:onRevealStarted(value: any)
	self._cameraSuppressed = false
	self:_focus("CameraTerminal", 0.42)
	self._audio:play("terminal_boot")
	self._ui:startReel(value.commit, value.duration, value.reducedMotion)
end

function RecoveryPresentationController:onResultLocked(value: any)
	local commit = value.commit
	self._ui:lockResult(commit)
	if commit.rarityTier == "Rare" or commit.rarityTier == "Epic" or commit.rarityTier == "Legendary" then
		self._audio:play("rare_result")
	else
		self._audio:play("common_result")
	end
end

function RecoveryPresentationController:onDeliveryStarted(value: any)
	local commit = value.commit
	self._ui:setStage(
		"CRANE IN MOTION",
		string.format(
			"%s prototype visual is carrying the committed %s result.",
			string.upper(commit.visualFamily.displayName),
			string.upper(commit.vehicleDisplayName)
		)
	)
	self:_focus("CameraCrane", 0.65)
	self._audio:play("warning_bell")
end

function RecoveryPresentationController:onDeliveryCompleted(value: any)
	self:_focus("CameraLanding", 0.34)
	self._audio:play("metal_impact")
	self._ui:openDisposition(value.state or value)
	task.delay(if self:isReducedMotion() then 0.1 else 1.1, function()
		self:restoreCamera()
	end)
end

function RecoveryPresentationController:onPresentationRecovered(value: any)
	self:restoreCamera()
	self._ui:showToast("Delivery presentation recovered. Your committed vehicle is safe at intake.", "technical")
	self._ui:openDisposition(value.state or value)
end

function RecoveryPresentationController:_startAmbientMotion()
	if self._ambientConnection then return end
	self._ambientConnection = RunService.RenderStepped:Connect(function(deltaTime)
		if self:isReducedMotion() then return end
		self._fanAngle = (self._fanAngle + deltaTime * 1.4) % (math.pi * 2)
		for _, blade in CollectionService:GetTagged("PhaseThreeFan") do
			if blade:IsA("BasePart") then
				local origin = self._fanOrigins[blade]
				if origin == nil then
					origin = blade.CFrame
					self._fanOrigins[blade] = origin
				end
				blade.CFrame = origin * CFrame.Angles(self._fanAngle, 0, 0)
			end
		end
		local pulse = 0.5 + math.sin(os.clock() * 3.2) * 0.5
		for _, lamp in CollectionService:GetTagged("PhaseThreeWarningLamp") do
			if lamp:IsA("BasePart") then
				local light = lamp:FindFirstChildOfClass("PointLight")
				if light then light.Brightness = 0.25 + pulse * 0.35 end
			end
		end
	end)
end

return RecoveryPresentationController
