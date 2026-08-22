--!strict

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioCatalog = require(Shared.Config.AudioCatalog)
local PhaseThreeConfig = require(Shared.Config.PhaseThreeConfig)
local DeterministicRng = require(Shared.Util.DeterministicRng)
local VehicleProxyFactory = require(script.Parent.VehicleProxyFactory)

local PhaseThreeWorldBuilder = {}
PhaseThreeWorldBuilder.__index = PhaseThreeWorldBuilder

local PALETTE = {
	charcoal = Color3.fromRGB(33, 36, 36),
	darkSteel = Color3.fromRGB(55, 60, 60),
	steel = Color3.fromRGB(91, 96, 94),
	orange = Color3.fromRGB(206, 90, 32),
	cream = Color3.fromRGB(196, 188, 160),
	rust = Color3.fromRGB(113, 67, 39),
	green = Color3.fromRGB(66, 86, 70),
	asphalt = Color3.fromRGB(45, 47, 45),
	concrete = Color3.fromRGB(105, 105, 96),
	glass = Color3.fromRGB(45, 63, 66),
}

local function createPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean?
): Part
	local item = Instance.new("Part")
	item.Name = name
	item.Anchored = true
	item.CanCollide = if canCollide == nil then true else canCollide
	item.CanTouch = item.CanCollide
	item.CanQuery = true
	item.CastShadow = true
	item.Size = size
	item.CFrame = cframe
	item.Color = color
	item.Material = material
	item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth
	item.Parent = parent
	return item
end

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addSurfaceLabel(part: BasePart, textValue: string, face: Enum.NormalId?, accent: Color3?): SurfaceGui
	local surface = Instance.new("SurfaceGui")
	surface.Name = "Signage"
	surface.Face = face or Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 44
	surface.LightInfluence = 0.25
	surface.Parent = part
	local background = Instance.new("Frame")
	background.BackgroundColor3 = PALETTE.charcoal
	background.BorderSizePixel = 0
	background.Size = UDim2.fromScale(1, 1)
	background.Parent = surface
	local stripe = Instance.new("Frame")
	stripe.BackgroundColor3 = accent or PALETTE.orange
	stripe.BorderSizePixel = 0
	stripe.Size = UDim2.new(0, 9, 1, 0)
	stripe.Parent = background
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(18, 5)
	label.Size = UDim2.new(1, -24, 1, -10)
	label.Font = Enum.Font.GothamBold
	label.Text = textValue
	label.TextColor3 = Color3.fromRGB(229, 224, 207)
	label.TextScaled = true
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = background
	return surface
end

local function hazardStripes(parent: Instance, center: Vector3, width: number, depth: number)
	for index = -4, 4 do
		local stripe = createPart(
			parent,
			"SafetyStripe",
			Vector3.new(0.34, 0.04, depth),
			CFrame.new(center + Vector3.new(index * width / 9, 0.54, 0)) * CFrame.Angles(0, math.rad(18), 0),
			if index % 2 == 0 then PALETTE.orange else PALETTE.charcoal,
			Enum.Material.SmoothPlastic,
			false
		)
		stripe.CastShadow = false
	end
end

local function buildFence(parent: Instance, startPosition: Vector3, finishPosition: Vector3, height: number)
	local delta = finishPosition - startPosition
	local length = delta.Magnitude
	local segments = math.max(1, math.floor(length / 8))
	for index = 0, segments do
		local alpha = index / segments
		local position = startPosition:Lerp(finishPosition, alpha)
		createPart(parent, "FencePost", Vector3.new(0.35, height, 0.35), CFrame.new(position + Vector3.new(0, height / 2, 0)), PALETTE.darkSteel, Enum.Material.CorrodedMetal)
	end
	local center = startPosition:Lerp(finishPosition, 0.5) + Vector3.new(0, height * 0.58, 0)
	local rail = createPart(parent, "FenceRail", Vector3.new(0.18, height * 0.65, length), CFrame.lookAt(center, center + delta.Unit) * CFrame.Angles(0, math.rad(90), 0), PALETTE.steel, Enum.Material.Metal)
	rail.Transparency = 0.34
end

local function playCue(parent: Instance, cueName: string): Sound?
	local cue = AudioCatalog.Cues[cueName]
	if cue == nil then return nil end
	local asset = AudioCatalog.Assets[cue.asset]
	if asset == nil then return nil end
	local sound = Instance.new("Sound")
	sound.Name = "PhaseThreeAudio_" .. cueName
	sound.SoundId = asset.soundId
	sound.Volume = cue.volume
	sound.PlaybackSpeed = cue.speed
	sound.RollOffMinDistance = 8
	sound.RollOffMaxDistance = 90
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, 14)
	return sound
end

function PhaseThreeWorldBuilder.new()
	local self = setmetatable({}, PhaseThreeWorldBuilder)
	self._folder = nil
	self._refs = {}
	self._intakeModel = nil
	self._storedModels = {}
	self._upgradeApplied = false
	return self
end

