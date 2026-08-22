--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InterfaceTokens = require(Shared.Config.InterfaceTokens)
local PhaseThreeConfig = require(Shared.Config.PhaseThreeConfig)
local RecoveryInterfaceModel = require(Shared.Presentation.RecoveryInterfaceModel)
local RecoveryLayoutModel = require(Shared.Presentation.RecoveryLayoutModel)
local VehicleViewportRenderer = require(script.Parent.Parent.UI.VehicleViewportRenderer)

local Colors = InterfaceTokens.Colors
local Fonts = InterfaceTokens.Fonts

local RecoveryUIController = {}
RecoveryUIController.__index = RecoveryUIController

local money = RecoveryInterfaceModel.money
local humanize = RecoveryInterfaceModel.humanize

local function frame(parent: Instance, name: string, color: Color3, transparency: number?): Frame
	local item = Instance.new("Frame")
	item.Name = name
	item.BackgroundColor3 = color
	item.BackgroundTransparency = transparency or 0
	item.BorderSizePixel = 0
	item.Parent = parent
	return item
end

local function corner(parent: GuiObject, radius: number?)
	local item = Instance.new("UICorner")
	item.CornerRadius = UDim.new(0, radius or InterfaceTokens.Radii.Medium)
	item.Parent = parent
end

local function stroke(parent: GuiObject, color: Color3?, thickness: number?, transparency: number?): UIStroke
	local item = Instance.new("UIStroke")
	item.Color = color or Colors.SteelDark
	item.Thickness = thickness or 1
	item.Transparency = transparency or 0
	item.Parent = parent
	return item
end

local function gradient(parent: GuiObject, startColor: Color3, endColor: Color3, rotation: number?): UIGradient
	local item = Instance.new("UIGradient")
	item.Color = ColorSequence.new(startColor, endColor)
	item.Rotation = rotation or 90
	item.Parent = parent
	return item
end

