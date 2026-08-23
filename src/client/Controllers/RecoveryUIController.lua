--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InterfaceTokens = require(Shared.Config.InterfaceTokens)
local PhaseThreeConfig = require(Shared.Config.PhaseThreeConfig)

local Colors = InterfaceTokens.Colors
local Fonts = InterfaceTokens.Fonts

local RecoveryUIController = {}
RecoveryUIController.__index = RecoveryUIController

local function comma(value: number): string
	local text = tostring(math.floor(value + 0.5))
	repeat
		local replaced
		text, replaced = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
	until replaced == 0
	return text
end

local function money(value: number): string
	return "$" .. comma(value)
end

local function humanize(value: string): string
	local text = string.gsub(value, "_", " ")
	text = string.gsub(text, "ironclad mule ", "")
	text = string.gsub(text, " trim$", "")
	return string.upper(text)
end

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
	stroke(item, Colors.Steel, 1, 0.42)
	item.SelectionGained:Connect(function()
		if item.Active then item.BackgroundColor3 = Colors.Orange end
	end)
	item.SelectionLost:Connect(function()
		if item:GetAttribute("SelectedSource") ~= true and item.Active then item.BackgroundColor3 = color end
	end)
	item.MouseEnter:Connect(function()
		if item.Active then item.BackgroundColor3 = Colors.Orange end
	end)
	item.MouseLeave:Connect(function()
		if item:GetAttribute("SelectedSource") ~= true and item.Active then item.BackgroundColor3 = color end
	end)
	return item
end

local function separator(parent: Instance, position: UDim2, size: UDim2)
	local item = frame(parent, "Separator", Colors.SteelDark, 0.25)
	item.Position = position
	item.Size = size
end

local function createSilhouette(parent: Instance, bodyStyle: string, accent: Color3)
	local holder = frame(parent, "VehicleSilhouette", Colors.Black, 1)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.46)
	holder.Size = UDim2.fromOffset(118, 52)
	local lower = frame(holder, "Lower", accent, 0.04)
	lower.Position = UDim2.fromOffset(7, 23)
	lower.Size = UDim2.fromOffset(104, 19)
	corner(lower, 2)
	local cabin = frame(holder, "Cabin", accent, 0.04)
	if bodyStyle == "compact_hatch" then
		cabin.Position = UDim2.fromOffset(38, 5)
		cabin.Size = UDim2.fromOffset(61, 22)
	elseif bodyStyle == "sedan" then
		cabin.Position = UDim2.fromOffset(39, 6)
		cabin.Size = UDim2.fromOffset(52, 21)
	elseif bodyStyle == "muscle_coupe" then
		cabin.Position = UDim2.fromOffset(53, 8)
		cabin.Size = UDim2.fromOffset(39, 19)
	elseif bodyStyle == "pickup" then
		cabin.Position = UDim2.fromOffset(30, 5)
		cabin.Size = UDim2.fromOffset(38, 22)
	else
		cabin.Position = UDim2.fromOffset(48, 11)
		cabin.Size = UDim2.fromOffset(42, 16)
	end
	corner(cabin, 3)
	for _, x in { 24, 88 } do
		local wheel = frame(holder, "Wheel", Colors.Black, 0)
		wheel.Position = UDim2.fromOffset(x, 34)
		wheel.Size = UDim2.fromOffset(18, 18)
		corner(wheel, 9)
		stroke(wheel, Colors.Steel, 2, 0.1)
	end
end

