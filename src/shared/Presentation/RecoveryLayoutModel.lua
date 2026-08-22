--!strict

local InterfaceTokens = require(script.Parent.Parent.Config.InterfaceTokens)

export type TerminalMode = "Choice" | "Reveal"

export type Layout = {
	compact: boolean,
	panelWidth: number,
	panelHeight: number,
	headerHeight: number,
	commitBarHeight: number,
	bodyTop: number,
	bodyHeight: number,
	sourceCardHeight: number,
	dispositionWidth: number,
	dispositionHeight: number,
	dispositionPreviewVisible: boolean,
	dispositionPreviewWidth: number,
	dispositionContentHeight: number,
	dispositionButtonHeight: number,
}

local RecoveryLayoutModel = {}

local function roundedPositive(value: number, name: string): number
	assert(value == value and value > 0 and value < math.huge, name .. " must be finite and positive")
	return math.max(1, math.floor(value + 0.5))
end

function RecoveryLayoutModel.compute(width: number, height: number, terminalMode: TerminalMode): Layout
	assert(terminalMode == "Choice" or terminalMode == "Reveal", "terminalMode must be Choice or Reveal")
	local safeWidth = roundedPositive(width, "width")
	local safeHeight = roundedPositive(height, "height")
	local panelWidth = math.max(1, math.min(InterfaceTokens.Layout.MaximumPanelWidth, safeWidth - 12))
	local panelHeight = math.max(1, math.min(InterfaceTokens.Layout.MaximumPanelHeight, safeHeight - 12))
	local compact = panelWidth < InterfaceTokens.Layout.CompactBreakpoint
		or panelHeight < InterfaceTokens.Layout.ShortBreakpoint

	local headerHeight = if compact then math.min(58, math.max(50, math.floor(panelHeight * 0.2))) else 76
	local commitBarHeight = if compact
		then if terminalMode == "Choice" then math.min(86, math.max(72, math.floor(panelHeight * 0.28))) else 0
		else 108
	local bodyTop = headerHeight + (if compact then 10 else 14)
	local bottomInset = if commitBarHeight > 0 then commitBarHeight + 12 else 10
	local bodyHeight = math.max(1, panelHeight - bodyTop - bottomInset)
	local sourceCardHeight = math.max(64, bodyHeight - 49)

	local dispositionWidth = math.max(1, math.min(760, safeWidth - 12))
	local dispositionHeight = math.max(1, math.min(420, safeHeight - 12))
	local dispositionButtonHeight = if compact then 56 else 66
	local dispositionContentHeight = math.max(1, dispositionHeight - dispositionButtonHeight - 86)
	local dispositionPreviewVisible = dispositionWidth >= 560 and dispositionHeight >= 260
	local dispositionPreviewWidth = if dispositionPreviewVisible
		then math.min(310, math.max(220, math.floor(dispositionWidth * 0.42)))
		else 0

	return table.freeze({
		compact = compact,
		panelWidth = panelWidth,
		panelHeight = panelHeight,
		headerHeight = headerHeight,
		commitBarHeight = commitBarHeight,
		bodyTop = bodyTop,
		bodyHeight = bodyHeight,
		sourceCardHeight = sourceCardHeight,
		dispositionWidth = dispositionWidth,
		dispositionHeight = dispositionHeight,
		dispositionPreviewVisible = dispositionPreviewVisible,
		dispositionPreviewWidth = dispositionPreviewWidth,
		dispositionContentHeight = dispositionContentHeight,
		dispositionButtonHeight = dispositionButtonHeight,
	})
end

return table.freeze(RecoveryLayoutModel)