local function label(parent: Instance, name: string, textValue: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.BackgroundTransparency = 1
	item.BorderSizePixel = 0
	item.Font = font or Fonts.Body
	item.Text = textValue
	item.TextColor3 = color
	item.TextSize = size
	item.TextWrapped = true
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextYAlignment = Enum.TextYAlignment.Center
	item.Parent = parent
	return item
end

local function button(parent: Instance, name: string, textValue: string, color: Color3): TextButton
	local item = Instance.new("TextButton")
	item.Name = name
	item.AutoButtonColor = false
	item.BackgroundColor3 = color
	item.BorderSizePixel = 0
	item.Font = Fonts.Heading
	item.Text = textValue
	item.TextColor3 = Colors.White
	item.TextSize = InterfaceTokens.TextSizes.Button
	item.Selectable = true
	item.Active = true
	item.Parent = parent
	corner(item, InterfaceTokens.Radii.Small)
	local border = stroke(item, Colors.Steel, 1, 0.42)
	local scale = Instance.new("UIScale")
	scale.Parent = item
	local scaleTween: Tween? = nil
	local function setScale(value: number)
		if scaleTween then scaleTween:Cancel() end
		scaleTween = TweenService:Create(
			scale,
			TweenInfo.new(InterfaceTokens.Timing.Fast, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Scale = value }
		)
		scaleTween:Play()
	end
	local function setHover(hovered: boolean)
		if not item.Active then return end
		local restColor = if item:GetAttribute("SelectedSource") == true
			then Color3.fromRGB(65, 49, 40)
			else color
		item.BackgroundColor3 = if hovered then restColor:Lerp(Colors.OrangeBright, 0.18) else restColor
		border.Color = if hovered then Colors.Focus else Colors.Steel
		border.Transparency = if hovered then 0.08 else 0.42
	end
	item.SelectionGained:Connect(function()
		setHover(true)
	end)
	item.SelectionLost:Connect(function()
		setScale(1)
		if item:GetAttribute("SelectedSource") ~= true then setHover(false) end
	end)
	item.MouseEnter:Connect(function()
		setHover(true)
	end)
	item.MouseLeave:Connect(function()
		setScale(1)
		if item:GetAttribute("SelectedSource") ~= true then setHover(false) end
	end)
	item.MouseButton1Down:Connect(function()
		if item.Active then setScale(0.965) end
	end)
	item.MouseButton1Up:Connect(function() setScale(1) end)
	return item
end

local function separator(parent: Instance, position: UDim2, size: UDim2)
	local item = frame(parent, "Separator", Colors.SteelDark, 0.25)
	item.Position = position
	item.Size = size
end

local function toneColor(tone: string): Color3
	if tone == "positive" then return Colors.PositiveBright end
	if tone == "warning" then return Colors.Warning end
	if tone == "negative" then return Colors.Negative end
	return Colors.TechnicalBright
end

local function inputHint(): string
	if UserInputService.TouchEnabled then return "TAP TO SELECT" end
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then return "A SELECT  ·  B CLOSE" end
	return "CLICK TO SELECT  ·  ESC CLOSE"
end

local function usesFocusSelection(): boolean
	return not UserInputService.TouchEnabled
end

function RecoveryUIController.new(audioController: any)
	local self = setmetatable({}, RecoveryUIController)
	self._audio = audioController
	self._callbacks = {}
	self._state = nil
	self._selectedPoolId = "municipal_tow_load"
	self._sourceButtons = {}
	self._sourceById = {}
	self._sourceCardRefs = {}
	self._reelGeneration = 0
	self._recoveryActive = false
	self._terminalMode = "Choice"
	self:_build()
	return self
end

function RecoveryUIController:setCallbacks(callbacks: any)
	self._callbacks = callbacks
end

function RecoveryUIController:_build()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("JunkyardEmpirePhaseThreeUI")
	if existing then existing:Destroy() end
	local gui = Instance.new("ScreenGui")
	gui.Name = "JunkyardEmpirePhaseThreeUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ClipToDeviceSafeArea = true
	gui.DisplayOrder = 40
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	self._gui = gui

	local root = frame(gui, "SafeRoot", Colors.Black, 1)
	root.Size = UDim2.fromScale(1, 1)
	self._root = root

	local objective = frame(root, "Objective", Colors.Panel, 0.08)
	objective.Position = UDim2.fromOffset(20, InterfaceTokens.Layout.TopHudOffset)
	objective.Size = UDim2.fromOffset(430, 74)
	corner(objective, InterfaceTokens.Radii.Medium)
	stroke(objective, Colors.SteelDark, 1, 0.2)
	gradient(objective, Colors.PanelRaised, Colors.Panel, 0)
	local objectiveStripe = frame(objective, "Stripe", Colors.Orange, 0)
	objectiveStripe.Size = UDim2.new(0, 7, 1, 0)
	local objectiveEyebrow = label(objective, "Eyebrow", "CURRENT YARD ORDER", 11, Colors.OrangeBright, Fonts.Technical)
	objectiveEyebrow.Position = UDim2.fromOffset(21, 8)
	objectiveEyebrow.Size = UDim2.new(1, -34, 0, 18)
	local objectiveText = label(objective, "Text", "Approach the crane recovery terminal.", 16, Colors.Paper, Fonts.Heading)
	objectiveText.Position = UDim2.fromOffset(21, 27)
	objectiveText.Size = UDim2.new(1, -34, 0, 38)
	self._objective = objectiveText
	self._objectivePanel = objective

	local hud = frame(root, "YardStatus", Colors.Panel, 0.08)
	hud.AnchorPoint = Vector2.new(0.5, 0)
	hud.Position = UDim2.new(0.5, 0, 0, InterfaceTokens.Layout.TopHudOffset)
	hud.Size = UDim2.fromOffset(350, 66)
	corner(hud, InterfaceTokens.Radii.Medium)
	stroke(hud, Colors.SteelDark, 1, 0.2)
	gradient(hud, Colors.PanelRaised, Colors.Panel, 0)
	local cashCaption = label(hud, "CashCaption", "AVAILABLE CASH", 10, Colors.Subtle, Fonts.Technical)
	cashCaption.Position = UDim2.fromOffset(18, 7)
	cashCaption.Size = UDim2.new(0.5, -28, 0, 17)
	local cash = label(hud, "Cash", "$0", 20, Colors.Paper, Fonts.Technical)
	cash.Position = UDim2.fromOffset(18, 24)
	cash.Size = UDim2.new(0.5, -28, 0, 32)
	local divider = frame(hud, "Divider", Colors.Line, 0.15)
	divider.Position = UDim2.new(0.5, 0, 0, 9)
	divider.Size = UDim2.new(0, 1, 1, -18)
	local storageCaption = label(hud, "StorageCaption", "PROJECT BAYS", 10, Colors.Subtle, Fonts.Technical)
	storageCaption.Position = UDim2.new(0.5, 18, 0, 7)
	storageCaption.Size = UDim2.new(0.5, -30, 0, 17)
	local storage = label(hud, "Storage", "0 / 1", 20, Colors.Paper, Fonts.Technical)
	storage.Position = UDim2.new(0.5, 18, 0, 24)
	storage.Size = UDim2.new(0.5, -30, 0, 32)
	self._hudCash = cash
	self._hudStorage = storage
	self._hudPanel = hud

	local modal = frame(root, "TerminalModal", Colors.Scrim, 0.18)
	modal.Size = UDim2.fromScale(1, 1)
	modal.Visible = false
	self._modal = modal
	local panel = frame(modal, "IndustrialTerminalPanel", Colors.Canvas, 0)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(InterfaceTokens.Layout.MaximumPanelWidth, InterfaceTokens.Layout.MaximumPanelHeight)
	corner(panel, InterfaceTokens.Radii.Large)
	stroke(panel, Colors.Steel, 2, 0.08)
	gradient(panel, Colors.Canvas, Color3.fromRGB(12, 14, 15), 90)
	self._panel = panel

	local header = frame(panel, "Header", Colors.PanelRaised, 0)
	header.Position = UDim2.fromOffset(2, 2)
	header.Size = UDim2.new(1, -4, 0, 76)
	local headerStripe = frame(header, "Stripe", Colors.Orange, 0)
	headerStripe.Size = UDim2.new(0, 8, 1, 0)
	local title = label(header, "Title", "CRANE RECOVERY TERMINAL", 23, Colors.Paper, Fonts.Heading)
	title.Position = UDim2.fromOffset(26, 8)
	title.Size = UDim2.new(1, -250, 0, 31)
	local headerStatus = label(header, "Status", "SECURE LINK  ·  READY", 12, Colors.TechnicalBright, Fonts.Technical)
	headerStatus.Position = UDim2.fromOffset(26, 42)
	headerStatus.Size = UDim2.new(1, -250, 0, 22)
	self._headerStatus = headerStatus
	local headerHint = label(header, "InputHint", inputHint(), 10, Colors.Subtle, Fonts.Technical)
	headerHint.AnchorPoint = Vector2.new(1, 0.5)
	headerHint.Position = UDim2.new(1, -92, 0.5, 0)
	headerHint.Size = UDim2.fromOffset(150, 30)
	headerHint.TextXAlignment = Enum.TextXAlignment.Right
	local close = button(header, "Close", "CLOSE", Colors.SteelDark)
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -10, 0.5, 0)
	close.Size = UDim2.fromOffset(70, 48)
	close.TextSize = 12
	close.Activated:Connect(function()
		self:closeTerminal()
	end)
	self._header = header
	self._headerTitle = title
	self._headerHint = headerHint
	self._closeButton = close

	local body = Instance.new("ScrollingFrame")
	body.Name = "TerminalBody"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(14, 90)
	body.Size = UDim2.new(1, -28, 1, -206)
	body.CanvasSize = UDim2.new()
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = Colors.Steel
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.Parent = panel
	self._body = body

	local sourceColumn = frame(body, "SourceColumn", Colors.Panel, 0)
	corner(sourceColumn, InterfaceTokens.Radii.Medium)
	stroke(sourceColumn, Colors.SteelDark, 1, 0.18)
	local sourceHeading = label(sourceColumn, "Heading", "01  CHOOSE A SUPPLIER", 12, Colors.OrangeBright, Fonts.Technical)
	sourceHeading.Position = UDim2.fromOffset(14, 10)
	sourceHeading.Size = UDim2.new(1, -28, 0, 24)
	separator(sourceColumn, UDim2.fromOffset(14, 39), UDim2.new(1, -28, 0, 1))
	self._sourceColumn = sourceColumn
	self._sourceHeading = sourceHeading

	local reelColumn = frame(body, "ReelColumn", Colors.Panel, 0)
	corner(reelColumn, InterfaceTokens.Radii.Medium)
	stroke(reelColumn, Colors.SteelDark, 1, 0.18)
	local reelHeading = label(reelColumn, "Heading", "02  INCOMING RECOVERY", 12, Colors.TechnicalBright, Fonts.Technical)
	reelHeading.Position = UDim2.fromOffset(14, 10)
	reelHeading.Size = UDim2.new(1, -28, 0, 24)
	local reelViewport = frame(reelColumn, "Viewport", Colors.Black, 0.06)
	reelViewport.ClipsDescendants = true
	reelViewport.Position = UDim2.fromOffset(14, 44)
	reelViewport.Size = UDim2.new(1, -28, 1, -140)
	corner(reelViewport, InterfaceTokens.Radii.Medium)
	stroke(reelViewport, Colors.SteelDark, 1, 0.35)
	local idlePreview = Instance.new("ViewportFrame")
	idlePreview.Name = "IdleVehiclePreview"
	idlePreview.BackgroundTransparency = 1
	idlePreview.Size = UDim2.fromScale(1, 1)
	idlePreview.ZIndex = 2
	idlePreview.Parent = reelViewport
	VehicleViewportRenderer.render(idlePreview, PhaseThreeConfig.VisualFamilies[4], nil)
	local idleScrim = frame(idlePreview, "UnknownScrim", Colors.Black, 0.5)
	idleScrim.Size = UDim2.fromScale(1, 1)
	idleScrim.ZIndex = 4
	local idleLabel = label(idlePreview, "UnknownLabel", "OUTCOME HIDDEN UNTIL SERVER COMMIT", 12, Colors.Paper, Fonts.Technical)
	idleLabel.AnchorPoint = Vector2.new(0.5, 1)
	idleLabel.Position = UDim2.new(0.5, 0, 1, -16)
	idleLabel.Size = UDim2.new(1, -28, 0, 30)
	idleLabel.TextXAlignment = Enum.TextXAlignment.Center
	idleLabel.ZIndex = 5
	self._idlePreview = idlePreview
	local centerLine = frame(reelViewport, "TargetLine", Colors.Orange, 0)
	centerLine.AnchorPoint = Vector2.new(0.5, 0)
	centerLine.Position = UDim2.fromScale(0.5, 0)
	centerLine.Size = UDim2.new(0, 2, 1, 0)
	centerLine.ZIndex = 8
	local track = frame(reelViewport, "Track", Colors.Black, 1)
	track.Position = UDim2.fromOffset(0, 8)
	track.Size = UDim2.new(0, 1, 1, -16)
	track.ZIndex = 6
	self._reelViewport = reelViewport
	self._reelTrack = track
	local reelStatus = label(reelColumn, "ReelStatus", "SELECT A SOURCE TO REVIEW REAL ODDS.", 12, Colors.Muted, Fonts.Technical)
	reelStatus.Position = UDim2.new(0, 14, 1, -88)
	reelStatus.Size = UDim2.new(1, -28, 0, 40)
	reelStatus.TextXAlignment = Enum.TextXAlignment.Center
	self._reelStatus = reelStatus
	local skip = button(reelColumn, "SkipReveal", "SKIP REVEAL", Colors.SteelDark)
	skip.AnchorPoint = Vector2.new(0.5, 1)
	skip.Position = UDim2.new(0.5, 0, 1, -11)
	skip.Size = UDim2.fromOffset(184, 48)
	skip.Visible = false
	skip.Activated:Connect(function()
		if self._callbacks.onSkip then self._callbacks.onSkip() end
		skip.Visible = false
	end)
	self._skipButton = skip
	self._reelColumn = reelColumn
	self._reelHeading = reelHeading

	local detailColumn = frame(body, "DetailColumn", Colors.Panel, 0)
	corner(detailColumn, InterfaceTokens.Radii.Medium)
	stroke(detailColumn, Colors.SteelDark, 1, 0.18)
	local detailHeading = label(detailColumn, "Heading", "03  REVIEW THE ODDS", 12, Colors.OrangeBright, Fonts.Technical)
	detailHeading.Position = UDim2.fromOffset(14, 10)
	detailHeading.Size = UDim2.new(1, -28, 0, 24)
	separator(detailColumn, UDim2.fromOffset(14, 39), UDim2.new(1, -28, 0, 1))
	local detailName = label(detailColumn, "SourceName", "MUNICIPAL TOW LOAD", 20, Colors.Paper, Fonts.Heading)
	detailName.Position = UDim2.fromOffset(14, 48)
	detailName.Size = UDim2.new(1, -28, 0, 48)
	local detailCharacter = label(detailColumn, "Character", "", 13, Colors.Muted, Fonts.Body)
	detailCharacter.Position = UDim2.fromOffset(14, 96)
	detailCharacter.Size = UDim2.new(1, -28, 0, 58)
	local odds = label(detailColumn, "Odds", "", 13, Colors.Paper, Fonts.Technical)
	odds.Position = UDim2.fromOffset(14, 162)
	odds.Size = UDim2.new(1, -28, 0, 116)
	odds.TextYAlignment = Enum.TextYAlignment.Top
	local risks = label(detailColumn, "Risks", "", 12, Colors.Warning, Fonts.Technical)
	risks.Position = UDim2.fromOffset(14, 286)
	risks.Size = UDim2.new(1, -28, 0, 76)
	risks.TextYAlignment = Enum.TextYAlignment.Top
	local guarantee = label(detailColumn, "Guarantee", "", 12, Colors.TechnicalBright, Fonts.Technical)
	guarantee.Position = UDim2.fromOffset(14, 370)
	guarantee.Size = UDim2.new(1, -28, 0, 86)
	guarantee.TextYAlignment = Enum.TextYAlignment.Top
	self._detailName = detailName
	self._detailCharacter = detailCharacter
	self._detailOdds = odds
	self._detailRisks = risks
	self._detailGuarantee = guarantee
	self._detailColumn = detailColumn
	self._detailHeading = detailHeading

	local bottom = frame(panel, "CommitBar", Colors.PanelRaised, 0)
	bottom.AnchorPoint = Vector2.new(0, 1)
	bottom.Position = UDim2.new(0, 2, 1, -2)
	bottom.Size = UDim2.new(1, -4, 0, 108)
	local bottomInfo = label(bottom, "Balance", "CASH $0  ·  PROJECT BAYS 0/1", 13, Colors.Paper, Fonts.Technical)
	bottomInfo.Position = UDim2.fromOffset(20, 16)
	bottomInfo.Size = UDim2.new(0.54, -24, 0, 28)
	local cost = label(bottom, "Cost", "SELECT A SUPPLIER", 12, Colors.Muted, Fonts.Technical)
	cost.Position = UDim2.fromOffset(20, 49)
	cost.Size = UDim2.new(0.54, -24, 0, 34)
	local activate = button(bottom, "ActivateRecovery", "ACTIVATE RECOVERY", Colors.Orange)
	activate.AnchorPoint = Vector2.new(1, 0.5)
	activate.Position = UDim2.new(1, -18, 0.5, 0)
	activate.Size = UDim2.new(0.42, 0, 0, 68)
	activate.TextSize = 17
	activate.Activated:Connect(function()
		if activate.Active and self._callbacks.onActivate then self._callbacks.onActivate(self._selectedPoolId) end
	end)
	self._bottomInfo = bottomInfo
	self._cost = cost
	self._activate = activate
	self._commitBar = bottom

	local disposition = frame(root, "DispositionPanel", Colors.Canvas, 0.02)
	disposition.AnchorPoint = Vector2.new(0.5, 0.5)
	disposition.Position = UDim2.fromScale(0.5, 0.5)
	disposition.Size = UDim2.fromOffset(760, 420)
	disposition.Visible = false
	disposition.ZIndex = 30
	corner(disposition, InterfaceTokens.Radii.Large)
	stroke(disposition, Colors.Steel, 2, 0.12)
	gradient(disposition, Colors.Canvas, Color3.fromRGB(13, 15, 16), 90)
	local dispositionAccent = frame(disposition, "RarityAccent", Colors.Orange, 0)
	dispositionAccent.Size = UDim2.new(1, 0, 0, 5)
	dispositionAccent.ZIndex = 31
	local dispositionTitle = label(disposition, "Title", "WRECK DELIVERED", 21, Colors.Paper, Fonts.Heading)
	dispositionTitle.Position = UDim2.fromOffset(18, 13)
	dispositionTitle.Size = UDim2.new(1, -36, 0, 34)
	dispositionTitle.ZIndex = 31
	local dispositionKicker = label(disposition, "DecisionPrompt", "KEEP THE DISCOVERY OR TAKE THE GUARANTEED CASH", 10, Colors.Subtle, Fonts.Technical)
	dispositionKicker.Position = UDim2.fromOffset(18, 38)
	dispositionKicker.Size = UDim2.new(1, -36, 0, 18)
	dispositionKicker.ZIndex = 31
	local dispositionViewport = Instance.new("ViewportFrame")
	dispositionViewport.Name = "VehiclePreview"
	dispositionViewport.Position = UDim2.fromOffset(18, 58)
	dispositionViewport.Size = UDim2.fromOffset(300, 244)
	dispositionViewport.BorderSizePixel = 0
	dispositionViewport.ZIndex = 31
	dispositionViewport.Parent = disposition
	corner(dispositionViewport, InterfaceTokens.Radii.Medium)
	local dispositionViewportStroke = stroke(dispositionViewport, Colors.Line, 1, 0.1)
	local dispositionSummary = frame(disposition, "DecisionSummary", Colors.Panel, 0.08)
	dispositionSummary.Position = UDim2.fromOffset(334, 58)
	dispositionSummary.Size = UDim2.new(1, -352, 0, 244)
	dispositionSummary.ZIndex = 31
	corner(dispositionSummary, InterfaceTokens.Radii.Medium)
	stroke(dispositionSummary, Colors.SteelDark, 1, 0.24)
	local dispositionName = label(dispositionSummary, "VehicleName", "IRONCLAD MULE", 22, Colors.White, Fonts.Heading)
	dispositionName.Position = UDim2.fromOffset(16, 10)
	dispositionName.Size = UDim2.new(1, -32, 0, 32)
	dispositionName.ZIndex = 32
	local dispositionMeta = label(dispositionSummary, "VehicleMeta", "COMMON  ·  SALVAGE", 11, Colors.Muted, Fonts.Technical)
	dispositionMeta.Position = UDim2.fromOffset(16, 40)
	dispositionMeta.Size = UDim2.new(1, -32, 0, 34)
	dispositionMeta.TextYAlignment = Enum.TextYAlignment.Top
	dispositionMeta.ZIndex = 32
	local estimateCaption = label(dispositionSummary, "EstimateCaption", "ESTIMATED PROJECT VALUE", 10, Colors.Subtle, Fonts.Technical)
	estimateCaption.Position = UDim2.fromOffset(16, 82)
	estimateCaption.Size = UDim2.new(1, -32, 0, 18)
	estimateCaption.ZIndex = 32
	local dispositionEstimate = label(dispositionSummary, "Estimate", "$0 – $0", 21, Colors.Paper, Fonts.Heading)
	dispositionEstimate.Position = UDim2.fromOffset(16, 99)
	dispositionEstimate.Size = UDim2.new(1, -32, 0, 32)
	dispositionEstimate.ZIndex = 32
	local offerCaption = label(dispositionSummary, "OfferCaption", "GUARANTEED CASH OFFER", 10, Colors.Subtle, Fonts.Technical)
	offerCaption.Position = UDim2.fromOffset(16, 139)
	offerCaption.Size = UDim2.new(1, -32, 0, 18)
	offerCaption.ZIndex = 32
	local dispositionOffer = label(dispositionSummary, "Offer", "$0", 18, Colors.OrangeBright, Fonts.Heading)
	dispositionOffer.Position = UDim2.fromOffset(16, 156)
	dispositionOffer.Size = UDim2.new(1, -32, 0, 30)
	dispositionOffer.ZIndex = 32
	local dispositionStorage = label(dispositionSummary, "Storage", "PROJECT BAYS  0 / 1", 11, Colors.TechnicalBright, Fonts.Technical)
	dispositionStorage.Position = UDim2.fromOffset(16, 199)
	dispositionStorage.Size = UDim2.new(1, -32, 0, 28)
	dispositionStorage.ZIndex = 32
	local store = button(disposition, "Store", "KEEP AS PROJECT", Colors.Positive)
	store.Position = UDim2.new(0, 18, 1, -84)
	store.Size = UDim2.new(0.5, -27, 0, 66)
	store.ZIndex = 31
	store.Activated:Connect(function() if store.Active and self._callbacks.onStore then self._callbacks.onStore() end end)
	local quickSell = button(disposition, "QuickSell", "SELL FOR CASH", Colors.SteelDark)
	quickSell.AnchorPoint = Vector2.new(1, 0)
	quickSell.Position = UDim2.new(1, -18, 1, -84)
	quickSell.Size = UDim2.new(0.5, -27, 0, 66)
	quickSell.ZIndex = 31
	quickSell.Activated:Connect(function() if quickSell.Active and self._callbacks.onQuickSell then self._callbacks.onQuickSell() end end)
	self._disposition = disposition
	self._dispositionAccent = dispositionAccent
	self._dispositionTitle = dispositionTitle
	self._dispositionKicker = dispositionKicker
	self._dispositionSummary = dispositionSummary
	self._dispositionName = dispositionName
	self._dispositionMeta = dispositionMeta
	self._dispositionEstimate = dispositionEstimate
	self._dispositionOffer = dispositionOffer
	self._dispositionStorage = dispositionStorage
	self._dispositionViewport = dispositionViewport
	self._dispositionViewportStroke = dispositionViewportStroke
	self._storeButton = store
	self._quickSellButton = quickSell

	local upgrade = frame(root, "UpgradePanel", Colors.Canvas, 0.02)
	upgrade.AnchorPoint = Vector2.new(0.5, 0.5)
	upgrade.Position = UDim2.fromScale(0.5, 0.55)
	upgrade.Size = UDim2.fromOffset(520, 250)
	upgrade.Visible = false
	upgrade.ZIndex = 32
	corner(upgrade, 7)
	stroke(upgrade, Colors.Technical, 2, 0.12)
	local upgradeTitle = label(upgrade, "Title", "PROPERTY PLAN // EXTERIOR STORAGE", 17, Colors.Paper, Fonts.Heading)
	upgradeTitle.Position = UDim2.fromOffset(18, 14)
	upgradeTitle.Size = UDim2.new(1, -36, 0, 36)
	upgradeTitle.ZIndex = 33
	local upgradeDetail = label(upgrade, "Detail", "", 13, Colors.Muted, Fonts.Body)
	upgradeDetail.Position = UDim2.fromOffset(18, 55)
	upgradeDetail.Size = UDim2.new(1, -36, 0, 96)
	upgradeDetail.TextYAlignment = Enum.TextYAlignment.Top
	upgradeDetail.ZIndex = 33
	local purchase = button(upgrade, "Purchase", "AUTHORIZE CONTRACT", Colors.Technical)
	purchase.Position = UDim2.new(0, 18, 1, -74)
	purchase.Size = UDim2.new(1, -102, 0, 52)
	purchase.ZIndex = 33
	purchase.Activated:Connect(function() if purchase.Active and self._callbacks.onUpgrade then self._callbacks.onUpgrade() end end)
	local upgradeClose = button(upgrade, "Close", "X", Colors.SteelDark)
	upgradeClose.AnchorPoint = Vector2.new(1, 0)
	upgradeClose.Position = UDim2.new(1, -18, 1, -74)
	upgradeClose.Size = UDim2.fromOffset(56, 52)
	upgradeClose.ZIndex = 33
	upgradeClose.Activated:Connect(function() self:closeUpgrade() end)
	self._upgradeClose = upgradeClose
	self._upgradePanel = upgrade
	self._upgradeDetail = upgradeDetail
	self._upgradeButton = purchase

	local toast = frame(root, "Toast", Colors.PanelRaised, 0.02)
	toast.AnchorPoint = Vector2.new(0.5, 1)
	toast.Position = UDim2.new(0.5, 0, 1, -24)
	toast.Size = UDim2.fromOffset(560, 58)
	toast.Visible = false
	toast.ZIndex = 50
	corner(toast, 5)
	local toastStripe = frame(toast, "Stripe", Colors.Orange, 0)
	toastStripe.Size = UDim2.new(0, 6, 1, 0)
	toastStripe.ZIndex = 51
	local toastText = label(toast, "Text", "", 13, Colors.Paper, Fonts.Heading)
	toastText.Position = UDim2.fromOffset(18, 5)
	toastText.Size = UDim2.new(1, -28, 1, -10)
	toastText.ZIndex = 51
	self._toast = toast
	self._toastStripe = toastStripe
	self._toastText = toastText

	self:_applyLayout()
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() self:_applyLayout() end)
	task.defer(function() self:_applyLayout() end)
