--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioCatalog = require(Shared.Config.AudioCatalog)

local AudioController = {}
AudioController.__index = AudioController

function AudioController.new()
	local self = setmetatable({}, AudioController)
	self._enabled = true
	return self
end

function AudioController:setEnabled(enabled: boolean)
	self._enabled = enabled
end

function AudioController:play(cueName: string, speedMultiplier: number?): Sound?
	if not self._enabled then return nil end
	local cue = AudioCatalog.Cues[cueName]
	if cue == nil then return nil end
	local asset = AudioCatalog.Assets[cue.asset]
	if asset == nil then return nil end
	local sound = Instance.new("Sound")
	sound.Name = "PhaseThreeUI_" .. cueName
	sound.SoundId = asset.soundId
	sound.Volume = cue.volume
	sound.PlaybackSpeed = cue.speed * (speedMultiplier or 1)
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 14)
	return sound
end

return AudioController