function RecoveryUIController.new(audioController: any)
	local self = setmetatable({}, RecoveryUIController)
	self._audio = audioController
	self._callbacks = {}
	self._state = nil
	self._selectedPoolId = "municipal_tow_load"
	self._sourceButtons = {}
	self._sourceById = {}
	self._reelGeneration = 0
	self._recoveryActive = false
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
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 40
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	self._gui = gui

	local objective = frame(gui, "Objective", Colors.Panel, 0.08)
	objective.Position = UDim2.fromOffset(16, 16)
	objective.Size = UDim2.fromOffset(390, 62)
	corner(objective, 5)
	stroke(objective, Colors.SteelDark, 1, 0.2)
	local objectiveStripe = frame(objective, "Stripe", Colors.Orange, 0)
	objectiveStripe.Size = UDim2.new(0, 6, 1, 0)
	local objectiveEyebrow = label(objective, "Eyebrow", "YARD ORDER // 01", 10, Colors.Orange, Fonts.Technical)
	objectiveEyebrow.Position = UDim2.fromOffset(18, 7)
	objectiveEyebrow.Size = UDim2.new(1, -28, 0, 16)
	local objectiveText = label(objective, "Text", "Approach the crane recovery terminal.", 14, Colors.Paper, Fonts.Heading)
	objectiveText.Position = UDim2.fromOffset(18, 24)
	objectiveText.Size = UDim2.new(1, -28, 0, 30)
	self._objective = objectiveText

	local hud = frame(gui, "YardStatus", Colors.Panel, 0.08)
	hud.AnchorPoint = Vector2.new(1, 0)
	hud.Position = UDim2.new(1, -16, 0, 16)
	hud.Size = UDim2.fromOffset(310, 62)
	corner(hud, 5)
	stroke(hud, Colors.SteelDark, 1, 0.2)
	local cash = label(hud, "Cash", "CASH  $0", 16, Colors.Paper, Fonts.Technical)
	cash.Position = UDim2.fromOffset(14, 7)
	cash.Size = UDim2.new(1, -28, 0, 24)
	local storage = label(hud, "Storage", "STORAGE  0 / 1", 12, Colors.Muted, Fonts.Technical)
	storage.Position = UDim2.fromOffset(14, 32)
	storage.Size = UDim2.new(1, -28, 0, 22)
	self._hudCash = cash
	self._hudStorage = storage

	local modal = frame(gui, "TerminalModal", Colors.Black, 0.28)
	modal.Size = UDim2.fromScale(1, 1)
	modal.Visible = false
	self._modal = modal
	local panel = frame(modal, "IndustrialTerminalPanel", Colors.Canvas, 0.02)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(1120, 680)
	corner(panel, 7)
	stroke(panel, Colors.Steel, 2, 0.18)
	self._panel = panel

	local header = frame(panel, "Header", Colors.PanelRaised, 0)
	header.Position = UDim2.fromOffset(2, 2)
	header.Size = UDim2.new(1, -4, 0, 66)
	local headerStripe = frame(header, "Stripe", Colors.Orange, 0)
	headerStripe.Size = UDim2.new(0, 8, 1, 0)
	local title = label(header, "Title", "JUNKYARD CRANE RECOVERY NETWORK", 20, Colors.Paper, Fonts.Heading)
	title.Position = UDim2.fromOffset(24, 7)
	title.Size = UDim2.new(1, -94, 0, 28)
	local headerStatus = label(header, "Status", "SERVER LINK // READY", 11, Colors.Technical, Fonts.Technical)
	headerStatus.Position = UDim2.fromOffset(24, 36)
	headerStatus.Size = UDim2.new(1, -94, 0, 20)
	self._headerStatus = headerStatus
	local close = button(header, "Close", "CLOSE", Colors.SteelDark)
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -10, 0.5, 0)
	close.Size = UDim2.fromOffset(64, 42)
	close.TextSize = 11
	close.Activated:Connect(function()
		self._modal.Visible = false
		if self._callbacks.onClose then self._callbacks.onClose(self._recoveryActive) end
	end)

	local body = Instance.new("ScrollingFrame")
	body.Name = "TerminalBody"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(12, 78)
	body.Size = UDim2.new(1, -24, 1, -184)
	body.CanvasSize = UDim2.new()
	body.ScrollBarThickness = 5
	body.ScrollBarImageColor3 = Colors.Steel
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.Parent = panel
	self._body = body

	local sourceColumn = frame(body, "SourceColumn", Colors.Panel, 0)
	corner(sourceColumn, 4)
	stroke(sourceColumn, Colors.SteelDark, 1, 0.18)
	local sourceHeading = label(sourceColumn, "Heading", "RECOVERY SOURCE", 12, Colors.Orange, Fonts.Technical)
	sourceHeading.Position = UDim2.fromOffset(12, 8)
	sourceHeading.Size = UDim2.new(1, -24, 0, 24)
	separator(sourceColumn, UDim2.fromOffset(12, 36), UDim2.new(1, -24, 0, 1))
	self._sourceColumn = sourceColumn

	local reelColumn = frame(body, "ReelColumn", Colors.Panel, 0)
	corner(reelColumn, 4)
	stroke(reelColumn, Colors.SteelDark, 1, 0.18)
	local reelHeading = label(reelColumn, "Heading", "PRESENTATION REEL // COSMETIC CANDIDATES", 11, Colors.Technical, Fonts.Technical)
	reelHeading.Position = UDim2.fromOffset(12, 8)
	reelHeading.Size = UDim2.new(1, -24, 0, 24)
	local reelViewport = frame(reelColumn, "Viewport", Colors.Black, 0.06)
	reelViewport.ClipsDescendants = true
	reelViewport.Position = UDim2.fromOffset(12, 42)
	reelViewport.Size = UDim2.new(1, -24, 1, -132)
	corner(reelViewport, 3)
	stroke(reelViewport, Colors.SteelDark, 1, 0.35)
	local centerLine = frame(reelViewport, "TargetLine", Colors.Orange, 0)
	centerLine.AnchorPoint = Vector2.new(0.5, 0)
	centerLine.Position = UDim2.fromScale(0.5, 0)
	centerLine.Size = UDim2.new(0, 2, 1, 0)
	centerLine.ZIndex = 8
	local track = frame(reelViewport, "Track", Colors.Black, 1)
	track.Position = UDim2.fromOffset(0, 8)
	track.Size = UDim2.new(0, 1, 1, -16)
	self._reelViewport = reelViewport
	self._reelTrack = track
	local reelStatus = label(reelColumn, "ReelStatus", "SELECT A SOURCE TO REVIEW REAL ODDS.", 12, Colors.Muted, Fonts.Technical)
	reelStatus.Position = UDim2.new(0, 12, 1, -82)
	reelStatus.Size = UDim2.new(1, -24, 0, 34)
	reelStatus.TextXAlignment = Enum.TextXAlignment.Center
	self._reelStatus = reelStatus
	local skip = button(reelColumn, "SkipReveal", "SKIP REVEAL", Colors.SteelDark)
	skip.AnchorPoint = Vector2.new(0.5, 1)
	skip.Position = UDim2.new(0.5, 0, 1, -10)
	skip.Size = UDim2.fromOffset(172, 42)
	skip.Visible = false
	skip.Activated:Connect(function()
		if self._callbacks.onSkip then self._callbacks.onSkip() end
		skip.Visible = false
	end)
	self._skipButton = skip
	self._reelColumn = reelColumn

	local detailColumn = frame(body, "DetailColumn", Colors.Panel, 0)
	corner(detailColumn, 4)
	stroke(detailColumn, Colors.SteelDark, 1, 0.18)
	local detailHeading = label(detailColumn, "Heading", "SOURCE INTELLIGENCE", 12, Colors.Orange, Fonts.Technical)
	detailHeading.Position = UDim2.fromOffset(12, 8)
	detailHeading.Size = UDim2.new(1, -24, 0, 24)
	separator(detailColumn, UDim2.fromOffset(12, 36), UDim2.new(1, -24, 0, 1))
	local detailName = label(detailColumn, "SourceName", "MUNICIPAL TOW LOAD", 18, Colors.Paper, Fonts.Heading)
	detailName.Position = UDim2.fromOffset(12, 44)
	detailName.Size = UDim2.new(1, -24, 0, 44)
	local detailCharacter = label(detailColumn, "Character", "", 12, Colors.Muted, Fonts.Body)
	detailCharacter.Position = UDim2.fromOffset(12, 88)
	detailCharacter.Size = UDim2.new(1, -24, 0, 48)
	local odds = label(detailColumn, "Odds", "", 12, Colors.Paper, Fonts.Technical)
	odds.Position = UDim2.fromOffset(12, 144)
	odds.Size = UDim2.new(1, -24, 0, 106)
	odds.TextYAlignment = Enum.TextYAlignment.Top
	local risks = label(detailColumn, "Risks", "", 12, Colors.Negative, Fonts.Technical)
	risks.Position = UDim2.fromOffset(12, 256)
	risks.Size = UDim2.new(1, -24, 0, 74)
	risks.TextYAlignment = Enum.TextYAlignment.Top
	local guarantee = label(detailColumn, "Guarantee", "", 12, Colors.Technical, Fonts.Technical)
	guarantee.Position = UDim2.fromOffset(12, 336)
	guarantee.Size = UDim2.new(1, -24, 0, 96)
	guarantee.TextYAlignment = Enum.TextYAlignment.Top
	self._detailName = detailName
	self._detailCharacter = detailCharacter
	self._detailOdds = odds
	self._detailRisks = risks
	self._detailGuarantee = guarantee
	self._detailColumn = detailColumn

	local bottom = frame(panel, "CommitBar", Colors.PanelRaised, 0)
	bottom.AnchorPoint = Vector2.new(0, 1)
	bottom.Position = UDim2.new(0, 2, 1, -2)
	bottom.Size = UDim2.new(1, -4, 0, 96)
	local bottomInfo = label(bottom, "Balance", "CASH $0  //  STORAGE 0/1", 13, Colors.Paper, Fonts.Technical)
	bottomInfo.Position = UDim2.fromOffset(18, 12)
	bottomInfo.Size = UDim2.new(0.56, -20, 0, 28)
	local cost = label(bottom, "Cost", "SELECTED COST  $0", 13, Colors.Muted, Fonts.Technical)
	cost.Position = UDim2.fromOffset(18, 44)
	cost.Size = UDim2.new(0.56, -20, 0, 28)
	local activate = button(bottom, "ActivateRecovery", "ACTIVATE RECOVERY", Colors.Orange)
	activate.AnchorPoint = Vector2.new(1, 0.5)
	activate.Position = UDim2.new(1, -16, 0.5, 0)
	activate.Size = UDim2.new(0.4, 0, 0, 58)
	activate.Activated:Connect(function()
		if activate.Active and self._callbacks.onActivate then self._callbacks.onActivate(self._selectedPoolId) end
	end)
	self._bottomInfo = bottomInfo
	self._cost = cost
	self._activate = activate

	local disposition = frame(gui, "DispositionPanel", Colors.Canvas, 0.02)
	disposition.AnchorPoint = Vector2.new(0.5, 0.5)
	disposition.Position = UDim2.fromScale(0.5, 0.63)
	disposition.Size = UDim2.fromOffset(570, 260)
	disposition.Visible = false
	disposition.ZIndex = 30
	corner(disposition, 7)
	stroke(disposition, Colors.Steel, 2, 0.12)
	local dispositionTitle = label(disposition, "Title", "VEHICLE AT INTAKE // DISPOSITION REQUIRED", 17, Colors.Paper, Fonts.Heading)
	dispositionTitle.Position = UDim2.fromOffset(18, 14)
	dispositionTitle.Size = UDim2.new(1, -36, 0, 34)
	dispositionTitle.ZIndex = 31
	local dispositionDetail = label(disposition, "Detail", "", 13, Colors.Muted, Fonts.Technical)
	dispositionDetail.Position = UDim2.fromOffset(18, 53)
	dispositionDetail.Size = UDim2.new(1, -36, 0, 94)
	dispositionDetail.TextYAlignment = Enum.TextYAlignment.Top
	dispositionDetail.ZIndex = 31
	local store = button(disposition, "Store", "STORE AS PROJECT", Colors.Positive)
	store.Position = UDim2.new(0, 18, 1, -78)
	store.Size = UDim2.new(0.5, -27, 0, 56)
	store.ZIndex = 31
	store.Activated:Connect(function() if store.Active and self._callbacks.onStore then self._callbacks.onStore() end end)
	local quickSell = button(disposition, "QuickSell", "QUICK SELL", Colors.SteelDark)
	quickSell.AnchorPoint = Vector2.new(1, 0)
	quickSell.Position = UDim2.new(1, -18, 1, -78)
	quickSell.Size = UDim2.new(0.5, -27, 0, 56)
	quickSell.ZIndex = 31
	quickSell.Activated:Connect(function() if quickSell.Active and self._callbacks.onQuickSell then self._callbacks.onQuickSell() end end)
	self._disposition = disposition
	self._dispositionDetail = dispositionDetail
	self._storeButton = store
	self._quickSellButton = quickSell

	local upgrade = frame(gui, "UpgradePanel", Colors.Canvas, 0.02)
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

	local toast = frame(gui, "Toast", Colors.PanelRaised, 0.02)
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
	local camera = Workspace.CurrentCamera
	if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(function() self:_applyLayout() end) end