end

function RecoveryUIController:_layoutSourceButtons(narrow: boolean)
	local sourceCardHeight = if self._layout then self._layout.sourceCardHeight else 74
	for index, sourceButton in self._sourceButtons do
		if narrow then
			sourceButton.Position = UDim2.new((index - 1) / 3, 4, 0, 43)
			sourceButton.Size = UDim2.new(1 / 3, -8, 0, sourceCardHeight)
		else
			sourceButton.Position = UDim2.new(0, 12, 0, 49 + (index - 1) * 112)
			sourceButton.Size = UDim2.new(1, -24, 0, 98)
		end
		local refs = self._sourceCardRefs[sourceButton:GetAttribute("PoolId")]
		if refs then
			refs.segment.TextSize = if narrow then 10 else 9
			refs.segment.Position = UDim2.fromOffset(if narrow then 12 else 14, if narrow then 6 else 7)
			refs.name.TextSize = if narrow then 16 else 14
			refs.name.Position = UDim2.fromOffset(if narrow then 12 else 14, if narrow then 23 else 23)
			refs.name.TextWrapped = false
			refs.name.TextTruncate = Enum.TextTruncate.AtEnd
			refs.price.TextSize = if narrow then 14 else 13
			refs.price.Position = UDim2.fromOffset(if narrow then 12 else 14, if narrow then 50 else 49)
		end
	end