function PhaseThreeWorldBuilder:_configureLighting()
	Lighting.ClockTime = 16.4
	Lighting.Brightness = 2.1
	Lighting.Ambient = Color3.fromRGB(87, 84, 75)
	Lighting.OutdoorAmbient = Color3.fromRGB(116, 110, 96)
	Lighting.EnvironmentDiffuseScale = 0.42
	Lighting.EnvironmentSpecularScale = 0.35
	Lighting.ShadowSoftness = 0.32
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "PhaseThreeIndustrialAtmosphere"
	atmosphere.Color = Color3.fromRGB(197, 188, 166)
	atmosphere.Decay = Color3.fromRGB(91, 87, 78)
	atmosphere.Density = 0.19
	atmosphere.Haze = 1.25
	atmosphere.Glare = 0.08
	atmosphere.Parent = Lighting
	local color = Instance.new("ColorCorrectionEffect")
	color.Name = "PhaseThreeIndustrialGrade"
	color.Brightness = -0.015
	color.Contrast = 0.08
	color.Saturation = -0.12
	color.TintColor = Color3.fromRGB(255, 242, 218)
	color.Parent = Lighting
end

function PhaseThreeWorldBuilder:_buildGround(folder: Folder)
	createPart(folder, "CompactedYard", Vector3.new(300, 2, 300), CFrame.new(0, -1, 20), PALETTE.asphalt, Enum.Material.Asphalt)
	createPart(folder, "CentralGravel", Vector3.new(110, 0.5, 92), CFrame.new(0, 0.05, -12), Color3.fromRGB(91, 86, 73), Enum.Material.Pebble)
	createPart(folder, "ServiceRoadNorth", Vector3.new(24, 0.35, 270), CFrame.new(86, 0.14, 20), Color3.fromRGB(52, 53, 49), Enum.Material.Asphalt)
	createPart(folder, "ServiceRoadSouth", Vector3.new(210, 0.35, 20), CFrame.new(0, 0.15, 128), Color3.fromRGB(52, 53, 49), Enum.Material.Asphalt)
	for index = 1, 12 do
		local rng = DeterministicRng.new(index * 911, "phase3_ground_variation")
		local size = Vector3.new(7 + rng:nextNumber() * 16, 0.04, 3 + rng:nextNumber() * 10)
		local stain = createPart(
			folder,
			"OilStain",
			size,
			CFrame.new(-105 + rng:nextNumber() * 210, 0.22, -105 + rng:nextNumber() * 225) * CFrame.Angles(0, rng:nextNumber() * math.pi, 0),
			Color3.fromRGB(28, 30, 29),
			Enum.Material.SmoothPlastic,
			false
		)
		stain.Transparency = 0.5 + rng:nextNumber() * 0.22
	end
	for index = 1, 5 do
		local puddle = createPart(folder, "DrainagePuddle", Vector3.new(8 + index, 0.03, 3.5 + index * 0.4), CFrame.new(-78 + index * 29, 0.26, 112 - (index % 2) * 8), Color3.fromRGB(52, 66, 68), Enum.Material.Glass, false)
		puddle.Transparency = 0.5
		puddle.CastShadow = false
	end
end

function PhaseThreeWorldBuilder:_buildTerminal(folder: Folder): BasePart
	local model = Instance.new("Model")
	model.Name = "CraneRecoveryTerminal"
	model.Parent = folder
	local base = createPart(model, "MountingPlinth", Vector3.new(7.8, 0.7, 5.8), CFrame.new(39, 0.65, 87), PALETTE.concrete, Enum.Material.Concrete)
	local enclosure = createPart(model, "HeavyEnclosure", Vector3.new(6.6, 7.4, 4.5), CFrame.new(39, 4.7, 87), PALETTE.green, Enum.Material.CorrodedMetal)
	model.PrimaryPart = enclosure
	local screen = createPart(model, "PhysicalScreen", Vector3.new(4.8, 2.7, 0.22), CFrame.new(39, 5.35, 84.64), PALETTE.glass, Enum.Material.Glass, false)
	screen.Transparency = 0.08
	addSurfaceLabel(screen, "JE // RECOVERY NETWORK\nCRANE LINK: STANDBY", Enum.NormalId.Front, PALETTE.orange)
	local screenGlow = Instance.new("SurfaceLight")
	screenGlow.Face = Enum.NormalId.Front
	screenGlow.Brightness = 0.65
	screenGlow.Range = 7
	screenGlow.Color = Color3.fromRGB(90, 135, 135)
	screenGlow.Parent = screen

	local buttonHousing = createPart(model, "ActivationHousing", Vector3.new(2.2, 1.2, 0.75), CFrame.new(39, 2.75, 84.35), PALETTE.charcoal, Enum.Material.Metal)
	local button = createPart(model, "ActivationButton", Vector3.new(1.25, 0.65, 0.32), CFrame.new(39, 2.78, 83.85), PALETTE.orange, Enum.Material.Metal, false)
	button:SetAttribute("PhaseThreeActivationButton", true)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenRecoveryTerminal"
	prompt.ActionText = "Open Recovery Network"
	prompt.ObjectText = "Junkyard Crane Terminal"
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = buttonHousing

	local lampBase = createPart(model, "WarningLampBase", Vector3.new(1.2, 0.35, 1.2), CFrame.new(39, 8.6, 87), PALETTE.charcoal, Enum.Material.Metal)
	local lamp = createPart(model, "WarningLamp", Vector3.new(0.85, 0.9, 0.85), CFrame.new(39, 9.22, 87), PALETTE.orange, Enum.Material.Neon, false)
	lamp.Shape = Enum.PartType.Cylinder
	lamp:SetAttribute("PhaseThreeWarningLamp", true)
	CollectionService:AddTag(lamp, "PhaseThreeWarningLamp")
	local point = Instance.new("PointLight")
	point.Brightness = 0.25
	point.Range = 8
	point.Color = PALETTE.orange
	point.Parent = lamp

	for row = 0, 2 do
		for column = 0, 4 do
			local grille = createPart(model, "SpeakerGrille", Vector3.new(0.18, 0.18, 0.12), CFrame.new(36.9 + column * 0.3, 1.78 + row * 0.3, 84.7), PALETTE.charcoal, Enum.Material.Metal, false)
			grille.Shape = Enum.PartType.Ball
		end
	end
	for _, x in { 36.15, 41.85 } do
		for _, y in { 1.4, 8.0 } do
			local bolt = createPart(model, "PanelBolt", Vector3.new(0.24, 0.24, 0.16), CFrame.new(x, y, 84.68), PALETTE.steel, Enum.Material.Metal, false)
			bolt.Shape = Enum.PartType.Cylinder
		end
	end
	local conduit = createPart(model, "PowerConduit", Vector3.new(0.42, 5.5, 0.42), CFrame.new(42.8, 2.9, 88.2), PALETTE.darkSteel, Enum.Material.Metal)
	conduit.Shape = Enum.PartType.Cylinder
	local identity = createPart(model, "IdentityPlate", Vector3.new(4.1, 0.72, 0.18), CFrame.new(39, 8.0, 84.66), PALETTE.cream, Enum.Material.Metal, false)
	addSurfaceLabel(identity, "JUNKYARD EMPIRE // UNIT 01", Enum.NormalId.Front, PALETTE.orange)

	-- The terminal is authored toward -Z, then turned toward the player arrival route.
	-- Keeping the rotation at the model boundary also keeps every future face detail aligned.
	model:PivotTo(model:GetPivot() * CFrame.Angles(0, math.pi, 0))
	self._refs.terminal = enclosure
	self._refs.terminalButton = button
	self._refs.terminalLamp = lamp
	self._refs.terminalPrompt = prompt
	return enclosure
