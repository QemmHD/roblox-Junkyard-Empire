--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InterfaceTokens = require(Shared.Config.InterfaceTokens)

local VehicleViewportRenderer = {}

local STYLE = table.freeze({
	compact_hatch = table.freeze({ length = 8.6, width = 4.8, hood = 1.9, cabin = 4.2, cabinHeight = 2.35, trunk = 1.0 }),
	sedan = table.freeze({ length = 10.2, width = 4.9, hood = 2.55, cabin = 4.25, cabinHeight = 2.25, trunk = 2.05 }),
	muscle_coupe = table.freeze({ length = 10.4, width = 5.15, hood = 3.35, cabin = 3.55, cabinHeight = 1.95, trunk = 1.75 }),
	pickup = table.freeze({ length = 10.8, width = 5.15, hood = 2.75, cabin = 3.0, cabinHeight = 2.3, trunk = 3.45 }),
	sports_coupe = table.freeze({ length = 9.7, width = 5.2, hood = 2.8, cabin = 3.45, cabinHeight = 1.68, trunk = 1.6 }),
})

local FAMILY_PAINT = table.freeze({
	cinder_compact = Color3.fromRGB(126, 80, 51),
	brassline_sedan = Color3.fromRGB(74, 101, 84),
	foundry_coupe = Color3.fromRGB(142, 126, 92),
	harbor_pickup = Color3.fromRGB(70, 91, 108),
	railbird_sport = Color3.fromRGB(126, 67, 55),
})

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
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
	item.Shape = shape or Enum.PartType.Block
	item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth
	item.Parent = parent
	return item
end

