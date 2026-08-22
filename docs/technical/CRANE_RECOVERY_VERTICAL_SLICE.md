# Phase 3 Crane Recovery Vertical Slice

## Scope

This slice proves one repeatable player-facing loop: approach the lot terminal, choose a validated recovery source, commit the authoritative recovery, watch or skip its reveal, receive it through the controlled gantry, then Store or Quick Sell it. It includes one visible storage-capacity upgrade only.

Restoration, repair, part inventory, paint/body work, auctions, trading, player economy, production persistence, commerce, paid randomness, driving, towing, NPCs, multiple functional plots, a final map, and a final vehicle catalog remain disabled.

## Explorer mapping

```text
ReplicatedStorage
  Shared/
    Config/AudioCatalog
    Config/InterfaceTokens
    Config/PhaseThreeConfig
    Types/RecoveryPresentationTypes
    Net/IntentSchemas
    Net/RateLimits

ServerScriptService
  Server/
    PhaseThreeRuntime
    Services/DevelopmentMemoryAnalytics
    Services/PhaseThreeWorldBuilder
    Services/RecoveryExperienceService
    Services/RecoverySourceViewService
    Services/ServerSeedService
    Services/VehicleProxyFactory
    Tests/PhaseThreeCraneVerticalSliceTest

StarterPlayer
  StarterPlayerScripts
    Client/
      PhaseThreeClient
      Controllers/AudioController
      Controllers/RecoveryPresentationController
      Controllers/RecoveryUIController

Workspace (Play only)
  JunkyardEmpirePhase3Runtime [RuntimeOnly=true, ProductionMap=false]

ReplicatedStorage (Play only)
  JunkyardEmpireRemotes
    RecoveryIntent
    RecoveryState
```

## Authority and commit order

`request_crane_recovery` accepts only operation ID, pool ID, and reduced-motion preference. The server validates shape, rate, proximity, active-lot state, pool access, intake availability, and development cash. The existing Phase 2 `RecoveryService` then resolves the seed, pool result, vehicle/part records, rarity, history, preliminary value, guarantee state, charge, and transaction commit.

Only after the transaction record is Committed does Phase 3 enter `Committed -> Revealing -> Delivering -> AwaitingDisposition`. The presentation receives a bounded client view. It cannot alter the committed recovery. Reusing the same operation ID replays the same result; conflicting reuse fails.

## Reveal and temporary proxies

The first reveal targets 5.8 seconds and repeats target 4.8 seconds. Skip becomes available after 1.6 seconds. Reduced motion uses a 0.35-second reveal and disables cinematic camera motion. Near-miss cards are cosmetic presentation candidates. The locked card identifies the authoritative Ironclad Mule result separately from its clearly labeled prototype visual proxy.

The five temporary fictional silhouettes are Cinder Compact, Brassline Sedan, Foundry Coupe, Harbor Pickup, and Railbird Sport. They are not production definitions or final assets.

## Crane and recovery

The shared gantry uses an anchored rail, trolley, straight cable, and hook assembly. The server moves the hidden proxy through authored lift, travel, lowering, and landing segments. The final intake transform is deterministic. A short controlled bounce, bounded dust burst, warning/motor/chain cues, and impact cue communicate weight without handing authority to uncontrolled physics.

If preparation, animation, or a callback fails, `recoverPresentation` keeps the already-committed result and `recoverDelivery` places that same proxy at intake. Closing the terminal suppresses the optional camera only. Character respawn refreshes server state and reopens disposition when the committed delivery is ready.

## Disposition and upgrade

Store and Quick Sell each require a new operation ID plus the committed recovery operation ID. Store checks server capacity and moves the proxy to its project position. Quick Sell uses the Phase 2 server preliminary quick-sell value, adds development-memory cash, removes the proxy, and clears intake. Neither accepts client price or ownership data.

The single `exterior_storage_expansion` costs 2,200 development cash and raises capacity from one to two. Its replay-safe server transaction also builds a concrete pad, shelter, lights, and signage. No generic tycoon purchase pad is used.

## UI and input

`InterfaceTokens` centralizes the charcoal, steel, paper, safety-orange, favorable green, risk red, and technical blue palette plus spacing, radii, typography, and timing. Desktop uses the required left/source, center/reel, right/intelligence, bottom/action layout. Narrow layouts stack and scroll. Buttons expose selected, pressed, disabled, and touch-safe states; no required information is hover-only.

The world prompt uses E, touch, or controller X. `GuiService.SelectedObject` establishes gamepad focus across source/action/disposition/upgrade controls; B/Escape closes the terminal. Roblox reduced-motion preference is read on the client and carried only as a presentation preference.

## Performance contract

All 403 runtime BaseParts measured in the final gate were anchored; the slice had zero unanchored junk and zero constraints. Ambient fans and warning lamps use one inexpensive RenderStepped connection, the steam emitter rate is 2, and the landing effect emits 20 particles only on impact. The runtime world measured 481 descendants, including 3 prompts and 2 emitters; the Phase 3 ScreenGui measured 92 descendants / 53 GuiObjects. These are Studio prototype measurements, not device-frame-time certification.

## Platform boundaries

State, currency, storage, analytics, and assets exist only in development memory. `AnalyticsDispatch`, `Persistence`, `EconomyMutations`, `Monetization`, and `MultiplayerEconomy` remain false. No DataStore, MarketplaceService, MessagingService, MemoryStore, HTTP-post, dynamic require, loadstring, or nondeterministic RNG path is present.
