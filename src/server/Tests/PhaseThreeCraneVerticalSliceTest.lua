--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local WreckPoolRegistry = require(script.Parent.Parent.Definitions.WreckPoolRegistry)
local AnalyticsDispatcher = require(script.Parent.Parent.Services.AnalyticsDispatcher)
local DevelopmentMemoryAnalytics = require(script.Parent.Parent.Services.DevelopmentMemoryAnalytics)
local RecoveryExperienceService = require(script.Parent.Parent.Services.RecoveryExperienceService)
local RecoverySourceViewService = require(script.Parent.Parent.Services.RecoverySourceViewService)
local RemoteSecurityService = require(script.Parent.Parent.Services.RemoteSecurityService)
local SalvageGuaranteeService = require(script.Parent.Parent.Services.SalvageGuaranteeService)

local AnalyticsConfig = require(Shared.Config.AnalyticsConfig)
local AudioCatalog = require(Shared.Config.AudioCatalog)
local BuildConfig = require(Shared.Config.BuildConfig)
local FeatureFlags = require(Shared.Config.FeatureFlags)
local InterfaceTokens = require(Shared.Config.InterfaceTokens)
local PhaseThreeConfig = require(Shared.Config.PhaseThreeConfig)
local ContentRegistry = require(Shared.Definitions.ContentRegistry)
local RecoveryInterfaceModel = require(Shared.Presentation.RecoveryInterfaceModel)
local RecoveryLayoutModel = require(Shared.Presentation.RecoveryLayoutModel)
local RecoveryPresentationTypes = require(Shared.Types.RecoveryPresentationTypes)
local TransactionTypes = require(Shared.Types.TransactionTypes)
local ErrorCodes = require(Shared.Util.ErrorCodes)
local RemoteIntentValidator = require(Shared.Validation.RemoteIntentValidator)

local PhaseThreeCraneVerticalSliceTest = {}

local SESSION_A = "session_31000000-0000-4000-8000-000000000001"
local SESSION_B = "session_31000000-0000-4000-8000-000000000002"
local OP_RECOVERY_A = "op_31000000-0000-4000-8000-000000000011"
local OP_RECOVERY_B = "op_31000000-0000-4000-8000-000000000012"
local OP_RECOVERY_C = "op_31000000-0000-4000-8000-000000000013"
local OP_RECOVERY_D = "op_31000000-0000-4000-8000-000000000014"
local OP_STORE_A = "op_31000000-0000-4000-8000-000000000021"
local OP_STORE_B = "op_31000000-0000-4000-8000-000000000022"
local OP_STORE_C = "op_31000000-0000-4000-8000-000000000023"
local OP_SELL_A = "op_31000000-0000-4000-8000-000000000031"
local OP_SELL_B = "op_31000000-0000-4000-8000-000000000032"
local OP_SELL_C = "op_31000000-0000-4000-8000-000000000033"
local OP_UPGRADE_A = "op_31000000-0000-4000-8000-000000000041"
local OP_UPGRADE_B = "op_31000000-0000-4000-8000-000000000042"

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, child in value do result[copy(key)] = copy(child) end
	return result
end

local function sumOdds(entries: {any}): number
	local total = 0
	for _, entry in entries do total += entry.percent end
	return total
end

local function makeExperience(initialCash: number?, initialAccessTier: number?): (any, any, () -> number)
	local sink = DevelopmentMemoryAnalytics.new()
	local clockValue = 40_000
	local seed = 710_000
	local seedCalls = 0
	local dispatcher = AnalyticsDispatcher.new(function(event) sink:write(event) end, function()
		clockValue += 1
		return clockValue
	end)
	local experience = RecoveryExperienceService.new({
		poolRegistry = WreckPoolRegistry,
		contentRegistry = ContentRegistry,
		initialCash = initialCash or 20_000,
		initialAccessTier = initialAccessTier or 3,
		analyticsDispatcher = dispatcher,
		clock = function()
			clockValue += 1
			return clockValue
		end,
		seedSource = function()
			seed += 1
			seedCalls += 1
			return seed
		end,
	})
	return experience, sink, function() return seedCalls end
end