end

function PhaseThreeWorldBuilder:_buildIntake(folder: Folder)
	local pad = createPart(folder, "IntakeDropPad", Vector3.new(24, 0.8, 24), CFrame.new(0, 0.4, 55), Color3.fromRGB(113, 111, 99), Enum.Material.Concrete)
	pad:SetAttribute("FunctionalIntakePad", true)
	hazardStripes(folder, Vector3.new(0, 0, 55), 23, 0.8)
	local sign = createPart(folder, "IntakeSign", Vector3.new(8, 2.2, 0.28), CFrame.new(0, 2.0, 67.2), PALETTE.charcoal, Enum.Material.Metal)
	addSurfaceLabel(sign, "INTAKE 01 // KEEP CLEAR", Enum.NormalId.Front, PALETTE.orange)
	self._refs.intakePad = pad
	local dustAttachment = Instance.new("Attachment")
	dustAttachment.Name = "LandingDustAttachment"
	dustAttachment.Parent = pad
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "LandingDust"
	dust.Enabled = false
	dust.Lifetime = NumberRange.new(0.65, 1.1)
	dust.Speed = NumberRange.new(8, 14)
	dust.SpreadAngle = Vector2.new(80, 15)
	dust.Drag = 5
	dust.Rate = 0
	dust.Color = ColorSequence.new(Color3.fromRGB(152, 136, 106))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.6) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	dust.Parent = dustAttachment
	self._refs.landingDust = dust
end

