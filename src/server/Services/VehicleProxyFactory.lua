--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local DeterministicRng = require(Shared.Util.DeterministicRng)
local PhaseThreeConfig = require(Shared.Config.PhaseThreeConfig)

local VehicleProxyFactory = {}

local STYLE = {
	compact_hatch = { length = 10.2, width = 5.6, hood = 2.3, cabin = 5.1, cabinHeight = 2.7, trunk = 1.2, roofSlope = 0.25 },
	sedan = { length = 12.4, width = 5.8, hood = 3.2, cabin = 5.2, cabinHeight = 2.6, trunk = 2.5, roofSlope = 0.15 },
	muscle_coupe = { length = 12.8, width = 6.1, hood = 4.3, cabin = 4.4, cabinHeight = 2.25, trunk = 2.1, roofSlope = 0.4 },
	pickup = { length = 13.2, width = 6.1, hood = 3.4, cabin = 3.8, cabinHeight = 2.7, trunk = 4.2, roofSlope = 0.05 },
	sports_coupe = { length = 11.9, width = 6.2, hood = 3.4, cabin = 4.2, cabinHeight = 1.9, trunk = 2.0, roofSlope = 0.55 },
}

local COLORS = {
	Color3.fromRGB(112, 64, 42),
	Color3.fromRGB(67, 91, 73),
	Color3.fromRGB(157, 148, 119),
	Color3.fromRGB(61, 83, 101),
}

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local item = Instance.new("Part")
	item.Name = name
	item.Anchored = true
	item.CanCollide = false
	item.CanQuery = false
	item.CanTouch = false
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

local function familyById(styleId: string): any
	for _, family in PhaseThreeConfig.VisualFamilies do
		if family.id == styleId then return family end
	end
	return PhaseThreeConfig.VisualFamilies[1]
end

local function addWheel(model: Model, x: number, y: number, z: number, damaged: boolean)
	local wheel = part(
		model,
		"Wheel",
		Vector3.new(0.95, 2.7, 2.7),
		CFrame.new(x, y, z) * CFrame.Angles(0, 0, if damaged then math.rad(9) else 0),
		Color3.fromRGB(25, 27, 27),
		Enum.Material.Rubber
	)
	wheel.Shape = Enum.PartType.Cylinder
	local hub = part(
		model,
		"SteelHub",
		Vector3.new(1.0, 1.25, 1.25),
		wheel.CFrame,
		Color3.fromRGB(91, 87, 78),
		Enum.Material.CorrodedMetal
	)
	hub.Shape = Enum.PartType.Cylinder
end