local function addWheel(model: Model, x: number, z: number, damaged: boolean)
	local angle = if damaged then math.rad(12) else 0
	local wheelCFrame = CFrame.new(x, 1.05, z) * CFrame.Angles(0, 0, angle)
	part(model, "Tire", Vector3.new(0.72, 2.15, 2.15), wheelCFrame, Color3.fromRGB(24, 25, 25), Enum.Material.Rubber, Enum.PartType.Cylinder)
	part(model, "SteelWheel", Vector3.new(0.76, 1.18, 1.18), wheelCFrame, Color3.fromRGB(96, 94, 86), Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
	part(model, "Hub", Vector3.new(0.8, 0.35, 0.35), wheelCFrame, Color3.fromRGB(48, 49, 47), Enum.Material.Metal, Enum.PartType.Cylinder)
end

local function familyStyle(family: any): any
	return STYLE[family.bodyStyle] or STYLE.compact_hatch
end

local function buildVehicle(family: any, conditionBandId: string?): Model
	local dimensions = familyStyle(family)
	local paint = FAMILY_PAINT[family.id] or InterfaceTokens.Colors.OrangePressed
	local rough = conditionBandId == "Rough" or conditionBandId == "rough" or conditionBandId == "Severe" or conditionBandId == "severe"
	local model = Instance.new("Model")
	model.Name = "VehiclePreview_" .. tostring(family.id)

	local root = part(model, "Root", Vector3.new(0.2, 0.2, 0.2), CFrame.new(), paint, Enum.Material.SmoothPlastic)
	root.Transparency = 1
	model.PrimaryPart = root

	local bodyY = 1.72
	part(model, "Chassis", Vector3.new(dimensions.width, 0.42, dimensions.length), CFrame.new(0, bodyY - 0.52, 0), Color3.fromRGB(47, 45, 41), Enum.Material.CorrodedMetal)
	part(model, "LowerBody", Vector3.new(dimensions.width, 1.12, dimensions.length), CFrame.new(0, bodyY, 0), paint, Enum.Material.Metal)

	local frontZ = -dimensions.length / 2 + dimensions.hood / 2
	local hood = part(model, "Hood", Vector3.new(dimensions.width - 0.12, 0.42, dimensions.hood), CFrame.new(0, bodyY + 0.74, frontZ), paint, Enum.Material.Metal)
	if rough then hood.CFrame *= CFrame.Angles(math.rad(-4), 0, math.rad(2)) end

	local cabinZ = -dimensions.length / 2 + dimensions.hood + dimensions.cabin / 2
	part(
		model,
		"Cabin",
		Vector3.new(dimensions.width - 0.48, dimensions.cabinHeight, dimensions.cabin),
		CFrame.new(0, bodyY + 0.88 + dimensions.cabinHeight / 2, cabinZ),
		paint,
		Enum.Material.Metal
	)

	local glass = Color3.fromRGB(43, 55, 59)
	local windshield = part(
		model,
		"Windshield",
		Vector3.new(dimensions.width - 0.78, dimensions.cabinHeight * 0.53, 0.09),
		CFrame.new(0, bodyY + 1.05 + dimensions.cabinHeight * 0.53, cabinZ - dimensions.cabin / 2 - 0.05) * CFrame.Angles(math.rad(-14), 0, 0),
		glass,
		Enum.Material.Glass
	)
	windshield.Transparency = 0.18

	for _, x in { -1, 1 } do
		local sideWindow = part(
			model,
			"SideWindow",
			Vector3.new(0.08, dimensions.cabinHeight * 0.48, dimensions.cabin * 0.58),
			CFrame.new(x * (dimensions.width / 2 - 0.2), bodyY + 1.08 + dimensions.cabinHeight * 0.5, cabinZ),
			glass,
			Enum.Material.Glass
		)
		sideWindow.Transparency = 0.2
		part(
			model,
			"DoorSeam",
			Vector3.new(0.055, dimensions.cabinHeight * 0.72, 0.05),
			CFrame.new(x * (dimensions.width / 2 + 0.012), bodyY + 0.98, cabinZ + dimensions.cabin * 0.22),
			Color3.fromRGB(54, 52, 47),
			Enum.Material.Metal
		)
	end

	if family.bodyStyle == "pickup" then
		local bedZ = dimensions.length / 2 - dimensions.trunk / 2
		part(model, "PickupBed", Vector3.new(dimensions.width - 0.12, 0.62, dimensions.trunk), CFrame.new(0, bodyY + 0.47, bedZ), paint, Enum.Material.Metal)
		for _, x in { -dimensions.width / 2 + 0.14, dimensions.width / 2 - 0.14 } do
			part(model, "BedRail", Vector3.new(0.18, 0.95, dimensions.trunk), CFrame.new(x, bodyY + 0.83, bedZ), paint, Enum.Material.Metal)
		end
	else
		local trunkZ = dimensions.length / 2 - dimensions.trunk / 2
		part(model, "RearDeck", Vector3.new(dimensions.width - 0.12, 0.48, dimensions.trunk), CFrame.new(0, bodyY + 0.61, trunkZ), paint, Enum.Material.Metal)
	end

	local axleZ = dimensions.length * 0.31
	for _, x in { -dimensions.width / 2 - 0.03, dimensions.width / 2 + 0.03 } do
		addWheel(model, x, -axleZ, rough and x > 0)
		addWheel(model, x, axleZ, rough and x < 0)
	end

	local chrome = Color3.fromRGB(126, 124, 114)
	local bumper = part(model, "FrontBumper", Vector3.new(dimensions.width + 0.06, 0.28, 0.26), CFrame.new(0, bodyY - 0.14, -dimensions.length / 2 - 0.13), chrome, Enum.Material.CorrodedMetal)
	if rough then bumper.CFrame *= CFrame.Angles(0, math.rad(3), math.rad(5)) end
	part(model, "RearBumper", Vector3.new(dimensions.width + 0.04, 0.27, 0.25), CFrame.new(0, bodyY - 0.12, dimensions.length / 2 + 0.13), chrome, Enum.Material.CorrodedMetal)

	for _, x in { -dimensions.width * 0.28, dimensions.width * 0.28 } do
		part(model, "Headlight", Vector3.new(0.72, 0.42, 0.08), CFrame.new(x, bodyY + 0.29, -dimensions.length / 2 - 0.19), Color3.fromRGB(224, 205, 154), Enum.Material.Neon)
	end
	part(model, "Grille", Vector3.new(dimensions.width * 0.36, 0.43, 0.08), CFrame.new(0, bodyY + 0.08, -dimensions.length / 2 - 0.2), Color3.fromRGB(55, 57, 55), Enum.Material.Metal)

	for index = 1, 4 do
		local side = if index % 2 == 0 then -1 else 1
		local patch = part(
			model,
			"Patina",
			Vector3.new(0.045, 0.22 + index * 0.035, 0.52 + index * 0.11),
			CFrame.new(side * (dimensions.width / 2 + 0.028), bodyY + 0.18 + (index % 3) * 0.24, -dimensions.length * 0.32 + index * dimensions.length * 0.13),
			Color3.fromRGB(118, 68, 36),
			Enum.Material.CorrodedMetal
		)
		patch.Transparency = if rough then 0.08 else 0.36
	end

	return model
end

function VehicleViewportRenderer.render(viewport: ViewportFrame, family: any, conditionBandId: string?)
	for _, child in viewport:GetChildren() do child:Destroy() end
	viewport.BackgroundColor3 = InterfaceTokens.Colors.Black
	viewport.BackgroundTransparency = 0.12
	viewport.Ambient = Color3.fromRGB(148, 144, 129)
	viewport.LightColor = Color3.fromRGB(255, 231, 189)
	viewport.LightDirection = Vector3.new(-0.6, -1, -0.35)

	local world = Instance.new("WorldModel")
	world.Name = "PreviewWorld"
	world.Parent = viewport
	local model = buildVehicle(family, conditionBandId)
	model.Parent = world
	model:PivotTo(CFrame.new(0, -1.05, 0) * CFrame.Angles(0, math.rad(-28), 0))

	local camera = Instance.new("Camera")
	camera.Name = "PreviewCamera"
	camera.FieldOfView = 33
	camera.CFrame = CFrame.lookAt(Vector3.new(10.8, 6.6, 12.8), Vector3.new(0, 1.15, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

return table.freeze(VehicleViewportRenderer)