end

function RecoveryUIController:_layoutSourceButtons(narrow: boolean)
	for index, sourceButton in self._sourceButtons do
		if narrow then
			sourceButton.Position = UDim2.new((index - 1) / 3, 8, 0, 42)
			sourceButton.Size = UDim2.new(1 / 3, -13, 0, 66)
		else
			sourceButton.Position = UDim2.new(0, 10, 0, 46 + (index - 1) * 102)
			sourceButton.Size = UDim2.new(1, -20, 0, 88)
		end
	end
end

function RecoveryUIController:_applyLayout()
	local viewport = if Workspace.CurrentCamera then Workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
	local panelWidth = math.min(1120, viewport.X - 24)
	local panelHeight = math.min(680, viewport.Y - 24)
	self._panel.Size = UDim2.fromOffset(panelWidth, panelHeight)
	local narrow = panelWidth < 800
	if narrow then
		self._body.CanvasSize = UDim2.fromOffset(0, 640)
		self._sourceColumn.Position = UDim2.fromOffset(0, 0)
		self._sourceColumn.Size = UDim2.new(1, -4, 0, 116)
		self._reelColumn.Position = UDim2.fromOffset(0, 128)
		self._reelColumn.Size = UDim2.new(1, -4, 0, 238)
		self._detailColumn.Position = UDim2.fromOffset(0, 378)
		self._detailColumn.Size = UDim2.new(1, -4, 0, 250)
		self._detailOdds.Position = UDim2.fromOffset(12, 116)
		self._detailOdds.Size = UDim2.new(0.52, -16, 0, 118)
		self._detailRisks.Position = UDim2.new(0.52, 2, 0, 116)
		self._detailRisks.Size = UDim2.new(0.48, -14, 0, 54)
		self._detailGuarantee.Position = UDim2.new(0.52, 2, 0, 172)
		self._detailGuarantee.Size = UDim2.new(0.48, -14, 0, 62)
	else
		self._body.CanvasSize = UDim2.new()
		self._sourceColumn.Position = UDim2.fromScale(0, 0)
		self._sourceColumn.Size = UDim2.new(0.235, 0, 1, 0)
		self._reelColumn.Position = UDim2.new(0.245, 0, 0, 0)
		self._reelColumn.Size = UDim2.new(0.48, 0, 1, 0)
		self._detailColumn.Position = UDim2.new(0.735, 0, 0, 0)
		self._detailColumn.Size = UDim2.new(0.265, 0, 1, 0)
		self._detailOdds.Position = UDim2.fromOffset(12, 144)
		self._detailOdds.Size = UDim2.new(1, -24, 0, 106)
		self._detailRisks.Position = UDim2.fromOffset(12, 256)
		self._detailRisks.Size = UDim2.new(1, -24, 0, 74)
		self._detailGuarantee.Position = UDim2.fromOffset(12, 336)
		self._detailGuarantee.Size = UDim2.new(1, -24, 0, 96)
	end
	self:_layoutSourceButtons(narrow)
	local compactWidth = math.min(570, viewport.X - 24)
	self._disposition.Size = UDim2.fromOffset(compactWidth, 260)
	self._upgradePanel.Size = UDim2.fromOffset(math.min(520, viewport.X - 24), 250)
	self._toast.Size = UDim2.fromOffset(math.min(560, viewport.X - 24), 58)