function VehicleProxyFactory.create(styleId: string, recovery: any, parent: Instance): Model
	local family = familyById(styleId)
	local dimensions = STYLE[family.bodyStyle]
	local rng = DeterministicRng.new(recovery.generationSeed, "phase3_visual_proxy")
	local paint = COLORS[rng:nextInteger(1, #COLORS)]
	local severe = recovery.overallFloat > 0.67
	local model = Instance.new("Model")
	model.Name = "PrototypeVisualFamily_" .. family.id
	model:SetAttribute("PrototypeVisualFamily", true)
	model:SetAttribute("PrototypeVisualFamilyId", family.id)
	model:SetAttribute("AuthoritativeVehicleId", recovery.vehicleRecord.uid)
	model:SetAttribute("ProductionDefinitionId", recovery.selectedVehicleDefinitionId)
	model:SetAttribute("TemporaryArt", true)
	model.Parent = parent

	local root = part(model, "Root", Vector3.new(1, 1, 1), CFrame.new(), paint, Enum.Material.SmoothPlastic)
	root.Transparency = 1
	model.PrimaryPart = root

	local lowerY = 2.35
	part(model, "Chassis", Vector3.new(dimensions.width, 0.65, dimensions.length), CFrame.new(0, lowerY - 0.55, 0), Color3.fromRGB(48, 45, 40), Enum.Material.CorrodedMetal)
	part(model, "LowerBody", Vector3.new(dimensions.width, 1.55, dimensions.length), CFrame.new(0, lowerY, 0), paint, Enum.Material.Metal)
	local frontZ = -dimensions.length / 2 + dimensions.hood / 2
	part(model, "Hood", Vector3.new(dimensions.width - 0.18, 0.58, dimensions.hood), CFrame.new(0, lowerY + 1.02, frontZ), paint, Enum.Material.Metal)

	local cabinZ = -dimensions.length / 2 + dimensions.hood + dimensions.cabin / 2
	local cabin = part(
		model,
		"Cabin",
		Vector3.new(dimensions.width - 0.5, dimensions.cabinHeight, dimensions.cabin),
		CFrame.new(0, lowerY + 1.38 + dimensions.cabinHeight / 2, cabinZ)
			* CFrame.Angles(math.rad(dimensions.roofSlope * 2), 0, 0),
		paint,
		Enum.Material.Metal
	)
	local glassColor = Color3.fromRGB(50, 60, 61)
	local windshield = part(
		model,
		"Windshield",
		Vector3.new(dimensions.width - 0.85, dimensions.cabinHeight * 0.58, 0.12),
		cabin.CFrame * CFrame.new(0, 0.12, -dimensions.cabin / 2 - 0.02) * CFrame.Angles(math.rad(-15), 0, 0),
		glassColor,
		Enum.Material.Glass
	)
	windshield.Transparency = 0.24

	if family.bodyStyle == "pickup" then
		local bedZ = dimensions.length / 2 - dimensions.trunk / 2
		part(model, "PickupBed", Vector3.new(dimensions.width - 0.18, 0.8, dimensions.trunk), CFrame.new(0, lowerY + 0.65, bedZ), paint, Enum.Material.Metal)
		for _, x in { -dimensions.width / 2 + 0.18, dimensions.width / 2 - 0.18 } do
			part(model, "BedRail", Vector3.new(0.22, 1.25, dimensions.trunk), CFrame.new(x, lowerY + 1.12, bedZ), paint, Enum.Material.Metal)
		end
	else
		local trunkZ = dimensions.length / 2 - dimensions.trunk / 2
		part(model, "RearDeck", Vector3.new(dimensions.width - 0.18, 0.72, dimensions.trunk), CFrame.new(0, lowerY + 0.82, trunkZ), paint, Enum.Material.Metal)
	end

	local axleZ = dimensions.length * 0.31
	for _, x in { -dimensions.width / 2 - 0.08, dimensions.width / 2 + 0.08 } do
		addWheel(model, x, 1.35, -axleZ, severe and x > 0)
		addWheel(model, x, 1.35, axleZ, severe and x < 0)
	end

	local bumper = part(model, "FrontBumper", Vector3.new(dimensions.width + 0.1, 0.42, 0.34), CFrame.new(0, lowerY - 0.12, -dimensions.length / 2 - 0.18), Color3.fromRGB(110, 105, 93), Enum.Material.CorrodedMetal)
	if severe then bumper.CFrame *= CFrame.Angles(0, math.rad(4), math.rad(6)) end
	part(model, "RearBumper", Vector3.new(dimensions.width + 0.05, 0.4, 0.32), CFrame.new(0, lowerY - 0.1, dimensions.length / 2 + 0.17), Color3.fromRGB(92, 90, 82), Enum.Material.CorrodedMetal)

	for index = 1, 5 do
		local side = if index % 2 == 0 then -1 else 1
		local patch = part(
			model,
			"PatinaPatch",
			Vector3.new(0.06, 0.28 + rng:nextNumber() * 0.35, 0.6 + rng:nextNumber() * 1.2),
			CFrame.new(side * (dimensions.width / 2 + 0.035), lowerY + rng:nextNumber() * 0.9, -dimensions.length * 0.35 + rng:nextNumber() * dimensions.length * 0.7),
			Color3.fromRGB(112, 67, 38),
			Enum.Material.CorrodedMetal
		)
		patch.Transparency = math.max(0.15, 0.75 - recovery.overallFloat * 0.65)
	end

	local cover = part(
		model,
		"RecoveryCover",
		Vector3.new(dimensions.width + 1.1, dimensions.cabinHeight + 2.2, dimensions.length + 1.2),
		CFrame.new(0, lowerY + 1.5, 0),
		Color3.fromRGB(47, 51, 50),
		Enum.Material.Fabric
	)
	cover.Transparency = 0.05
	cover:SetAttribute("PresentationCover", true)

	local label = Instance.new("BillboardGui")
	label.Name = "PrototypeClassification"
	label.Size = UDim2.fromOffset(280, 56)
	label.StudsOffset = Vector3.new(0, dimensions.cabinHeight + 4.2, 0)
	label.AlwaysOnTop = false
	label.Enabled = false
	label.Parent = root
	local text = Instance.new("TextLabel")
	text.BackgroundColor3 = Color3.fromRGB(17, 19, 20)
	text.BackgroundTransparency = 0.15
	text.BorderSizePixel = 0
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = Color3.fromRGB(226, 222, 207)
	text.TextSize = 13
	text.TextWrapped = true
	text.Text = string.format("IRONCLAD MULE\nPROTOTYPE VISUAL FAMILY · %s", string.upper(family.displayName))
	text.Parent = label

	return model
end

function VehicleProxyFactory.reveal(model: Model)
	local cover = model:FindFirstChild("RecoveryCover")
	if cover then cover:Destroy() end
	local root = model.PrimaryPart
	if root then
		local label = root:FindFirstChild("PrototypeClassification")
		if label and label:IsA("BillboardGui") then label.Enabled = true end
	end
end

return table.freeze(VehicleProxyFactory)
