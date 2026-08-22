--!strict

local RecoveryInterfaceModel = {}

local RARITY_ORDER = table.freeze({
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythic = 6,
	Historic = 7,
})

local function comma(value: number): string
	local text = tostring(math.floor(value + 0.5))
	repeat
		local replaced
		text, replaced = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
	until replaced == 0
	return text
end

function RecoveryInterfaceModel.money(value: number): string
	return "$" .. comma(value)
end

function RecoveryInterfaceModel.humanize(value: string): string
	local text = string.gsub(value, "_", " ")
	text = string.gsub(text, "ironclad mule ", "")
	text = string.gsub(text, " trim$", "")
	return string.upper(text)
end

local function oddsAtOrAbove(source: any, minimumTier: string): number
	local threshold = RARITY_ORDER[minimumTier]
	if threshold == nil then return 0 end
	local total = 0
	for _, entry in source.rarityOdds do
		local rank = RARITY_ORDER[entry.tier]
		if rank ~= nil and rank >= threshold then total += entry.percent end
	end
	return math.floor(total * 10 + 0.5) / 10
end

function RecoveryInterfaceModel.source(source: any, state: any?, recoveryActive: boolean): any
	local cash = if state then state.cash else 0
	local accessible = source.accessible == true
	local affordable = cash >= source.baseCost
	local intakeClear = state == nil or state.intake == nil
	local available = accessible and affordable and intakeClear and not recoveryActive
	local actionLabel
	if not accessible then
		actionLabel = "SOURCE LOCKED"
	elseif recoveryActive then
		actionLabel = "RECOVERY IN PROGRESS"
	elseif not intakeClear then
		actionLabel = "CLEAR INTAKE FIRST"
	elseif not affordable then
		actionLabel = "NEED " .. RecoveryInterfaceModel.money(source.baseCost - cash) .. " MORE"
	else
		actionLabel = "CALL CRANE  ·  " .. RecoveryInterfaceModel.money(source.baseCost)
	end

	local guaranteeText
	if source.guarantee.enabled ~= true then
		guaranteeText = "NO SUPPLIER GUARANTEE"
	elseif source.guarantee.active then
		guaranteeText = string.upper(source.guarantee.minimumRarityTier) .. "+ GUARANTEE ACTIVE"
	else
		guaranteeText = string.format(
			"%s+ WITHIN %d RECOVERIES  ·  %d REMAINING",
			string.upper(source.guarantee.minimumRarityTier),
			source.guarantee.rareAfterRecoveries,
			source.guarantee.recoveriesRemaining
		)
	end

	return table.freeze({
		poolId = source.poolId,
		displayName = source.displayName,
		shortName = source.shortName,
		segment = source.segment,
		tone = source.tone,
		character = source.character,
		detail = source.detail,
		priceText = RecoveryInterfaceModel.money(source.baseCost),
		available = available,
		actionLabel = actionLabel,
		upgradedChance = oddsAtOrAbove(source, "Uncommon"),
		rareChance = oddsAtOrAbove(source, "Rare"),
		severeDamageChance = source.severeDamagePercent,
		missingPartChance = source.missingPartPercent,
		rarePartChance = source.rarePartPercent,
		guaranteeText = guaranteeText,
	})
end

function RecoveryInterfaceModel.hud(state: any): any
	local capacityRemaining = math.max(0, state.storage.capacity - state.storage.used)
	return table.freeze({
		cashText = RecoveryInterfaceModel.money(state.cash),
		storageText = string.format("%d / %d", state.storage.used, state.storage.capacity),
		storageAvailable = capacityRemaining > 0,
		objective = if state.firstTimeObjective then state.firstTimeObjective
			elseif state.presentation.stage == "AwaitingDisposition" then "Review the wreck waiting at intake."
			elseif state.presentation.stage ~= "Idle" then "Recovery committed. Watch the gantry crane."
			else "Intake clear. Call the crane when you are ready.",
	})
end

function RecoveryInterfaceModel.intake(state: any): any?
	local intake = state.intake
	if intake == nil then return nil end
	local hasCapacity = state.storage.used < state.storage.capacity
	return table.freeze({
		vehicleName = string.upper(intake.vehicleDisplayName),
		rarity = string.upper(intake.rarityTier),
		condition = string.upper(intake.conditionBandId),
		visualFamily = string.upper(intake.visualFamily.displayName),
		trim = RecoveryInterfaceModel.humanize(intake.trimDefinitionId),
		estimatedRange = string.format(
			"%s – %s",
			RecoveryInterfaceModel.money(intake.estimatedMinimum),
			RecoveryInterfaceModel.money(intake.estimatedMaximum)
		),
		quickSell = RecoveryInterfaceModel.money(intake.quickSellOffer),
		storageText = string.format("%d / %d", state.storage.used, state.storage.capacity),
		hasCapacity = hasCapacity,
		storeLabel = if hasCapacity then "KEEP IN PROJECT BAY" else "PROJECT STORAGE FULL",
		sellLabel = "SELL NOW  ·  " .. RecoveryInterfaceModel.money(intake.quickSellOffer),
	})
end

return table.freeze(RecoveryInterfaceModel)