end

function RecoveryUIController:_buildSources(sources: {any})
	for _, sourceButton in self._sourceButtons do sourceButton:Destroy() end
	self._sourceButtons = {}
	self._sourceById = {}
	for index, source in sources do
		self._sourceById[source.poolId] = source
		local sourceButton = button(self._sourceColumn, "Source_" .. source.poolId, string.format("%s\n%s", source.shortName, money(source.baseCost)), Colors.PanelRaised)
		sourceButton.TextWrapped = true
		sourceButton.TextXAlignment = Enum.TextXAlignment.Left
		sourceButton:SetAttribute("PoolId", source.poolId)
		sourceButton.Activated:Connect(function()
			GuiService.SelectedObject = sourceButton
			self:selectSource(source.poolId, true)
		end)
		table.insert(self._sourceButtons, sourceButton)
	end
	self:_applyLayout()
	self:selectSource(self._selectedPoolId, false)
end

function RecoveryUIController:selectSource(poolId: string, notify: boolean)
	local source = self._sourceById[poolId]
	if source == nil then return end
	self._selectedPoolId = poolId
	for _, sourceButton in self._sourceButtons do
		local selected = sourceButton:GetAttribute("PoolId") == poolId
		sourceButton:SetAttribute("SelectedSource", selected)
		sourceButton.BackgroundColor3 = if selected then Colors.OrangePressed else Colors.PanelRaised
	end
	self._detailName.Text = source.displayName
	self._detailCharacter.Text = source.character
	local oddsLines = { "VEHICLE CONFIGURATION ODDS" }
	for _, entry in source.rarityOdds do
		table.insert(oddsLines, string.format("%s  %.1f%%", string.upper(entry.tier), entry.percent))
	end
	self._detailOdds.Text = table.concat(oddsLines, "\n")
	self._detailRisks.Text = string.format(
		"SEVERE DAMAGE  %.1f%%\nMISSING PART / SLOT  %.1f%%\nRARE PART / SLOT  %.1f%%",
		source.severeDamagePercent,
		source.missingPartPercent,
		source.rarePartPercent
	)
	self._detailGuarantee.Text = string.format(
		"SALVAGE GUARANTEE\n%s+ floor in %d recoveries\nCounter: %d / %d",
		string.upper(source.guarantee.minimumRarityTier),
		source.guarantee.recoveriesRemaining,
		source.guarantee.recoveriesSinceRare,
		source.guarantee.rareAfterRecoveries
	)
	self._cost.Text = "SELECTED COST  " .. money(source.baseCost)
	local affordable = self._state ~= nil and self._state.cash >= source.baseCost and source.accessible
	self._activate.Active = affordable and not self._recoveryActive and self._state.intake == nil
	self._activate.Text = if not source.accessible then "SOURCE LOCKED" elseif not affordable then "INSUFFICIENT CASH" else "ACTIVATE RECOVERY"
	self._activate.BackgroundColor3 = if self._activate.Active then Colors.Orange else Colors.SteelDark
	if notify and self._callbacks.onSelect then self._callbacks.onSelect(poolId) end