end

function RecoveryUIController:_applyLayout()
	local rootSize = self._root.AbsoluteSize
	local viewport = if rootSize.X >= 2 and rootSize.Y >= 2
		then rootSize
		else if Workspace.CurrentCamera then Workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
	local layout = RecoveryLayoutModel.compute(viewport.X, viewport.Y, self._terminalMode)
	self._layout = layout
	self._panel.Size = UDim2.fromOffset(layout.panelWidth, layout.panelHeight)
	local narrow = layout.compact
	local compactHudWidth = math.min(224, math.max(190, viewport.X * 0.3))
	local objectiveWidth = if narrow
		then math.min(430, math.max(210, viewport.X - compactHudWidth - 48))
		else math.min(430, math.max(210, viewport.X - 190))
	self._objectivePanel.Position = UDim2.fromOffset(16, InterfaceTokens.Layout.TopHudOffset)
	self._objectivePanel.Size = UDim2.fromOffset(objectiveWidth, 74)
	if narrow then
		self._hudPanel.AnchorPoint = Vector2.new(1, 0)
		self._hudPanel.Position = UDim2.new(1, -16, 0, InterfaceTokens.Layout.TopHudOffset)
		self._hudPanel.Size = UDim2.fromOffset(compactHudWidth, 66)
	else
		self._hudPanel.AnchorPoint = Vector2.new(0.5, 0)
		self._hudPanel.Position = UDim2.new(0.5, 0, 0, InterfaceTokens.Layout.TopHudOffset)
		self._hudPanel.Size = UDim2.fromOffset(350, 66)
	end

	self._header.Size = UDim2.new(1, -4, 0, layout.headerHeight)
	self._body.Position = UDim2.fromOffset(if narrow then 8 else 14, layout.bodyTop)
	self._body.Size = UDim2.new(1, if narrow then -16 else -28, 0, layout.bodyHeight)
	self._commitBar.Visible = layout.commitBarHeight > 0
	self._commitBar.Size = UDim2.new(1, -4, 0, layout.commitBarHeight)
	self._headerTitle.Text = if narrow and self._terminalMode == "Reveal" then "INCOMING WRECK" else "CRANE RECOVERY TERMINAL"
	if narrow then
		self._headerTitle.Position = UDim2.fromOffset(18, 4)
		self._headerTitle.Size = UDim2.new(1, -160, 0, 27)
		self._headerTitle.TextSize = 18
		self._headerTitle.TextWrapped = false
		self._headerTitle.TextTruncate = Enum.TextTruncate.AtEnd
		self._headerStatus.Position = UDim2.fromOffset(18, 30)
		self._headerStatus.Size = UDim2.new(1, -160, 0, 20)
		self._headerStatus.TextSize = 10
		self._headerHint.Visible = not UserInputService.TouchEnabled
		self._headerHint.Position = UDim2.new(1, -78, 0.5, 0)
		self._headerHint.Size = UDim2.fromOffset(96, 24)
		self._closeButton.Position = UDim2.new(1, -8, 0.5, 0)
		self._closeButton.Size = UDim2.fromOffset(62, 44)
		self._body.CanvasSize = UDim2.new()
		self._body.CanvasPosition = Vector2.new(0, 0)
		self._sourceColumn.Visible = self._terminalMode == "Choice"
		self._reelColumn.Visible = self._terminalMode == "Reveal"
		self._detailColumn.Visible = false
		self._sourceColumn.Position = UDim2.fromOffset(0, 0)
		self._sourceColumn.Size = UDim2.fromScale(1, 1)
		self._sourceHeading.Position = UDim2.fromOffset(12, 7)
		self._sourceHeading.Size = UDim2.new(1, -24, 0, 28)
		self._sourceHeading.TextSize = 11
		self._reelColumn.Position = UDim2.fromOffset(0, 0)
		self._reelColumn.Size = UDim2.fromScale(1, 1)
		self._reelHeading.Position = UDim2.fromOffset(12, 6)
		self._reelHeading.Size = UDim2.new(1, -154, 0, 30)
		self._reelHeading.TextSize = 11
		self._reelViewport.Position = UDim2.fromOffset(10, 38)
		self._reelViewport.Size = UDim2.new(1, -20, 1, -84)
		self._reelStatus.Position = UDim2.new(0, 10, 1, -43)
		self._reelStatus.Size = UDim2.new(1, -20, 0, 35)
		self._reelStatus.TextSize = 11
		self._reelStatus.ZIndex = 10
		self._skipButton.AnchorPoint = Vector2.new(1, 0)
		self._skipButton.Position = UDim2.new(1, -8, 0, 4)
		self._skipButton.Size = UDim2.fromOffset(132, InterfaceTokens.Layout.MinimumTapTarget)
		self._skipButton.TextSize = 12
		self._detailColumn.Position = UDim2.fromOffset(0, 0)
		self._detailColumn.Size = UDim2.fromScale(1, 1)
		self._detailOdds.Position = UDim2.fromOffset(14, 145)
		self._detailOdds.Size = UDim2.new(0.5, -18, 0, 108)
		self._detailRisks.Position = UDim2.new(0.5, 5, 0, 145)
		self._detailRisks.Size = UDim2.new(0.5, -19, 0, 88)
		self._detailGuarantee.Position = UDim2.new(0.5, 5, 0, 239)
		self._detailGuarantee.Size = UDim2.new(0.5, -19, 0, 64)
		self._bottomInfo.Position = UDim2.fromOffset(14, 8)
		self._bottomInfo.Size = UDim2.new(0.52, -20, 0, 22)
		self._bottomInfo.TextSize = 11
		self._cost.Position = UDim2.fromOffset(14, 31)
		self._cost.Size = UDim2.new(0.52, -20, 1, -37)
		self._cost.TextSize = 11
		self._activate.Position = UDim2.new(1, -12, 0.5, 0)
		self._activate.Size = UDim2.new(0.46, 0, 0, math.max(56, layout.commitBarHeight - 18))
		self._activate.TextSize = 16
	else
		self._headerTitle.Position = UDim2.fromOffset(26, 8)
		self._headerTitle.Size = UDim2.new(1, -250, 0, 31)
		self._headerTitle.TextSize = 23
		self._headerStatus.Position = UDim2.fromOffset(26, 42)
		self._headerStatus.Size = UDim2.new(1, -250, 0, 22)
		self._headerStatus.TextSize = 12
		self._headerHint.Visible = true
		self._headerHint.Position = UDim2.new(1, -92, 0.5, 0)
		self._headerHint.Size = UDim2.fromOffset(150, 30)
		self._closeButton.Position = UDim2.new(1, -10, 0.5, 0)
		self._closeButton.Size = UDim2.fromOffset(70, 48)
		self._body.CanvasSize = UDim2.new()
		self._sourceColumn.Visible = true
		self._reelColumn.Visible = true
		self._detailColumn.Visible = true
		self._sourceColumn.Position = UDim2.fromScale(0, 0)
		self._sourceColumn.Size = UDim2.new(0.25, 0, 1, 0)
		self._reelColumn.Position = UDim2.new(0.26, 0, 0, 0)
		self._reelColumn.Size = UDim2.new(0.43, 0, 1, 0)
		self._reelViewport.Position = UDim2.fromOffset(14, 44)
		self._reelViewport.Size = UDim2.new(1, -28, 1, -140)
		self._reelStatus.Position = UDim2.new(0, 14, 1, -88)
		self._reelStatus.Size = UDim2.new(1, -28, 0, 40)
		self._reelStatus.TextSize = 12
		self._reelStatus.ZIndex = 1
		self._skipButton.AnchorPoint = Vector2.new(0.5, 1)
		self._skipButton.Position = UDim2.new(0.5, 0, 1, -11)
		self._skipButton.Size = UDim2.fromOffset(184, 48)
		self._skipButton.TextSize = 16
		self._detailColumn.Position = UDim2.new(0.7, 0, 0, 0)
		self._detailColumn.Size = UDim2.new(0.3, 0, 1, 0)
		self._detailOdds.Position = UDim2.fromOffset(14, 162)
		self._detailOdds.Size = UDim2.new(1, -28, 0, 116)
		self._detailRisks.Position = UDim2.fromOffset(14, 286)
		self._detailRisks.Size = UDim2.new(1, -28, 0, 76)
		self._detailGuarantee.Position = UDim2.fromOffset(14, 370)
		self._detailGuarantee.Size = UDim2.new(1, -28, 0, 86)
		self._bottomInfo.Position = UDim2.fromOffset(20, 16)
		self._bottomInfo.Size = UDim2.new(0.54, -24, 0, 28)
		self._bottomInfo.TextSize = 13
		self._cost.Position = UDim2.fromOffset(20, 49)
		self._cost.Size = UDim2.new(0.54, -24, 0, 34)
		self._cost.TextSize = 12
		self._activate.Position = UDim2.new(1, -18, 0.5, 0)
		self._activate.Size = UDim2.new(0.42, 0, 0, 68)
		self._activate.TextSize = 17
	end
	self._compact = narrow
	self:_layoutSourceButtons(narrow)

	self._disposition.Size = UDim2.fromOffset(layout.dispositionWidth, layout.dispositionHeight)
	self._disposition.Position = UDim2.fromScale(0.5, 0.5)
	self._dispositionViewport.Visible = layout.dispositionPreviewVisible
	local dispositionTop = if narrow then 54 else 58
	if layout.dispositionPreviewVisible then
		self._dispositionViewport.Position = UDim2.fromOffset(18, dispositionTop)
		self._dispositionViewport.Size = UDim2.fromOffset(layout.dispositionPreviewWidth, layout.dispositionContentHeight)
		self._dispositionSummary.Position = UDim2.fromOffset(layout.dispositionPreviewWidth + 32, dispositionTop)
		self._dispositionSummary.Size = UDim2.new(1, -(layout.dispositionPreviewWidth + 50), 0, layout.dispositionContentHeight)
	else
		self._dispositionSummary.Position = UDim2.fromOffset(18, dispositionTop)
		self._dispositionSummary.Size = UDim2.new(1, -36, 0, layout.dispositionContentHeight)
	end
	if narrow then
		self._dispositionTitle.Position = UDim2.fromOffset(18, 9)
		self._dispositionTitle.Size = UDim2.new(1, -36, 0, 27)
		self._dispositionTitle.TextSize = 18
		self._dispositionKicker.Position = UDim2.fromOffset(18, 32)
		self._dispositionKicker.Size = UDim2.new(1, -36, 0, 17)
		self._dispositionKicker.TextSize = 9
		self._dispositionName.Position = UDim2.fromOffset(14, 7)
		self._dispositionName.Size = UDim2.new(1, -28, 0, 25)
		self._dispositionName.TextSize = 18
		self._dispositionMeta.Position = UDim2.fromOffset(14, 31)
		self._dispositionMeta.Size = UDim2.new(1, -28, 0, 27)
		self._dispositionMeta.TextSize = 10
		local split = 0.52
		local estimateCaption = self._dispositionSummary.EstimateCaption :: TextLabel
		local offerCaption = self._dispositionSummary.OfferCaption :: TextLabel
		estimateCaption.Position = UDim2.fromOffset(14, 62)
		estimateCaption.Size = UDim2.new(split, -20, 0, 16)
		estimateCaption.TextSize = 9
		self._dispositionEstimate.Position = UDim2.fromOffset(14, 77)
		self._dispositionEstimate.Size = UDim2.new(split, -20, 0, 27)
		self._dispositionEstimate.TextSize = 17
		offerCaption.Position = UDim2.new(split, 0, 0, 62)
		offerCaption.Size = UDim2.new(1 - split, -14, 0, 16)
		offerCaption.TextSize = 9
		self._dispositionOffer.Position = UDim2.new(split, 0, 0, 77)
		self._dispositionOffer.Size = UDim2.new(1 - split, -14, 0, 27)
		self._dispositionOffer.TextSize = 17
		self._dispositionStorage.Position = UDim2.fromOffset(14, 110)
		self._dispositionStorage.Size = UDim2.new(1, -28, 0, 24)
		self._dispositionStorage.TextSize = 10
	else
		self._dispositionTitle.Position = UDim2.fromOffset(18, 13)
		self._dispositionTitle.Size = UDim2.new(1, -36, 0, 34)
		self._dispositionTitle.TextSize = 21
		self._dispositionKicker.Position = UDim2.fromOffset(18, 38)
		self._dispositionKicker.Size = UDim2.new(1, -36, 0, 18)
		self._dispositionKicker.TextSize = 10
		self._dispositionName.Position = UDim2.fromOffset(16, 10)
		self._dispositionName.Size = UDim2.new(1, -32, 0, 32)
		self._dispositionName.TextSize = 22
		self._dispositionMeta.Position = UDim2.fromOffset(16, 40)
		self._dispositionMeta.Size = UDim2.new(1, -32, 0, 34)
		self._dispositionMeta.TextSize = 11
		local estimateCaption = self._dispositionSummary.EstimateCaption :: TextLabel
		local offerCaption = self._dispositionSummary.OfferCaption :: TextLabel
		estimateCaption.Position = UDim2.fromOffset(16, 82)
		estimateCaption.Size = UDim2.new(1, -32, 0, 18)
		estimateCaption.TextSize = 10
		self._dispositionEstimate.Position = UDim2.fromOffset(16, 99)
		self._dispositionEstimate.Size = UDim2.new(1, -32, 0, 32)
		self._dispositionEstimate.TextSize = 21
		offerCaption.Position = UDim2.fromOffset(16, 139)
		offerCaption.Size = UDim2.new(1, -32, 0, 18)
		offerCaption.TextSize = 10
		self._dispositionOffer.Position = UDim2.fromOffset(16, 156)
		self._dispositionOffer.Size = UDim2.new(1, -32, 0, 30)
		self._dispositionOffer.TextSize = 18
		self._dispositionStorage.Position = UDim2.fromOffset(16, 199)
		self._dispositionStorage.Size = UDim2.new(1, -32, 0, 28)
		self._dispositionStorage.TextSize = 11
	end
	self._storeButton.Position = UDim2.new(0, 18, 1, -(layout.dispositionButtonHeight + 12))
	self._storeButton.Size = UDim2.new(0.5, -27, 0, layout.dispositionButtonHeight)
	self._quickSellButton.Position = UDim2.new(1, -18, 1, -(layout.dispositionButtonHeight + 12))
	self._quickSellButton.Size = UDim2.new(0.5, -27, 0, layout.dispositionButtonHeight)
	self._storeButton.TextSize = if narrow then 15 else 16
	self._quickSellButton.TextSize = if narrow then 15 else 16
	self._upgradePanel.Size = UDim2.fromOffset(math.min(560, viewport.X - 20), math.min(290, viewport.Y - 20))
	self._toast.Size = UDim2.fromOffset(math.min(600, viewport.X - 24), 64)
	self._toast.Position = UDim2.new(0.5, 0, 1, if narrow then -18 else -24)