function PhaseThreeWorldBuilder:_buildGarage(folder: Folder)
	local garage = Instance.new("Model")
	garage.Name = "StarterHangar"
	garage.Parent = folder
	createPart(garage, "GarageFloor", Vector3.new(54, 0.8, 42), CFrame.new(-48, 0.4, 91), PALETTE.concrete, Enum.Material.Concrete)
	for _, x in { -74.5, -21.5 } do
		createPart(garage, "StructuralColumn", Vector3.new(1.2, 15, 1.2), CFrame.new(x, 7.9, 72), PALETTE.darkSteel, Enum.Material.Metal)
		createPart(garage, "StructuralColumn", Vector3.new(1.2, 15, 1.2), CFrame.new(x, 7.9, 110), PALETTE.darkSteel, Enum.Material.Metal)
	end
	createPart(garage, "RearWall", Vector3.new(54, 15, 1), CFrame.new(-48, 7.9, 111), PALETTE.green, Enum.Material.CorrodedMetal)
	createPart(garage, "LeftWall", Vector3.new(1, 15, 39), CFrame.new(-75, 7.9, 91.5), PALETTE.green, Enum.Material.CorrodedMetal)
	createPart(garage, "Roof", Vector3.new(56, 1, 43), CFrame.new(-48, 15.6, 91), PALETTE.darkSteel, Enum.Material.DiamondPlate)
	createPart(garage, "Header", Vector3.new(54, 2.2, 1), CFrame.new(-48, 14.2, 71), PALETTE.darkSteel, Enum.Material.Metal)
	local homeSign = createPart(garage, "HomeSign", Vector3.new(15, 2.1, 0.25), CFrame.new(-48, 12.4, 70.42), PALETTE.charcoal, Enum.Material.Metal)
	addSurfaceLabel(homeSign, "MULEWORKS // BAY 01", Enum.NormalId.Front, PALETTE.orange)

	-- One believable project bay and lift.
	for _, x in { -56, -40 } do
		createPart(garage, "LiftPost", Vector3.new(1.1, 9, 1.1), CFrame.new(x, 4.9, 88), PALETTE.orange, Enum.Material.Metal)
		createPart(garage, "LiftArm", Vector3.new(8, 0.35, 0.5), CFrame.new(x + (if x < -48 then 3.8 else -3.8), 1.5, 88), PALETTE.darkSteel, Enum.Material.Metal)
	end
	local bayPosition = createPart(garage, "ProjectBayPosition", Vector3.new(1, 1, 1), CFrame.new(-48, 1.0, 89), PALETTE.orange, Enum.Material.SmoothPlastic, false)
	bayPosition.Transparency = 1
	self._refs.projectBay = bayPosition

	-- Workbench, office corner, shelves, and restrained clutter.
	createPart(garage, "Workbench", Vector3.new(13, 1, 3), CFrame.new(-65, 4.2, 105), Color3.fromRGB(83, 67, 51), Enum.Material.WoodPlanks)
	for _, x in { -70, -60 } do
		createPart(garage, "BenchLeg", Vector3.new(0.5, 4, 0.5), CFrame.new(x, 2, 105), PALETTE.darkSteel, Enum.Material.Metal)
	end
	for shelf = 0, 3 do
		createPart(garage, "PartsShelf", Vector3.new(11, 0.3, 2.2), CFrame.new(-29, 2 + shelf * 2.4, 106), PALETTE.steel, Enum.Material.Metal)
	end
	for index = 1, 9 do
		local rng = DeterministicRng.new(32_000 + index, "phase3_garage_clutter")
		createPart(garage, "PartsBin", Vector3.new(1.4 + rng:nextNumber(), 0.8, 1.4), CFrame.new(-33 + (index % 4) * 2.3, 2.6 + math.floor(index / 4) * 2.4, 105.5), if index % 3 == 0 then PALETTE.orange else PALETTE.darkSteel, Enum.Material.Metal)
	end
	local office = createPart(garage, "OfficeDivider", Vector3.new(15, 8, 0.5), CFrame.new(-66, 4, 95), Color3.fromRGB(88, 87, 78), Enum.Material.Metal)
	local officeWindow = createPart(garage, "OfficeWindow", Vector3.new(8, 3.5, 0.12), CFrame.new(-66, 5.2, 94.68), PALETTE.glass, Enum.Material.Glass, false)
	officeWindow.Transparency = 0.35
	for _, position in { Vector3.new(-70, 13.7, 82), Vector3.new(-48, 13.7, 82), Vector3.new(-28, 13.7, 82) } do
		local light = createPart(garage, "WorkLight", Vector3.new(8, 0.2, 0.7), CFrame.new(position), Color3.fromRGB(236, 219, 170), Enum.Material.Neon, false)
		local surfaceLight = Instance.new("SurfaceLight")
		surfaceLight.Face = Enum.NormalId.Bottom
		surfaceLight.Brightness = 0.75
		surfaceLight.Range = 16
		surfaceLight.Angle = 100
		surfaceLight.Parent = light
	end
	self._refs.garage = garage
end

function PhaseThreeWorldBuilder:_buildDispositionAndUpgrade(folder: Folder)
	local quickSell = createPart(folder, "QuickSellOffice", Vector3.new(8, 6, 5), CFrame.new(27, 3.1, 92), PALETTE.charcoal, Enum.Material.CorrodedMetal)
	local quickSign = createPart(folder, "QuickSellSign", Vector3.new(7, 1.7, 0.2), CFrame.new(27, 5.25, 89.42), PALETTE.cream, Enum.Material.Metal, false)
	addSurfaceLabel(quickSign, "QUICK SELL // APPRAISAL", Enum.NormalId.Front, PALETTE.positive)
	local quickPrompt = Instance.new("ProximityPrompt")
	quickPrompt.Name = "ReviewQuickSell"
	quickPrompt.ActionText = "Review Intake Offer"
	quickPrompt.ObjectText = "Yard Appraisal Desk"
	quickPrompt.HoldDuration = 0.25
	quickPrompt.MaxActivationDistance = 12
	quickPrompt.RequiresLineOfSight = false
	quickPrompt.Parent = quickSell
	self._refs.quickSellPrompt = quickPrompt

	local board = createPart(folder, "PropertyBlueprintBoard", Vector3.new(7.5, 5.5, 0.5), CFrame.new(51, 3.0, 100), Color3.fromRGB(86, 67, 48), Enum.Material.WoodPlanks)
	local paper = createPart(folder, "Blueprint", Vector3.new(6.2, 4.3, 0.08), CFrame.new(51, 3.0, 99.69), Color3.fromRGB(77, 104, 119), Enum.Material.SmoothPlastic, false)
	addSurfaceLabel(paper, "PROPERTY PLAN 01\nEXTERIOR STORAGE EXPANSION", Enum.NormalId.Front, Color3.fromRGB(92, 142, 162))
	local upgradePrompt = Instance.new("ProximityPrompt")
	upgradePrompt.Name = "ReviewPropertyUpgrade"
	upgradePrompt.ActionText = "Review Expansion Plan"
	upgradePrompt.ObjectText = "Contractor Blueprint Board"
	upgradePrompt.HoldDuration = 0.25
	upgradePrompt.MaxActivationDistance = 12
	upgradePrompt.RequiresLineOfSight = false
	upgradePrompt.Parent = board
	self._refs.upgradeBoard = board
	self._refs.upgradePrompt = upgradePrompt
	self._refs.expansionPosition = CFrame.new(54, 1.0, 116)