end

function RecoveryUIController:setState(state: any)
	self._state = state
	self._recoveryActive = state.presentation.stage ~= "Idle" and state.presentation.stage ~= "AwaitingDisposition"
	self._hudCash.Text = "CASH  " .. money(state.cash)
	self._hudStorage.Text = string.format("STORAGE  %d / %d", state.storage.used, state.storage.capacity)
	self._bottomInfo.Text = string.format("CASH %s  //  STORAGE %d / %d", money(state.cash), state.storage.used, state.storage.capacity)
	if state.firstTimeObjective then
		self._objective.Text = state.firstTimeObjective
	elseif state.presentation.stage == "AwaitingDisposition" then
		self._objective.Text = "Resolve the vehicle waiting at intake."
	elseif state.presentation.stage ~= "Idle" then
		self._objective.Text = "Recovery committed. Watch the gantry crane."
	else
		self._objective.Text = "Intake clear. Activate another recovery when ready."
	end
	if #self._sourceButtons == 0 then self:_buildSources(state.sources) else
		for _, source in state.sources do self._sourceById[source.poolId] = source end
		self:selectSource(self._selectedPoolId, false)
	end
end

function RecoveryUIController:openTerminal(state: any)
	self:setState(state)
	self._modal.Visible = true
	self._disposition.Visible = false
	self._upgradePanel.Visible = false
	self._headerStatus.Text = if state.presentation.stage == "Idle" then "SERVER LINK // READY" else "SERVER LINK // " .. string.upper(state.presentation.stage)
	if state.presentation.stage == "Idle" then
		self._reelGeneration += 1
		self._skipButton.Visible = false
		for _, item in self._reelTrack:GetChildren() do item:Destroy() end
		self._reelTrack.Position = UDim2.fromOffset(0, 8)
		self._reelStatus.Text = "SELECT A SOURCE TO REVIEW REAL ODDS."
		self._reelStatus.TextColor3 = Colors.Muted
	end
	local selectedButton = nil
	for _, sourceButton in self._sourceButtons do
		if sourceButton:GetAttribute("PoolId") == self._selectedPoolId then
			selectedButton = sourceButton
			break
		end
	end
	GuiService.SelectedObject = selectedButton or self._sourceButtons[1]