end

function RecoveryUIController:_buildSources(sources: {any})
	for _, sourceButton in self._sourceButtons do sourceButton:Destroy() end
	self._sourceButtons = {}
	self._sourceById = {}
	self._sourceCardRefs = {}
	for index, source in sources do
		self._sourceById[source.poolId] = source
		local model = RecoveryInterfaceModel.source(source, self._state, self._recoveryActive)
		local sourceButton = button(self._sourceColumn, "Source_" .. source.poolId, "", Colors.PanelRaised)
		sourceButton:SetAttribute("PoolId", source.poolId)
		local accent = frame(sourceButton, "Accent", toneColor(model.tone), 0)
		accent.Size = UDim2.new(0, 5, 1, 0)
		local segment = label(sourceButton, "Segment", model.segment, 9, toneColor(model.tone), Fonts.Technical)
		segment.Position = UDim2.fromOffset(14, 7)
		segment.Size = UDim2.new(1, -24, 0, 16)
		local sourceName = label(sourceButton, "SourceName", model.shortName, 14, Colors.Paper, Fonts.Heading)
		sourceName.Position = UDim2.fromOffset(14, 23)
		sourceName.Size = UDim2.new(1, -24, 0, 25)
		local price = label(sourceButton, "Price", model.priceText, 13, Colors.Muted, Fonts.Technical)
		price.Position = UDim2.fromOffset(14, 49)
		price.Size = UDim2.new(1, -24, 0, 22)
		sourceButton.Activated:Connect(function()
			if usesFocusSelection() then GuiService.SelectedObject = sourceButton end
			self:selectSource(source.poolId, true)
		end)
		table.insert(self._sourceButtons, sourceButton)
		self._sourceCardRefs[source.poolId] = {
			accent = accent,
			segment = segment,
			name = sourceName,
			price = price,
		}
	end
	self:_applyLayout()
	self:selectSource(self._selectedPoolId, false)