end

function PhaseThreeWorldBuilder:_buildCrane(folder: Folder)
	local crane = Instance.new("Model")
	crane.Name = "SharedGantryCrane"
	crane.Parent = folder
	for _, z in { -54, 68 } do
		for _, x in { -18, 18 } do
			createPart(crane, "GantryLeg", Vector3.new(2.2, 22, 2.2), CFrame.new(x, 11, z), PALETTE.darkSteel, Enum.Material.CorrodedMetal)
			createPart(crane, "Footing", Vector3.new(5, 0.8, 5), CFrame.new(x, 0.4, z), PALETTE.concrete, Enum.Material.Concrete)
		end
		createPart(crane, "CrossBeam", Vector3.new(41, 2.2, 2.4), CFrame.new(0, 22, z), PALETTE.orange, Enum.Material.Metal)
	end
	for _, x in { -16.5, 16.5 } do
		createPart(crane, "LongRail", Vector3.new(1.4, 1.2, 124), CFrame.new(x, 22.4, 7), PALETTE.steel, Enum.Material.Metal)
	end
	for z = -48, 62, 11 do
		createPart(crane, "RailBrace", Vector3.new(34, 0.55, 0.7), CFrame.new(0, 21.4, z), PALETTE.darkSteel, Enum.Material.Metal)
	end
	local craneSign = createPart(crane, "CraneIdentity", Vector3.new(16, 2.8, 0.3), CFrame.new(0, 24.6, 67.0), PALETTE.charcoal, Enum.Material.Metal, false)
	addSurfaceLabel(craneSign, "JUNKYARD EMPIRE // GANTRY 01", Enum.NormalId.Front, PALETTE.orange)

	local trolley = Instance.new("Model")
	trolley.Name = "CraneTrolley"
	trolley.Parent = crane
	local trolleyRoot = createPart(trolley, "Root", Vector3.new(1, 1, 1), CFrame.new(0, 22, -48), PALETTE.darkSteel, Enum.Material.Metal, false)
	trolleyRoot.Transparency = 1
	trolley.PrimaryPart = trolleyRoot
	createPart(trolley, "MotorHousing", Vector3.new(8, 3, 5), CFrame.new(0, 22, -48), PALETTE.orange, Enum.Material.CorrodedMetal)
	for _, x in { -3.2, 3.2 } do
		for _, zOffset in { -1.7, 1.7 } do
			local wheel = createPart(trolley, "RailWheel", Vector3.new(0.7, 1.4, 1.4), CFrame.new(x, 21.2, -48 + zOffset), PALETTE.charcoal, Enum.Material.Metal)
			wheel.Shape = Enum.PartType.Cylinder
		end
	end
	local cable = createPart(crane, "CraneCable", Vector3.new(0.22, 10, 0.22), CFrame.new(0, 16, -48), Color3.fromRGB(35, 35, 32), Enum.Material.Metal, false)
	cable.Shape = Enum.PartType.Cylinder
	local hook = createPart(crane, "CraneHook", Vector3.new(1.2, 1.8, 1.2), CFrame.new(0, 10, -48), PALETTE.rust, Enum.Material.CorrodedMetal, false)
	hook.Shape = Enum.PartType.Cylinder
	CollectionService:AddTag(hook, "PhaseThreeHangingHook")
	self._refs.crane = crane
	self._refs.trolley = trolley
	self._refs.cable = cable
	self._refs.hook = hook
	self._refs.craneAudio = trolleyRoot
	self:_setRig(-48, 10)

	-- Obscured source area: silhouettes are intentionally hidden until result lock.
	createPart(folder, "PickupScreen", Vector3.new(45, 13, 1), CFrame.new(0, 6.5, -62), PALETTE.darkSteel, Enum.Material.CorrodedMetal)
	local pickupSign = createPart(folder, "PickupSign", Vector3.new(14, 2.3, 0.2), CFrame.new(0, 8.5, -61.42), PALETTE.charcoal, Enum.Material.Metal, false)
	addSurfaceLabel(pickupSign, "CENTRAL RECOVERY INTAKE\nAUTHORIZED CRANE ONLY", Enum.NormalId.Front, PALETTE.orange)
end

function PhaseThreeWorldBuilder:_setRig(z: number, hookY: number)
	local trolley = self._refs.trolley
	local cable = self._refs.cable
	local hook = self._refs.hook
	if trolley then trolley:PivotTo(CFrame.new(0, 22, z)) end
	if hook then hook.CFrame = CFrame.new(0, hookY, z) end
	if cable then
		local topY = 20.6
		local length = math.max(0.4, topY - hookY)
		cable.Size = Vector3.new(0.22, length, 0.22)
		cable.CFrame = CFrame.new(0, hookY + length / 2, z)
	end
end