end

function RecoveryUIController:setBusy(busy: boolean)
	self._recoveryActive = busy
	self:selectSource(self._selectedPoolId, false)
	if busy then
		self._activate.Text = "SERVER COMMITTING..."
		self._activate.Active = false
		self._activate.BackgroundColor3 = Colors.SteelDark
	end
end

function RecoveryUIController:_createReelCards(target: any)
	for _, item in self._reelTrack:GetChildren() do item:Destroy() end
	local candidates = {}
	for index = 1, 11 do
		local family = PhaseThreeConfig.VisualFamilies[((index * 3) % #PhaseThreeConfig.VisualFamilies) + 1]
		table.insert(candidates, family)
	end
	table.insert(candidates, target)
	local cardWidth = 158
	self._reelTrack.Size = UDim2.new(0, #candidates * cardWidth, 1, -16)
	for index, family in candidates do
		local card = frame(self._reelTrack, "CandidateCard", Colors.PanelRaised, 0)
		card.Position = UDim2.fromOffset((index - 1) * cardWidth + 5, 0)
		card.Size = UDim2.new(0, 148, 1, 0)
		corner(card, 3)
		stroke(card, if index == #candidates then Colors.Orange else Colors.SteelDark, if index == #candidates then 2 else 1, 0.15)
		createSilhouette(card, family.bodyStyle, if index == #candidates then Colors.Orange else Colors.Steel)
		local name = label(card, "Name", string.upper(family.displayName), 11, Colors.Paper, Fonts.Heading)
		name.Position = UDim2.new(0, 8, 1, -50)
		name.Size = UDim2.new(1, -16, 0, 20)
		name.TextXAlignment = Enum.TextXAlignment.Center
		local prototype = label(card, "Prototype", "PROTOTYPE VISUAL FAMILY", 8, Colors.Muted, Fonts.Technical)
		prototype.Position = UDim2.new(0, 5, 1, -28)
		prototype.Size = UDim2.new(1, -10, 0, 18)
		prototype.TextXAlignment = Enum.TextXAlignment.Center
	end
	return #candidates, cardWidth
end

function RecoveryUIController:startReel(commit: any, duration: number, reducedMotion: boolean)
	self._recoveryActive = true
	self._reelGeneration += 1
	local generation = self._reelGeneration
	self._headerStatus.Text = "SERVER COMMITTED // REVEAL IN PROGRESS"
	self._reelStatus.Text = "RESULT COMMITTED. PRESENTATION CANNOT REROLL IT."
	self._reelStatus.TextColor3 = Colors.Technical
	local count, cardWidth = self:_createReelCards(commit.visualFamily)
	self._reelTrack.Position = UDim2.fromOffset(0, 8)
	local viewportWidth = math.max(280, self._reelViewport.AbsoluteSize.X)
	local targetX = -((count - 1) * cardWidth) + viewportWidth / 2 - 74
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
	local conditionLabel = if type(commit.conditionBandId) == "string"
		then string.upper(commit.conditionBandId)
		else "CONDITION UNKNOWN"
	self._reelStatus.Text = string.format(
		"RESULT LOCKED // %s // %s\nPROTOTYPE VISUAL // %s\n%s · %s",
		string.upper(commit.vehicleDisplayName),
		string.upper(commit.rarityTier),
		string.upper(commit.visualFamily.displayName),
		humanize(commit.trimDefinitionId),
		conditionLabel
	)
	self._reelStatus.TextColor3 = if commit.rarityTier == "Rare" then Colors.Orange else Colors.Paper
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
	self._upgradePanel.Visible = false
	self._disposition.Visible = true
	local conditionLabel = if type(intake.conditionBandId) == "string"
		then string.upper(intake.conditionBandId)
		else "CONDITION UNKNOWN"
	local appraisalLabel = if type(intake.estimatedMinimum) == "number" and type(intake.estimatedMaximum) == "number"
		then money(intake.estimatedMinimum) .. " – " .. money(intake.estimatedMaximum)
		else "UNKNOWN // INSPECTION REQUIRED"
	local quickSellLabel = if type(intake.quickSellOffer) == "number"
		then money(intake.quickSellOffer)
		else "LOCKED // INSPECTION REQUIRED"
	self._dispositionDetail.Text = string.format(
		"%s  //  %s  //  %s\nPROTOTYPE VISUAL  //  %s\nAPPRAISAL RANGE  %s\nQUICK SELL OFFER  %s\nSTORAGE  %d / %d",
		string.upper(intake.vehicleDisplayName),
		string.upper(intake.rarityTier),
		conditionLabel,
		string.upper(intake.visualFamily.displayName),
		appraisalLabel,
		quickSellLabel,
		state.storage.used,
		state.storage.capacity
	)
	local hasCapacity = state.storage.used < state.storage.capacity
	self._storeButton.Active = hasCapacity
	self._storeButton.Text = if hasCapacity then "STORE AS PROJECT" else "STORAGE FULL"
	self._storeButton.BackgroundColor3 = if hasCapacity then Colors.Positive else Colors.SteelDark
	local quickSellAvailable = type(intake.quickSellOffer) == "number"
	self._quickSellButton.Active = quickSellAvailable
	self._quickSellButton.AutoButtonColor = quickSellAvailable
	self._quickSellButton.Text = if quickSellAvailable then "QUICK SELL  " .. money(intake.quickSellOffer) else "QUICK SELL LOCKED"
	self._quickSellButton.BackgroundColor3 = if quickSellAvailable then Colors.Orange else Colors.SteelDark
	GuiService.SelectedObject = if hasCapacity then self._storeButton else (if quickSellAvailable then self._quickSellButton else nil)
end

function RecoveryUIController:closeDisposition()
	self._disposition.Visible = false
	GuiService.SelectedObject = nil
end

function RecoveryUIController:openUpgrade(state: any)
	self:setState(state)
	self._modal.Visible = false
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
	GuiService.SelectedObject = if available then self._upgradeButton else self._upgradeClose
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
	TweenService:Create(self._toast, TweenInfo.new(0.2, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 1, -24),
	}):Play()
	local marker = textValue
	task.delay(3.4, function()
		if self._toastText.Text == marker then self._toast.Visible = false end
	end)
end

function RecoveryUIController:isTerminalOpen(): boolean
	return self._modal.Visible
end

function RecoveryUIController:closeTerminal()
	if not self._modal.Visible then return end
	self._modal.Visible = false
	GuiService.SelectedObject = nil
	if self._callbacks.onClose then self._callbacks.onClose(self._recoveryActive) end
end

return RecoveryUIController