end

function RecoveryUIController:selectSource(poolId: string, notify: boolean)
	local source = self._sourceById[poolId]
	if source == nil then return end
	local model = RecoveryInterfaceModel.source(source, self._state, self._recoveryActive)
	self._selectedPoolId = poolId
	for _, sourceButton in self._sourceButtons do
		local selected = sourceButton:GetAttribute("PoolId") == poolId
		sourceButton:SetAttribute("SelectedSource", selected)
		sourceButton.BackgroundColor3 = if selected then Color3.fromRGB(65, 49, 40) else Colors.PanelRaised
		local border = sourceButton:FindFirstChildOfClass("UIStroke")
		if border then
			border.Color = if selected then Colors.Focus else Colors.Steel
			border.Thickness = if selected then 2 else 1
			border.Transparency = if selected then 0.04 else 0.42
		end
		local refs = self._sourceCardRefs[sourceButton:GetAttribute("PoolId")]
		if refs then
			refs.name.TextColor3 = if selected then Colors.White else Colors.Paper
			refs.price.TextColor3 = if selected then Colors.OrangeBright else Colors.Muted
		end
	end
	self._detailName.Text = model.displayName
	self._detailCharacter.Text = model.detail
	self._detailOdds.Text = string.format(
		"CHANCE PROFILE\nUPGRADED TRIM     %.1f%%\nRARE+ TRIM        %.1f%%\nRARE PART / SLOT  %.1f%%",
		model.upgradedChance,
		model.rareChance,
		model.rarePartChance
	)
	self._detailRisks.Text = string.format(
		"CONDITION RISK\nSEVERE DAMAGE  %.1f%%\nMISSING PARTS  %.1f%%",
		model.severeDamageChance,
		model.missingPartChance
	)
	self._detailGuarantee.Text = "SUPPLIER PROTECTION\n" .. model.guaranteeText
	self._cost.Text = if self._compact
		then string.format("%s  ·  RARE+ %.1f%%  ·  SEVERE %.1f%%", model.character, model.rareChance, model.severeDamageChance)
		else model.character
	self._activate.Active = model.available
	self._activate.Text = model.actionLabel
	self._activate.BackgroundColor3 = if model.available then Colors.Orange else Colors.SteelDark
	self._activate.TextColor3 = if model.available then Colors.White else Colors.Muted
	local activateBorder = self._activate:FindFirstChildOfClass("UIStroke")
	if activateBorder then
		activateBorder.Color = if model.available then Colors.Steel else Colors.SteelDark
		activateBorder.Transparency = if model.available then 0.42 else 0.65
	end
	if notify and self._callbacks.onSelect then self._callbacks.onSelect(poolId) end