function PhaseThreeWorldBuilder:_buildCentralScrap(folder: Folder)
	local pile = Instance.new("Model")
	pile.Name = "CentralSalvageMountain"
	pile.Parent = folder
	local rng = DeterministicRng.new(93_771, "phase3_scrap_mountain")
	for index = 1, 38 do
		local radius = 9 + rng:nextNumber() * 23
		local angle = rng:nextNumber() * math.pi * 2
		local height = 1 + rng:nextNumber() * (13 - radius * 0.18)
		local size = Vector3.new(3 + rng:nextNumber() * 7, 1.4 + rng:nextNumber() * 2.6, 2 + rng:nextNumber() * 5)
		createPart(
			pile,
			if index % 4 == 0 then "CompressedVehicleCube" else "LayeredScrap",
			size,
			CFrame.new(math.cos(angle) * radius + 44, height, math.sin(angle) * radius - 12) * CFrame.Angles(rng:nextNumber(), rng:nextNumber() * math.pi, rng:nextNumber()),
			if index % 5 == 0 then PALETTE.orange else Color3.fromRGB(82 + index % 3 * 13, 70, 55),
			Enum.Material.CorrodedMetal
		)
	end
	local steamVent = createPart(pile, "SteamVent", Vector3.new(2, 7, 2), CFrame.new(62, 3.5, -20), PALETTE.darkSteel, Enum.Material.Metal)
	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, 3.5, 0)
	attachment.Parent = steamVent
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "RestrainedSteam"
	steam.Rate = 2
	steam.Lifetime = NumberRange.new(2.2, 3.2)
	steam.Speed = NumberRange.new(1.5, 3)
	steam.Acceleration = Vector3.new(0.4, 1.2, 0)
	steam.Color = ColorSequence.new(Color3.fromRGB(173, 169, 155))
	steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.2) })
	steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	steam.Parent = attachment
end