local function startRequest(operationId: string, poolId: string, reducedMotion: boolean?): any
	return {
		operationId = operationId,
		poolId = poolId,
		reducedMotion = reducedMotion == true,
	}
end

local function dispositionRequest(operationId: string, recoveryOperationId: string): any
	return { operationId = operationId, recoveryOperationId = recoveryOperationId }
end

function PhaseThreeCraneVerticalSliceTest.run(): number
	local checks = 0
	local function check(condition: boolean, message: string)
		if not condition then error(message, 2) end
		checks += 1
	end

	-- Approved slice flags retain every deferred platform boundary.
	check(BuildConfig.Phase == 3 and BuildConfig.BuildVersion == "0.5.2-phase-3-winning-interface-polish", "Phase 3 winning-interface build identity must be explicit")
	check(FeatureFlags.WreckProbabilityInfrastructure and FeatureFlags.CraneRecoveryVerticalSlice, "Phase 2 authority and Phase 3 presentation must both be enabled")
	check(FeatureFlags.RemoteEndpoints and FeatureFlags.Acquisition and FeatureFlags.Disposition, "only approved player-facing flags must be active")
	check(not FeatureFlags.Persistence and not FeatureFlags.EconomyMutations and not FeatureFlags.AnalyticsDispatch, "real persistence, live economy dispatch, and production analytics must remain off")
	check(not FeatureFlags.Monetization and not FeatureFlags.MultiplayerEconomy and not FeatureFlags.Repairs and not FeatureFlags.Inspection, "commerce, multiplayer economy, repair, and inspection remain postponed")
	check(PhaseThreeConfig.InitialCash >= WreckPoolRegistry.byId.municipal_tow_load.baseCost, "first Municipal recovery must be guaranteed affordable")
	check(PhaseThreeConfig.InitialStorageCapacity == 1 and PhaseThreeConfig.MaximumStorageCapacity == 2, "bounded storage prototype must expose exactly one visible expansion")
	check(PhaseThreeConfig.Upgrade.capacityAdded == 1 and PhaseThreeConfig.Upgrade.cost > 0, "property upgrade must change capacity for a server cost")
	check(#PhaseThreeConfig.VisualFamilies == 5, "five clearly temporary visual families must exist")
	for _, family in PhaseThreeConfig.VisualFamilies do
		check(type(family.id) == "string" and type(family.bodyStyle) == "string", "prototype visual family metadata must be explicit")
	end
	check(InterfaceTokens.Layout.MinimumTapTarget >= 48, "primary interface controls must meet the phone tap-target floor")
	check(InterfaceTokens.Layout.CompactBreakpoint >= 800 and InterfaceTokens.Layout.ShortBreakpoint >= 480, "responsive breakpoints must cover phone landscape and compact desktop")
	check(InterfaceTokens.TextSizes.Button >= 16 and InterfaceTokens.TextSizes.Heading >= 20, "primary interface type must remain readable")
	check(InterfaceTokens.RarityColors.Common ~= InterfaceTokens.RarityColors.Rare, "rarity hierarchy must remain visually distinct")
	local desktopChoice = RecoveryLayoutModel.compute(1440, 900, "Choice")
	check(not desktopChoice.compact and desktopChoice.panelWidth <= 1180 and desktopChoice.panelHeight <= 720, "desktop terminal layout must honor maximum readable bounds")
	check(desktopChoice.commitBarHeight == 108 and desktopChoice.bodyHeight > 400, "desktop choice layout must retain the full supplier, reel, and odds workspace")
	local phoneChoice = RecoveryLayoutModel.compute(705, 280, "Choice")
	check(phoneChoice.compact and phoneChoice.panelWidth <= 693 and phoneChoice.panelHeight <= 268, "small-phone terminal layout must stay inside the Core UI safe area")
	check(phoneChoice.sourceCardHeight >= 64 and phoneChoice.commitBarHeight >= 72, "phone supplier cards and commit controls must remain readable and actionable")
	local phoneReveal = RecoveryLayoutModel.compute(705, 280, "Reveal")
	check(phoneReveal.compact and phoneReveal.commitBarHeight == 0, "phone reveal must remove the choice-only commit bar")
	check(phoneReveal.bodyHeight > phoneChoice.bodyHeight, "phone reveal must dedicate more vertical space to the committed wreck")
	check(phoneReveal.dispositionPreviewVisible and phoneReveal.dispositionPreviewWidth >= 220, "phone disposition must retain a meaningful vehicle preview")
	check(phoneReveal.dispositionButtonHeight >= InterfaceTokens.Layout.MinimumTapTarget, "phone disposition actions must meet the tap-target floor")
	local iphoneChoice = RecoveryLayoutModel.compute(801, 334, "Choice")
	check(iphoneChoice.compact and iphoneChoice.panelWidth == 789 and iphoneChoice.panelHeight == 322, "iPhone 11 safe-root geometry must remain deterministic")
	local iphoneReveal = RecoveryLayoutModel.compute(801, 334, "Reveal")
	check(iphoneReveal.commitBarHeight == 0 and iphoneReveal.dispositionPreviewVisible, "iPhone 11 reveal and disposition must prioritize the wreck preview")
	check(not pcall(function() phoneReveal.panelWidth = 1 end), "computed interface layouts must be immutable")
	check(not pcall(function() RecoveryLayoutModel.compute(0, 302, "Choice") end), "layout model must reject invalid safe-area dimensions")
	check(not pcall(function() RecoveryLayoutModel.compute(705, 302, "Unknown" :: any) end), "layout model must reject unknown terminal modes")
	for _, presentation in PhaseThreeConfig.SourcePresentation do
		check(type(presentation.segment) == "string" and type(presentation.tone) == "string", "each source needs a scannable segment and tone")
	end

	-- Audio is a bounded, auditable support layer, not imported identity art.
	local audioAssetCount = 0
	for _, asset in AudioCatalog.Assets do
		audioAssetCount += 1
		check(asset.creator == "ProSoundEffects" and asset.classification == "temporary_supporting_audio", "audio creator and temporary classification must be recorded")
		check(string.match(asset.soundId, "^rbxassetid://%d+$") ~= nil and string.find(asset.listing, asset.assetId, 1, true) ~= nil, "audio ID and listing must cross-reference")
	end
	check(audioAssetCount == 6, "the vertical slice must keep the audited audio set small")

	-- Source UI facts are derived from immutable server definitions.
	local guarantee = SalvageGuaranteeService.createState()
	local describedAll = RecoverySourceViewService.describeAll(WreckPoolRegistry, guarantee, 3)
	check(describedAll.ok and #describedAll.value == 3, "all three Phase 2 sources must be exposed")
	check(describedAll.value[1].poolId == "municipal_tow_load" and describedAll.value[3].poolId == "collector_recovery", "source presentation must order by real cost")
	for _, source in describedAll.value do
		check(math.abs(sumOdds(source.rarityOdds) - 100) < 0.01, "server-derived rarity odds must total 100 percent")
		check(source.severeDamagePercent >= 0 and source.missingPartPercent >= 0 and source.rarePartPercent >= 0, "risk facts must be real bounded server percentages")
		check(type(source.segment) == "string" and type(source.tone) == "string", "source view must carry its configured interface segment and tone")
		check(source.guarantee.recoveriesRemaining == source.guarantee.rareAfterRecoveries, "fresh guarantee display must derive from counter state")
	end
	local changedMunicipal = copy(WreckPoolRegistry.byId.municipal_tow_load)
	changedMunicipal.trimWeights[1].weight = 50
	changedMunicipal.trimWeights[2].weight = 25
	changedMunicipal.trimWeights[3].weight = 25
	local changedDescription = RecoverySourceViewService.describe(changedMunicipal, guarantee, 3)
	check(changedDescription.ok and changedDescription.value.rarityOdds[1].percent == 50, "UI odds must change when server configuration changes")
	check(changedDescription.value.rarityOdds[3].percent == 25, "UI Rare odds must not be hard-coded separately")
	local lockedDescription = RecoverySourceViewService.describe(WreckPoolRegistry.byId.collector_recovery, guarantee, 1)
	check(lockedDescription.ok and not lockedDescription.value.accessible, "source access must be server-derived")
	local presentationState = {
		cash = PhaseThreeConfig.InitialCash,
		intake = nil,
		storage = { used = 0, capacity = 1 },
		presentation = { stage = "Idle" },
	}
	local municipalModel = RecoveryInterfaceModel.source(describedAll.value[1], presentationState, false)
	check(municipalModel.available and string.find(municipalModel.actionLabel, municipalModel.priceText, 1, true) ~= nil, "available source CTA must include the server-derived cost")
	check(municipalModel.upgradedChance >= municipalModel.rareChance and municipalModel.rareChance >= 0, "source model must aggregate rarity tiers monotonically")
	check(municipalModel.severeDamageChance == describedAll.value[1].severeDamagePercent, "presentation risk must remain derived from the server view")
	local occupiedState = copy(presentationState)
	occupiedState.intake = { vehicleInstanceId = "occupied" }
	local occupiedModel = RecoveryInterfaceModel.source(describedAll.value[1], occupiedState, false)
	check(not occupiedModel.available and occupiedModel.actionLabel == "CLEAR INTAKE FIRST", "occupied intake must disable the presentation CTA")
	local recoveringModel = RecoveryInterfaceModel.source(describedAll.value[1], occupiedState, true)
	check(not recoveringModel.available and recoveringModel.actionLabel == "RECOVERY IN PROGRESS", "an awarded intake must still report the active reveal before disposition")
	local poorState = copy(presentationState)
	poorState.cash = 0
	local poorModel = RecoveryInterfaceModel.source(describedAll.value[1], poorState, false)
	check(not poorModel.available and string.find(poorModel.actionLabel, "NEED", 1, true) ~= nil, "insufficient cash must explain the gap")
	local lockedModel = RecoveryInterfaceModel.source(lockedDescription.value, presentationState, false)
	check(not lockedModel.available and lockedModel.actionLabel == "SOURCE LOCKED", "server access locks must remain clear in the interface model")
	local hudModel = RecoveryInterfaceModel.hud(presentationState)
	check(hudModel.cashText == "$6,500" and hudModel.storageText == "0 / 1" and hudModel.storageAvailable, "HUD model must format authoritative state without mutation")
	local intakeModel = RecoveryInterfaceModel.intake({
		storage = { used = 0, capacity = 1 },
		intake = {
			vehicleDisplayName = "Ironclad Mule",
			rarityTier = "Rare",
			conditionBandId = "Worn",
			visualFamily = PhaseThreeConfig.VisualFamilies[4],
			trimDefinitionId = "ironclad_mule_workhorse_trim",
			estimatedMinimum = 2_250,
			estimatedMaximum = 3_900,
			quickSellOffer = 1_850,
		},
	})
	check(intakeModel ~= nil and intakeModel.hasCapacity and intakeModel.estimatedRange == "$2,250 – $3,900", "intake model must present the server appraisal range")
	check(intakeModel ~= nil and intakeModel.sellLabel == "SELL NOW  ·  $1,850", "intake choice must present the exact server offer")

	-- The generic endpoint accepts only narrow intents and never economic facts.
	check(RemoteIntentValidator.validate("request_experience_state", {}).ok, "state request must accept an empty payload")
	check(RemoteIntentValidator.validate("view_recovery_source", { poolId = "municipal_tow_load" }).ok, "source view intent must validate")
	check(RemoteIntentValidator.validate("request_crane_recovery", startRequest(OP_RECOVERY_A, "municipal_tow_load")).ok, "recovery intent must accept only operation, pool, and motion preference")
	local injectedRecovery = startRequest(OP_RECOVERY_A, "municipal_tow_load")
	injectedRecovery.price = 1
	check(RemoteIntentValidator.validate("request_crane_recovery", injectedRecovery).code == ErrorCodes.VALIDATION_FAILED, "client price injection must fail")
	local seedInjection = startRequest(OP_RECOVERY_A, "municipal_tow_load")
	seedInjection.seed = 1
	check(RemoteIntentValidator.validate("request_crane_recovery", seedInjection).code == ErrorCodes.VALIDATION_FAILED, "client seed injection must fail")
	local rewardInjection = startRequest(OP_RECOVERY_A, "municipal_tow_load")
	rewardInjection.rarity = "Legendary"
	check(RemoteIntentValidator.validate("request_crane_recovery", rewardInjection).code == ErrorCodes.VALIDATION_FAILED, "client rarity injection must fail")
	check(RemoteIntentValidator.validate("request_crane_recovery", { operationId = OP_RECOVERY_A, poolId = "municipal_tow_load" }).code == ErrorCodes.VALIDATION_FAILED, "motion preference must be explicit")
	check(RemoteIntentValidator.validate("request_reveal_skip", { recoveryOperationId = OP_RECOVERY_A }).ok, "skip intent must identify only the committed recovery")
	check(RemoteIntentValidator.validate("request_store_vehicle", dispositionRequest(OP_STORE_A, OP_RECOVERY_A)).ok, "Store intent must validate")
	local storePrice = dispositionRequest(OP_STORE_A, OP_RECOVERY_A)
	storePrice.value = 999_999
	check(RemoteIntentValidator.validate("request_store_vehicle", storePrice).code == ErrorCodes.VALIDATION_FAILED, "Store cannot submit value or ownership")
	check(RemoteIntentValidator.validate("request_quick_sell_vehicle", dispositionRequest(OP_SELL_A, OP_RECOVERY_A)).ok, "Quick Sell intent must validate")
	local sellAmount = dispositionRequest(OP_SELL_A, OP_RECOVERY_A)
	sellAmount.amount = 999_999
	check(RemoteIntentValidator.validate("request_quick_sell_vehicle", sellAmount).code == ErrorCodes.VALIDATION_FAILED, "Quick Sell cannot submit an amount")
	check(RemoteIntentValidator.validate("request_property_upgrade", { operationId = OP_UPGRADE_A, upgradeId = "exterior_storage_expansion" }).ok, "upgrade intent must validate")
	local upgradeCost = { operationId = OP_UPGRADE_A, upgradeId = "exterior_storage_expansion", cost = 1 }
	check(RemoteIntentValidator.validate("request_property_upgrade", upgradeCost).code == ErrorCodes.VALIDATION_FAILED, "upgrade cost injection must fail")
	check(RemoteIntentValidator.validate("missing_intent", {}).code == ErrorCodes.NOT_FOUND, "unknown intents must fail closed")

	local securityClock = 10
	local security = RemoteSecurityService.new(function() return securityClock end)
	local secured = security:validateIntent({ userId = 123 }, "request_crane_recovery", startRequest(OP_RECOVERY_A, "municipal_tow_load"), {
		authorize = function() return true end,
		validateState = function() return true end,
		validateContext = function() return true end,
	})
	check(secured.ok, "authorized recovery intent must pass the shared security boundary")
	check(security:validateIntent({ userId = 0 }, "request_experience_state", {}).code == ErrorCodes.UNAUTHORIZED, "invalid player context must fail")
	local contextRejected = security:validateIntent({ userId = 124 }, "request_crane_recovery", startRequest(OP_RECOVERY_B, "municipal_tow_load"), {
		validateContext = function() return false end,
	})
	check(contextRejected.code == ErrorCodes.VALIDATION_FAILED, "server proximity/context rejection must fail")
	local stateRejected = security:validateIntent({ userId = 125 }, "request_crane_recovery", startRequest(OP_RECOVERY_C, "municipal_tow_load"), {
		validateState = function() return false end,
	})
	check(stateRejected.code == ErrorCodes.INVALID_STATE, "occupied shared lot state must fail")
	securityClock += 10

	-- Result commits before reveal, then presentation can only reveal that record.
	local experience, sink, seedCalls = makeExperience()
	check(experience:beginSession(123, SESSION_A).ok, "development-memory session must begin")
	local opening = experience:terminalOpened(123)
	check(opening.ok and opening.value.cash == 20_000 and #opening.value.sources == 3, "terminal state must contain safe balance, capacity, and source views")
	check(experience:viewSource(123, "collector_recovery").ok, "accessible source view must succeed")
	local cashBefore = opening.value.cash
	local started = experience:startRecovery(123, startRequest(OP_RECOVERY_A, "municipal_tow_load"))
	check(started.ok, "authorized Municipal recovery must commit")
	check(seedCalls() == 1, "server seed source must be called exactly once")
	check(started.value.state.cash == cashBefore - WreckPoolRegistry.byId.municipal_tow_load.baseCost, "real server cost must mutate balance exactly once")
	check(started.value.state.presentation.stage == RecoveryPresentationTypes.Stages.Committed, "presentation cannot begin before committed state")
	check(started.value.commit.state == "InTransit", "committed vehicle must already be owned and in transit")
	check(started.value.commit.visualFamily.classification == "PROTOTYPE VISUAL FAMILY", "temporary visual art must be labeled to the client")
	check(started.value.commit.generationSeed == nil and started.value.commit.partRecords == nil, "client view must not expose server seed or collectible records")
	local transaction = experience:getRecoveryTransaction(OP_RECOVERY_A)
	check(transaction.ok and transaction.value.status == TransactionTypes.Statuses.Committed, "recovery transaction must commit before reveal call")
	local immutableRecovery = experience:getCommittedRecovery(OP_RECOVERY_A)
	check(immutableRecovery.ok and immutableRecovery.value.vehicleRecord.ownerUserId == 123, "committed immutable result must retain server ownership")
	local immutableVehicleId = immutableRecovery.value.vehicleRecord.uid
	local immutableFloat = immutableRecovery.value.overallFloat
	local mutationAllowed = pcall(function() immutableRecovery.value.overallFloat = 0 end)
	check(not mutationAllowed, "committed result must be deeply immutable")

	local reveal = experience:beginReveal(123, OP_RECOVERY_A)
	check(reveal.ok and reveal.value.state.presentation.stage == RecoveryPresentationTypes.Stages.Revealing, "reveal begins only from committed state")
	local skipped = experience:requestSkip(123, OP_RECOVERY_A)
	check(skipped.ok and skipped.value.presentation.skipRequested, "skip must alter presentation preference only")
	check(experience:requestSkip(123, OP_RECOVERY_B).code == ErrorCodes.NOT_FOUND, "skip cannot target another recovery")
	local delivery = experience:beginDelivery(123, OP_RECOVERY_A)
	check(delivery.ok and delivery.value.state.presentation.stage == RecoveryPresentationTypes.Stages.Delivering, "delivery follows reveal")
	local afterAnimation = experience:getCommittedRecovery(OP_RECOVERY_A)
	check(afterAnimation.value.vehicleRecord.uid == immutableVehicleId and afterAnimation.value.overallFloat == immutableFloat, "animation and skip cannot modify or reroll reward")
	local duplicateBusy = experience:startRecovery(123, startRequest(OP_RECOVERY_B, "insurance_recovery"))
	check(duplicateBusy.code == ErrorCodes.INVALID_STATE and seedCalls() == 1, "duplicate activation while delivery is busy must not roll")
	local recoveredPresentation = experience:recoverPresentation(123, OP_RECOVERY_A)
	check(recoveredPresentation.ok and recoveredPresentation.value.presentationRecovered, "interrupted presentation must recover")
	check(recoveredPresentation.value.state.presentation.stage == RecoveryPresentationTypes.Stages.AwaitingDisposition, "presentation failure must still land at disposition")
	check(recoveredPresentation.value.commit.vehicleId == immutableVehicleId, "presentation recovery must preserve exact vehicle identity")
	check(experience:completeDelivery(123, OP_RECOVERY_A).code == ErrorCodes.INVALID_STATE, "late animation callback must not complete twice")

	local replayedRecovery = experience:startRecovery(123, startRequest(OP_RECOVERY_A, "municipal_tow_load"))
	check(replayedRecovery.ok and replayedRecovery.replayed and replayedRecovery.value.commit.vehicleId == immutableVehicleId, "replay must return exact committed intake result")
	check(seedCalls() == 1 and replayedRecovery.value.state.cash == started.value.state.cash, "replay must not reroll or charge again")
	check(experience:startRecovery(123, startRequest(OP_RECOVERY_A, "collector_recovery")).code == ErrorCodes.CONFLICT, "operation replay with changed pool must fail")

	-- Store consumes capacity, is replay-safe, and clears intake for another pull.
	local stored = experience:storeVehicle(123, dispositionRequest(OP_STORE_A, OP_RECOVERY_A))
	check(stored.ok and stored.value.disposition == "Stored" and stored.value.slotIndex == 1, "Store must assign first project position")
	check(stored.value.state.storage.used == 1 and stored.value.state.presentation.stage == RecoveryPresentationTypes.Stages.Idle, "Store consumes capacity and clears presentation")
	local storedReplay = experience:storeVehicle(123, dispositionRequest(OP_STORE_A, OP_RECOVERY_A))
	check(storedReplay.ok and storedReplay.replayed and storedReplay.value.state.storage.used == 1, "Store replay cannot duplicate storage")
	check(experience:quickSellVehicle(123, dispositionRequest(OP_STORE_A, OP_RECOVERY_A)).code == ErrorCodes.CONFLICT, "Store operation ID cannot be reused for Quick Sell")

	-- Second recovery works without restarting Play; occupied storage rejects Store but not Quick Sell.
	local second = experience:startRecovery(123, startRequest(OP_RECOVERY_B, "insurance_recovery"))
	check(second.ok and second.value.state.recoveryCount == 2, "second recovery must start in the same server session")
	check(seedCalls() == 2 and sink:count("second_recovery_started") == 1, "second recovery must roll once and emit approved analytics")
	check(experience:beginReveal(123, OP_RECOVERY_B).ok and experience:beginDelivery(123, OP_RECOVERY_B).ok, "second presentation must advance")
	local secondDelivered = experience:completeDelivery(123, OP_RECOVERY_B)
	check(secondDelivered.ok and secondDelivered.value.state.presentation.stage == "AwaitingDisposition", "second vehicle must reach intake disposition")
	local fullStore = experience:storeVehicle(123, dispositionRequest(OP_STORE_B, OP_RECOVERY_B))
	check(fullStore.code == ErrorCodes.INVALID_STATE and secondDelivered.value.state.storage.used == secondDelivered.value.state.storage.capacity, "occupied storage must reject Store")
	local balanceBeforeSale = secondDelivered.value.state.cash
	local expectedSale = secondDelivered.value.commit.quickSellOffer
	local sold = experience:quickSellVehicle(123, dispositionRequest(OP_SELL_A, OP_RECOVERY_B))
	check(sold.ok and sold.value.amount == expectedSale, "Quick Sell value must come from committed server result")
	check(sold.value.state.cash == balanceBeforeSale + expectedSale and sold.value.state.intake == nil, "Quick Sell must award once and clear intake")
	local saleReplay = experience:quickSellVehicle(123, dispositionRequest(OP_SELL_A, OP_RECOVERY_B))
	check(saleReplay.ok and saleReplay.replayed and saleReplay.value.state.cash == sold.value.state.cash, "Quick Sell replay must not duplicate currency")

	-- Exactly one property upgrade mutates both cash and capacity idempotently.
	local preUpgrade = experience:getState(123).value
	local upgraded = experience:purchaseUpgrade(123, { operationId = OP_UPGRADE_A, upgradeId = PhaseThreeConfig.Upgrade.upgradeId })
	check(upgraded.ok and upgraded.value.owned, "approved property upgrade must purchase")
	check(upgraded.value.state.cash == preUpgrade.cash - PhaseThreeConfig.Upgrade.cost, "upgrade must charge authoritative development cost")
	check(upgraded.value.state.storage.capacity == 2, "upgrade must add exactly one visible storage position")
	local upgradeReplay = experience:purchaseUpgrade(123, { operationId = OP_UPGRADE_A, upgradeId = PhaseThreeConfig.Upgrade.upgradeId })
	check(upgradeReplay.ok and upgradeReplay.replayed and upgradeReplay.value.state.cash == upgraded.value.state.cash, "upgrade replay must not charge or expand twice")
	local secondUpgrade = experience:purchaseUpgrade(123, { operationId = OP_UPGRADE_B, upgradeId = PhaseThreeConfig.Upgrade.upgradeId })
	check(secondUpgrade.code == ErrorCodes.INVALID_STATE, "a second property expansion must reject")

	-- Reduced motion is presentation-only and storage expansion enables another stored result.
	local third = experience:startRecovery(123, startRequest(OP_RECOVERY_C, "collector_recovery", true))
	check(third.ok and third.value.state.presentation.reducedMotion, "reduced-motion preference must be retained in presentation state")
	local thirdVehicleId = third.value.commit.vehicleId
	check(experience:beginReveal(123, OP_RECOVERY_C).ok and experience:beginDelivery(123, OP_RECOVERY_C).ok and experience:completeDelivery(123, OP_RECOVERY_C).ok, "reduced-motion path must preserve the authoritative lifecycle")
	check(experience:getCommittedRecovery(OP_RECOVERY_C).value.vehicleRecord.uid == thirdVehicleId, "reduced motion cannot alter reward identity")
	local storedSecondSlot = experience:storeVehicle(123, dispositionRequest(OP_STORE_C, OP_RECOVERY_C))
	check(storedSecondSlot.ok and storedSecondSlot.value.slotIndex == 2 and storedSecondSlot.value.state.storage.used == 2, "expanded exterior slot must store a second project")

	-- Insufficient cash and locked sources fail without a seed, charge, or record.
	local poorExperience, _, poorSeedCalls = makeExperience(100, 3)
	check(poorExperience:beginSession(456, SESSION_B).ok, "poor development session must begin")
	local poorStart = poorExperience:startRecovery(456, startRequest(OP_RECOVERY_D, "municipal_tow_load"))
	check(poorStart.code == ErrorCodes.UNAUTHORIZED and poorSeedCalls() == 0, "insufficient cash must reject before rolling")
	check(poorExperience:getState(456).value.cash == 100, "rejected recovery must not mutate cash")
	local lockedExperience, _, lockedSeedCalls = makeExperience(20_000, 1)
	check(lockedExperience:beginSession(789, SESSION_B).ok, "tier-one development session must begin")
	check(lockedExperience:startRecovery(789, startRequest(OP_RECOVERY_D, "collector_recovery")).code == ErrorCodes.UNAUTHORIZED and lockedSeedCalls() == 0, "locked source must reject before rolling")

	-- Malformed direct service payloads and presentation order fail closed.
	local directBad = { operationId = OP_RECOVERY_D, poolId = "municipal_tow_load", reducedMotion = false, ownerUserId = 123 }
	check(experience:startRecovery(123, directBad).code == ErrorCodes.VALIDATION_FAILED, "direct service cannot accept client ownership")
	check(experience:beginReveal(123, OP_RECOVERY_D).code == ErrorCodes.NOT_FOUND, "presentation cannot begin for an uncommitted operation")
	check(not RecoveryPresentationTypes.canTransition("Idle", "Delivering"), "presentation state machine must forbid skipping commit and reveal")
	check(RecoveryPresentationTypes.canTransition("Delivering", "AwaitingDisposition"), "delivery recovery transition must be explicit")

	-- The approved analytics dictionary is exercised only through the memory sink.
	for _, eventName in {
		"terminal_opened", "recovery_source_viewed", "recovery_started", "recovery_committed",
		"reveal_started", "reveal_skipped", "reveal_completed", "crane_delivery_started",
		"crane_delivery_completed", "vehicle_stored", "vehicle_quick_sold",
		"second_recovery_started", "property_upgrade_purchased",
	} do
		check(AnalyticsConfig.EventVersions[eventName] == 1 and AnalyticsConfig.PropertySchemas[eventName] ~= nil, "Phase 3 analytics event must be versioned and schema-bound")
	end
	check(sink:count("recovery_committed") == 3, "every successful recovery must emit one commit event")
	check(sink:count("vehicle_stored") == 2 and sink:count("vehicle_quick_sold") == 1, "disposition analytics must match successful transactions")
	check(sink:count("property_upgrade_purchased") == 1, "upgrade replay must not duplicate analytics")
	check(experience:getAnalyticsFailureCount() == 0, "all development-memory analytics events must validate")

	return checks
end

return table.freeze(PhaseThreeCraneVerticalSliceTest)