end

function RecoveryUIController:setState(state: any)
	self._state = state
	self._recoveryActive = state.presentation.stage ~= "Idle" and state.presentation.stage ~= "AwaitingDisposition"
	local hud = RecoveryInterfaceModel.hud(state)
	self._hudCash.Text = hud.cashText
	self._hudStorage.Text = hud.storageText
	self._hudStorage.TextColor3 = if hud.storageAvailable then Colors.Paper else Colors.Warning
	self._bottomInfo.Text = string.format("CASH %s  ·  PROJECT BAYS %s", hud.cashText, hud.storageText)
	self._objective.Text = hud.objective
	if #self._sourceButtons == 0 then self:_buildSources(state.sources) else
		for _, source in state.sources do self._sourceById[source.poolId] = source end
		self:selectSource(self._selectedPoolId, false)
	end
end

function RecoveryUIController:openTerminal(state: any)
	self._terminalMode = if state.presentation.stage == "Idle" then "Choice" else "Reveal"
	self:_applyLayout()
	self:setState(state)
	self._modal.Visible = true
	self._objectivePanel.Visible = false
	self._hudPanel.Visible = false
	self._disposition.Visible = false
	self._upgradePanel.Visible = false
	self._headerStatus.Text = if state.presentation.stage == "Idle" then "SERVER LINK // READY" else "SERVER LINK // " .. string.upper(state.presentation.stage)
	if state.presentation.stage == "Idle" then
		self._reelGeneration += 1
		self._skipButton.Visible = false
		for _, item in self._reelTrack:GetChildren() do item:Destroy() end
		self._reelTrack.Position = UDim2.fromOffset(0, 8)
		self._idlePreview.Visible = true
		self._reelStatus.Text = "CHOOSE A SUPPLIER. THE SERVER DECIDES THE WRECK."
		self._reelStatus.TextColor3 = Colors.Muted
	end
	self._body.CanvasPosition = Vector2.new(0, 0)
	local selectedButton = nil
	for _, sourceButton in self._sourceButtons do
		if sourceButton:GetAttribute("PoolId") == self._selectedPoolId then
			selectedButton = sourceButton
			break
		end
	end
	GuiService.SelectedObject = if usesFocusSelection() then selectedButton or self._sourceButtons[1] else nil
end

function RecoveryUIController:setBusy(busy: boolean)
	self._recoveryActive = busy
	self:selectSource(self._selectedPoolId, false)
	if busy then
		self._activate.Text = "SERVER COMMITTING..."
		self._activate.Active = false
		self._activate.BackgroundColor3 = Colors.SteelDark
		self._activate.TextColor3 = Colors.Muted
	end
end