function PhaseThreeWorldBuilder:_buildYardClutter(folder: Folder)
	local clutter = Instance.new("Model")
	clutter.Name = "YardClutter"
	clutter.Parent = folder
	local rng = DeterministicRng.new(48_219, "phase3_yard_clutter")
	for index = 1, 18 do
		local x = -125 + rng:nextNumber() * 250
		local z = -105 + rng:nextNumber() * 230
		if math.abs(x) > 25 or z > 75 then
			local barrel = createPart(clutter, "OilDrum", Vector3.new(2.2, 3.2, 2.2), CFrame.new(x, 1.6, z) * CFrame.Angles(0, rng:nextNumber() * math.pi, 0), if index % 4 == 0 then PALETTE.orange else PALETTE.darkSteel, Enum.Material.CorrodedMetal)
			barrel.Shape = Enum.PartType.Cylinder
		end
	end
	for stack = 1, 8 do
		local base = Vector3.new(-118 + stack * 29, 0, if stack % 2 == 0 then -88 else 132)
		for tireIndex = 1, 3 + stack % 3 do
			local tire = createPart(clutter, "TireStack", Vector3.new(1.2, 3.5, 3.5), CFrame.new(base + Vector3.new(0, 0.7 + (tireIndex - 1) * 1.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(30, 31, 29), Enum.Material.Rubber)
			tire.Shape = Enum.PartType.Cylinder
		end
	end
	for index = 1, 7 do
		local pallet = Instance.new("Model")
		pallet.Name = "PalletStack"
		pallet.Parent = clutter
		local base = Vector3.new(-105 + index * 31, 0, if index % 2 == 0 then -105 else 118)
		for slat = -2, 2 do
			createPart(pallet, "PalletSlat", Vector3.new(7, 0.22, 0.85), CFrame.new(base + Vector3.new(0, 0.35, slat * 1.05)), Color3.fromRGB(105, 79, 51), Enum.Material.WoodPlanks)
		end
	end
	for index = 1, 6 do
		local pole = createPart(clutter, "UtilityPole", Vector3.new(1.0, 24, 1.0), CFrame.new(-128 + (index - 1) * 51, 12, -126), Color3.fromRGB(76, 59, 43), Enum.Material.Wood)
		createPart(clutter, "PowerCrossbar", Vector3.new(8, 0.5, 0.5), CFrame.new(pole.Position + Vector3.new(0, 10, 0)), PALETTE.darkSteel, Enum.Material.Metal)
	end
	-- Cheap ambient fan silhouettes on the warehouse wall.
	for index = 1, 3 do
		local hub = createPart(clutter, "VentFanHub", Vector3.new(0.6, 1.2, 1.2), CFrame.new(-115, 10, 20 + index * 16) * CFrame.Angles(0, 0, math.rad(90)), PALETTE.charcoal, Enum.Material.Metal, false)
		hub.Shape = Enum.PartType.Cylinder
		for blade = 0, 3 do
			local fanBlade = createPart(clutter, "VentFanBlade", Vector3.new(0.22, 0.7, 4.2), hub.CFrame * CFrame.Angles(math.rad(blade * 90), 0, 0) * CFrame.new(0, 0, 1.9), PALETTE.steel, Enum.Material.Metal, false)
			CollectionService:AddTag(fanBlade, "PhaseThreeFan")
		end
	end
end

function PhaseThreeWorldBuilder:_buildPlotBlockouts(folder: Folder)
	local blockouts = Instance.new("Model")
	blockouts.Name = "FuturePlayerLotBlockout"
	blockouts.Parent = folder
	local centers = {
		Vector3.new(-92, 0, 22),
		Vector3.new(-82, 0, -74),
		Vector3.new(5, 0, -108),
		Vector3.new(93, 0, -73),
		Vector3.new(108, 0, 30),
	}
	for index, center in centers do
		createPart(blockouts, "FutureLotSurface", Vector3.new(48, 0.5, 42), CFrame.new(center + Vector3.new(0, 0.1, 0)), Color3.fromRGB(68, 68, 62), Enum.Material.Concrete)
		local shell = createPart(blockouts, "FutureHangarShell", Vector3.new(30, 9, 18), CFrame.new(center + Vector3.new(0, 4.6, 10)), Color3.fromRGB(64 + index * 3, 69, 67), Enum.Material.CorrodedMetal)
		local opening = createPart(blockouts, "DarkHangarOpening", Vector3.new(22, 6.5, 0.15), shell.CFrame * CFrame.new(0, -0.5, -9.08), PALETTE.charcoal, Enum.Material.SmoothPlastic, false)
		local sign = createPart(blockouts, "FutureLotSign", Vector3.new(9, 1.8, 0.2), shell.CFrame * CFrame.new(0, 3.1, -9.12), PALETTE.charcoal, Enum.Material.Metal, false)
		addSurfaceLabel(sign, string.format("LOT %02d // FUTURE", index + 1), Enum.NormalId.Front, PALETTE.steel)
		buildFence(blockouts, center + Vector3.new(-24, 0, -21), center + Vector3.new(-24, 0, 21), 4.5)
		buildFence(blockouts, center + Vector3.new(24, 0, -21), center + Vector3.new(24, 0, 21), 4.5)
	end
end

function PhaseThreeWorldBuilder:build(): any
	local existing = Workspace:FindFirstChild(PhaseThreeConfig.RuntimeFolderName)
	if existing then existing:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = PhaseThreeConfig.RuntimeFolderName
	folder:SetAttribute("RuntimeOnly", true)
	folder:SetAttribute("ProductionMap", false)
	folder:SetAttribute("Phase", 3)
	folder.Parent = Workspace
	self._folder = folder
	self:_configureLighting()
	self:_buildGround(folder)
	self:_buildTerminal(folder)
	self:_buildIntake(folder)
	self:_buildGarage(folder)
	self:_buildDispositionAndUpgrade(folder)
	self:_buildCrane(folder)
	self:_buildCentralScrap(folder)
	self:_buildYardClutter(folder)
	self:_buildPlotBlockouts(folder)
	buildFence(folder, Vector3.new(-78, 0, 69), Vector3.new(57, 0, 69), 4.8)
	buildFence(folder, Vector3.new(57, 0, 69), Vector3.new(57, 0, 122), 4.8)

	-- The template place still contains its Edit-mode spawn. Disable it only for this
	-- runtime slice so every playtest enters through the authored lot approach.
	for _, existing in Workspace:GetDescendants() do
		if existing:IsA("SpawnLocation") then existing.Enabled = false end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlayerLotSpawn"
	spawn.Size = Vector3.new(7, 0.6, 7)
	local spawnPosition = Vector3.new(34, 0.6, 98)
	spawn.CFrame = CFrame.lookAt(spawnPosition, Vector3.new(39, 2.6, 87))
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Material = Enum.Material.Concrete
	spawn.Color = PALETTE.concrete
	spawn.Transparency = 1
	spawn.Parent = folder
	self._refs.spawn = spawn

	local cameraTerminal = createPart(folder, "CameraTerminal", Vector3.new(1, 1, 1), CFrame.lookAt(Vector3.new(51, 8, 99), Vector3.new(39, 4.5, 87)), PALETTE.orange, Enum.Material.SmoothPlastic, false)
	cameraTerminal.Transparency = 1
	local cameraCrane = createPart(folder, "CameraCrane", Vector3.new(1, 1, 1), CFrame.lookAt(Vector3.new(35, 14, 72), Vector3.new(0, 8, 34)), PALETTE.orange, Enum.Material.SmoothPlastic, false)
	cameraCrane.Transparency = 1
	local cameraLanding = createPart(folder, "CameraLanding", Vector3.new(1, 1, 1), CFrame.lookAt(Vector3.new(26, 7, 67), Vector3.new(0, 2, 55)), PALETTE.orange, Enum.Material.SmoothPlastic, false)
	cameraLanding.Transparency = 1
	return self._refs
end

function PhaseThreeWorldBuilder:getReferences(): any
	return self._refs
end

function PhaseThreeWorldBuilder:setTerminalActive(active: boolean)
	local lamp = self._refs.terminalLamp
	if lamp then
		lamp.Color = if active then Color3.fromRGB(255, 127, 46) else PALETTE.orange
		local light = lamp:FindFirstChildOfClass("PointLight")
		if light then light.Brightness = if active then 1.8 else 0.25 end
	end
	local button = self._refs.terminalButton
	if button then
		button.CFrame *= CFrame.new(0, 0, if active then 0.12 else -0.12)
	end
	if active then
		playCue(self._refs.terminal or self._folder, "terminal_button")
		task.delay(0.14, function()
			if self._refs.terminal then playCue(self._refs.terminal, "electrical_relay") end
		end)
	end
end

function PhaseThreeWorldBuilder:prepareDelivery(recovery: any, clientRecovery: any)
	if self._intakeModel ~= nil then error("intake visual already occupied") end
	local model = VehicleProxyFactory.create(clientRecovery.visualFamily.id, recovery, self._folder)
	model:PivotTo(CFrame.new(0, 5.5, -49))
	self._intakeModel = model
	self:_setRig(-49, 10.5)
	return model
end

function PhaseThreeWorldBuilder:_moveCargo(targetZ: number, targetY: number, duration: number)
	local model = self._intakeModel
	if model == nil then error("missing prepared cargo") end
	local start = model:GetPivot().Position
	local driver = Instance.new("NumberValue")
	driver.Value = 0
	local connection = driver.Changed:Connect(function(alpha)
		local z = start.Z + (targetZ - start.Z) * alpha
		local y = start.Y + (targetY - start.Y) * alpha
		model:PivotTo(CFrame.new(0, y, z))
		self:_setRig(z, y + 5.3)
	end)
	local tween = TweenService:Create(driver, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Value = 1 })
	tween:Play()
	tween.Completed:Wait()
	connection:Disconnect()
	driver:Destroy()
end

function PhaseThreeWorldBuilder:animateDelivery(recovery: any, reducedMotion: boolean)
	if self._intakeModel == nil then error("delivery not prepared") end
	VehicleProxyFactory.reveal(self._intakeModel)
	playCue(self._refs.craneAudio, "warning_bell")
	playCue(self._refs.craneAudio, "crane_motor")
	if reducedMotion then
		self._intakeModel:PivotTo(CFrame.new(0, 1.1, 55))
		self:_setRig(55, 7.0)
		task.wait(PhaseThreeConfig.Presentation.ReducedMotionDeliverySeconds)
	else
		playCue(self._refs.craneAudio, "chain_movement")
		self:_moveCargo(-49, 11.5, 0.75)
		self:_moveCargo(-49, 16.0, 0.9)
		self:_moveCargo(55, 15.2, 2.65)
		self:_moveCargo(55, 1.15, 1.45)
		self:_moveCargo(55, 1.43, 0.18)
		self:_moveCargo(55, 1.1, 0.28)
	end
	self._intakeModel:PivotTo(CFrame.new(0, 1.1, 55))
	self:_setRig(55, 8.6)
	local dust = self._refs.landingDust
	if dust then dust:Emit(20) end
	playCue(self._refs.intakePad, "metal_impact")
	task.delay(0.12, function()
		if self._refs.intakePad then playCue(self._refs.intakePad, "dust_landing") end
	end)
	return recovery.vehicleRecord.uid
end

function PhaseThreeWorldBuilder:recoverDelivery(recovery: any, clientRecovery: any)
	if self._intakeModel == nil then
		self:prepareDelivery(recovery, clientRecovery)
	end
	VehicleProxyFactory.reveal(self._intakeModel)
	self._intakeModel:PivotTo(CFrame.new(0, 1.1, 55))
	self:_setRig(55, 8.6)
	return recovery.vehicleRecord.uid
end

function PhaseThreeWorldBuilder:storeVehicle(slotIndex: number)
	local model = self._intakeModel
	if model == nil then return end
	local target = if slotIndex == 1 then self._refs.projectBay.CFrame else self._refs.expansionPosition
	model:PivotTo(target)
	model:SetAttribute("RuntimeDisposition", "Stored")
	table.insert(self._storedModels, model)
	self._intakeModel = nil
	playCue(self._refs.garage, "vehicle_stored")
end

function PhaseThreeWorldBuilder:quickSellVehicle()
	local model = self._intakeModel
	if model == nil then return end
	self._intakeModel = nil
	playCue(self._refs.quickSellPrompt.Parent, "vehicle_quick_sold")
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			TweenService:Create(item, TweenInfo.new(0.35), { Transparency = 1 }):Play()
		end
	end
	Debris:AddItem(model, 0.5)
end

function PhaseThreeWorldBuilder:applyUpgrade()
	if self._upgradeApplied then return end
	self._upgradeApplied = true
	local expansion = Instance.new("Model")
	expansion.Name = "ExteriorStorageExpansion"
	expansion:SetAttribute("VisiblePropertyUpgrade", true)
	expansion.Parent = self._folder
	createPart(expansion, "ExpandedConcretePad", Vector3.new(24, 0.75, 22), CFrame.new(54, 0.38, 116), PALETTE.concrete, Enum.Material.Concrete)
	for _, x in { 44, 64 } do
		createPart(expansion, "ShelterPost", Vector3.new(0.8, 9, 0.8), CFrame.new(x, 4.6, 108), PALETTE.darkSteel, Enum.Material.Metal)
		createPart(expansion, "ShelterPost", Vector3.new(0.8, 9, 0.8), CFrame.new(x, 4.6, 124), PALETTE.darkSteel, Enum.Material.Metal)
	end
	createPart(expansion, "ShelterRoof", Vector3.new(23, 0.7, 19), CFrame.new(54, 9.2, 116), PALETTE.green, Enum.Material.CorrodedMetal)
	local sign = createPart(expansion, "ExpansionSign", Vector3.new(10, 1.8, 0.2), CFrame.new(54, 7.7, 106.52), PALETTE.charcoal, Enum.Material.Metal, false)
	addSurfaceLabel(sign, "EXTERIOR STORAGE // 02", Enum.NormalId.Front, PALETTE.positive)
	for _, x in { 46, 62 } do
		local light = createPart(expansion, "ExpansionLight", Vector3.new(5, 0.18, 0.6), CFrame.new(x, 8.65, 116), Color3.fromRGB(236, 219, 170), Enum.Material.Neon, false)
		local surface = Instance.new("SurfaceLight")
		surface.Face = Enum.NormalId.Bottom
		surface.Brightness = 0.7
		surface.Range = 14
		surface.Parent = light
	end
	playCue(self._refs.upgradeBoard, "property_construction")
end

return PhaseThreeWorldBuilder