function RecoveryUIController:_createReelCards(target: any)
	for _, item in self._reelTrack:GetChildren() do item:Destroy() end
	self._idlePreview.Visible = false
	local candidates = {}
	for index = 1, 11 do
		local family = PhaseThreeConfig.VisualFamilies[((index * 3) % #PhaseThreeConfig.VisualFamilies) + 1]
		table.insert(candidates, family)
	end
	table.insert(candidates, target)
	local cardWidth = 178
	local footerHeight = if self._compact then 38 else 60
	self._reelTrack.Size = UDim2.new(0, #candidates * cardWidth, 1, -16)
	for index, family in candidates do
		local card = frame(self._reelTrack, "CandidateCard", Colors.PanelRaised, 0)
		card.Position = UDim2.fromOffset((index - 1) * cardWidth + 5, 0)
		card.Size = UDim2.new(0, 168, 1, 0)
		card.ZIndex = 7
		corner(card, InterfaceTokens.Radii.Medium)
		stroke(card, if index == #candidates then Colors.Orange else Colors.SteelDark, if index == #candidates then 2 else 1, 0.15)
		local preview = Instance.new("ViewportFrame")
		preview.Name = "VehiclePreview"
		preview.Position = UDim2.fromOffset(6, 6)
		preview.Size = UDim2.new(1, -12, 1, -footerHeight)
		preview.BorderSizePixel = 0
		preview.ZIndex = 8
		preview.Parent = card
		VehicleViewportRenderer.render(preview, family, nil, { showStage = false })
		corner(preview, InterfaceTokens.Radii.Small)
		local name = label(card, "Name", string.upper(family.displayName), 11, Colors.Paper, Fonts.Heading)
		name.Position = UDim2.new(0, 8, 1, if self._compact then -35 else -52)
		name.Size = UDim2.new(1, -16, 0, 20)
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.TextSize = if self._compact then 10 else 11
		name.ZIndex = 8
		local prototype = label(card, "Prototype", "PROTOTYPE VISUAL FAMILY", 8, Colors.Muted, Fonts.Technical)
		prototype.Position = UDim2.new(0, 5, 1, -28)
		prototype.Size = UDim2.new(1, -10, 0, 18)
		prototype.TextXAlignment = Enum.TextXAlignment.Center
		prototype.Visible = not self._compact
		prototype.ZIndex = 8
	end
	return #candidates, cardWidth
end

function RecoveryUIController:startReel(commit: any, duration: number, reducedMotion: boolean)
	self._recoveryActive = true
	self._terminalMode = "Reveal"
	self:_applyLayout()
	GuiService.SelectedObject = nil
	self._reelGeneration += 1
	local generation = self._reelGeneration
	self._headerStatus.Text = "SERVER COMMITTED // REVEAL IN PROGRESS"
	self._reelStatus.Text = "RESULT COMMITTED. PRESENTATION CANNOT REROLL IT."
	self._reelStatus.TextColor3 = Colors.Technical
	local count, cardWidth = self:_createReelCards(commit.visualFamily)
	self._reelTrack.Position = UDim2.fromOffset(0, 8)
	local viewportWidth = math.max(280, self._reelViewport.AbsoluteSize.X)
	local targetX = -((count - 1) * cardWidth) + viewportWidth / 2 - 84
	local tweenDuration = if reducedMotion then 0.18 else math.max(1.4, duration - 0.15)
	local tween = TweenService:Create(self._reelTrack, TweenInfo.new(tweenDuration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(targetX, 8),
	})
	tween:Play()
	if not reducedMotion then
		task.spawn(function()
			for index = 1, 14 do
				if generation ~= self._reelGeneration then return end
				task.wait((duration / 20) * (0.55 + index / 18))
				self._audio:play(if index > 11 then "reel_slowdown" else "reel_tick", 0.9 + index * 0.012)
			end
		end)
		task.delay(PhaseThreeConfig.Presentation.MinimumSkipSeconds, function()
			if generation == self._reelGeneration and self._recoveryActive then self._skipButton.Visible = true end
		end)
	end
end

function RecoveryUIController:lockResult(commit: any)
	self._skipButton.Visible = false
	self._reelStatus.Text = string.format(
		"RESULT LOCKED // %s // %s\nPROTOTYPE VISUAL // %s\n%s · %s",
		string.upper(commit.vehicleDisplayName),
		string.upper(commit.rarityTier),
		string.upper(commit.visualFamily.displayName),
		humanize(commit.trimDefinitionId),
		string.upper(commit.conditionBandId)
	)
	self._reelStatus.TextColor3 = InterfaceTokens.RarityColors[commit.rarityTier] or Colors.Paper
	self._headerStatus.Text = "RESULT LOCKED // CRANE DISPATCHED"
end

function RecoveryUIController:setStage(titleValue: string, detail: string)
	self._headerStatus.Text = titleValue
	self._reelStatus.Text = detail
	self._reelStatus.TextColor3 = Colors.Paper
end

function RecoveryUIController:openDisposition(state: any)
	self._recoveryActive = false
	self:setState(state)
	local intake = state.intake
	if intake == nil then return end
	self._modal.Visible = false
	self._objectivePanel.Visible = true
	self._hudPanel.Visible = true
	self._upgradePanel.Visible = false
	self._disposition.Visible = true
	local model = RecoveryInterfaceModel.intake(state)
	if model == nil then return end
	VehicleViewportRenderer.render(self._dispositionViewport, intake.visualFamily, intake.conditionBandId, { showStage = true })
	local rarityColor = InterfaceTokens.RarityColors[intake.rarityTier] or Colors.Line
	self._dispositionAccent.BackgroundColor3 = rarityColor
	self._dispositionViewportStroke.Color = rarityColor
	self._dispositionViewportStroke.Thickness = 2
	self._dispositionViewportStroke.Transparency = 0.08
	self._dispositionTitle.Text = "WRECK DELIVERED  ·  " .. model.rarity
	self._dispositionName.Text = model.vehicleName
	self._dispositionMeta.Text = string.format("%s  ·  %s\n%s  ·  %s", model.rarity, model.condition, model.visualFamily, model.trim)
	self._dispositionMeta.TextColor3 = rarityColor
	self._dispositionEstimate.Text = model.estimatedRange
	self._dispositionOffer.Text = model.quickSell
	self._dispositionStorage.Text = "PROJECT BAYS  " .. model.storageText
	self._dispositionStorage.TextColor3 = if model.hasCapacity then Colors.TechnicalBright else Colors.Warning
	self._storeButton.Active = model.hasCapacity
	self._storeButton.Text = if model.hasCapacity then "KEEP AS PROJECT" else "PROJECT STORAGE FULL"
	self._storeButton.BackgroundColor3 = if model.hasCapacity then Colors.Positive else Colors.SteelDark
	self._storeButton.TextColor3 = if model.hasCapacity then Colors.White else Colors.Muted
	self._quickSellButton.Text = "SELL FOR " .. model.quickSell
	GuiService.SelectedObject = if usesFocusSelection()
		then if model.hasCapacity then self._storeButton else self._quickSellButton
		else nil
end

function RecoveryUIController:closeDisposition()
	self._disposition.Visible = false
	GuiService.SelectedObject = nil
end

function RecoveryUIController:openUpgrade(state: any)
	self:setState(state)
	self._modal.Visible = false
	self._objectivePanel.Visible = true
	self._hudPanel.Visible = true
	self._disposition.Visible = false
	self._upgradePanel.Visible = true
	self._upgradeDetail.Text = string.format(
		"Add one covered exterior project position. The concrete pad, shelter, lights, fence line, and storage capacity change physically.\n\nCONTRACT  %s  //  CASH  %s",
		money(state.upgrade.cost),
		money(state.cash)
	)
	local available = not state.upgrade.owned and state.cash >= state.upgrade.cost
	self._upgradeButton.Active = available
	self._upgradeButton.Text = if state.upgrade.owned then "EXPANSION COMPLETE" elseif state.cash < state.upgrade.cost then "INSUFFICIENT CASH" else "AUTHORIZE CONTRACT"
	self._upgradeButton.BackgroundColor3 = if available then Colors.Technical else Colors.SteelDark
	GuiService.SelectedObject = if usesFocusSelection()
		then if available then self._upgradeButton else self._upgradeClose
		else nil
end

function RecoveryUIController:closeUpgrade()
	self._upgradePanel.Visible = false
	GuiService.SelectedObject = nil
end

function RecoveryUIController:showToast(textValue: string, tone: string?)
	local colors = { positive = Colors.Positive, negative = Colors.Negative, technical = Colors.Technical, orange = Colors.Orange }
	self._toastStripe.BackgroundColor3 = colors[tone or "orange"] or Colors.Orange
	self._toastText.Text = textValue
	self._toast.Visible = true
	self._toast.Position = UDim2.new(0.5, 0, 1, 16)
	local targetOffset = if self._modal.Visible then -132 else -92
	TweenService:Create(self._toast, TweenInfo.new(0.2, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 1, targetOffset),
	}):Play()
	local marker = textValue
	task.delay(4.6, function()
		if self._toastText.Text == marker then self._toast.Visible = false end
	end)
end

function RecoveryUIController:isTerminalOpen(): boolean
	return self._modal.Visible
end

function RecoveryUIController:closeTerminal()
	if not self._modal.Visible then return end
	self._modal.Visible = false
	self._objectivePanel.Visible = true
	self._hudPanel.Visible = true
	GuiService.SelectedObject = nil
	if self._callbacks.onClose then self._callbacks.onClose(self._recoveryActive) end
end

return RecoveryUIController
