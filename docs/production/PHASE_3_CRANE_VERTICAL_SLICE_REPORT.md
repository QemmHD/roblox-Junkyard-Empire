# Phase 3 Crane Recovery Vertical Slice Report

## Current Objective

Prove the first exciting, repeatable player-facing crane recovery loop without expanding into restoration, real persistence, commerce, final content, or a production map. Phase 3 is allowed to close only after both the clean technical gate and the owner's subjective playtest verdict.

## What Phase 2 Systems Were Reused

The Phase 2 pool registry, weighted selection, deterministic RNG namespaces, float/part generation, recovery materialization, rarity/history separation, preliminary valuation, guarantee counters, `RecoveryService`, transaction boundary, and immutable `RecoveryResult` remain authoritative. Phase 3 composes them; it does not duplicate their odds or generation.

## Implementation

Build `0.5.0-phase-3-crane-vertical-slice` adds 16 new mapped scripts and updates 13 existing contracts/tests for 101 total scripts. The server commits a Phase 2 result before `Committed -> Revealing -> Delivering -> AwaitingDisposition`. Client code receives only a bounded view and requests exact intent.

## Terminal

The project-authored primitive terminal has a heavy corroded enclosure, screen, depressed activation button, warning lamp/light, speaker grille, bolts, conduit, mounting plinth, identity plate, signage, and contextual E/touch/controller-X prompt. It is a runtime hero object, not a Creator Store model.

## UI Design System

`InterfaceTokens` defines the charcoal/steel/paper/orange/green/red/blue palette, fonts, spacing, radii, and timing. Desktop follows source/reel/intelligence/action columns; compact layouts stack and scroll. Selection, pressed, disabled, touch-safe, gamepad-focus, toast, cost, cash, storage, risk, odds, and guarantee states share the same industrial language.

## Recovery Reveal

Municipal, Insurance, and Collector views are derived from real server configuration. The server result is committed before the reel. First/repeat targets are 5.8/4.8 seconds; Skip unlocks at 1.6 seconds; reduced motion uses 0.35 seconds. Cosmetic near misses cannot reroll. Lock copy now separates the real Ironclad Mule result from the temporary visual proxy.

## Crane System

One shared 122-stud gantry spans an obscured pickup zone and player intake. It includes four legs/footings, crossbeams, rails/braces, trolley, motor housing/wheels, cable, hook, warning/motor/chain audio, identity signage, and camera markers. The authoritative world controller, not the client, drives the cargo path.

## Delivery Sequence

The proxy is prepared hidden, revealed after result lock, lifted, transported, lowered, bounced through three controlled contact steps, settled at a deterministic intake transform, followed by a 20-particle dust burst and restrained impact cues. All cargo/crane parts remain anchored. Preparation or animation failure invokes the safe-placement recovery path for the same committed result.

## Player Lot

The functional plot contains spawn approach, terminal, intake/drop pad, starter hangar/project position, exterior storage area, grounded Quick Sell office, contractor blueprint board, signage, fencing, service surfaces, and visible routes. Only this plot is functional.

## Map Blockout

Five simplified future plot shells surround the functional plot for approximately six total lots around a central salvage mountain and shared crane/service-road landmark. Asphalt, gravel, oil stains, puddles, fences, tires, pallets, drums, utility poles, fans, steam, scrap layers, compressed cubes, lighting, haze, and signage provide foreground/midground/background density without a full map.

## Garage/Hangar

The starter `MULEWORKS // BAY 01` hangar includes a project bay, lift posts/arms, workbench, shelving, parts bins, office divider/window, work lights, roof/walls, and clear expansion relationship. It remains replacement-quality primitive art but reads as a personal work home rather than an empty box.

## Property Upgrade

Exactly one replay-safe `Exterior Storage Expansion` is implemented for 2,200 development cash. It changes capacity from 1 to 2 and physically builds a concrete pad, four-post shelter, roof, work lights, and `EXTERIOR STORAGE // 02` sign. It is purchased through a blueprint board, not a tycoon pad.

## Quick Sell / Store

Store checks server capacity, assigns the same committed vehicle to project storage, consumes a slot, moves the proxy, and confirms ownership. Quick Sell uses the server's Phase 2 value, awards development-memory cash once, fades/removes the intake proxy, and clears the loop. Both use new operation IDs and replay-safe transactions; the client supplies no amount, ownership, or result.

## Community Asset Manifest

No community visual asset, model, mesh, texture, decal, script, UI kit, logo, vehicle, or plugin was imported. All core identity surfaces are project-authored primitives. Five fictional vehicle shapes are explicitly temporary prototype visuals. See `PHASE_3_COMMUNITY_ASSET_MANIFEST.md`.

## Audio Provenance

Six ID-only free Creator Store audio references from established creator `ProSoundEffects` support 15 restrained cues. No package/model/script was imported. IDs, listings, purposes, audit results, and temporary classification are recorded in the asset manifest and `LICENSES.md`; bespoke/owned production replacement or explicit approval remains required.

## Automated Test Counts

- Foundation baseline: 14
- Phase 0 technical contracts: 90
- Phase 1 core-domain: 64
- Master Phase 1 foundation: 313
- Phase 2 probability/economy: 142
- Phase 3 crane vertical slice: 133
- Real Studio server total: **756/756 passed**
- Phase 2 simulations retained: 300,000 recovery blueprints plus the separate 100,000 weighted-selection fixture.

Phase 3 coverage includes exact/malformed intents, access/balance, commit-before-animation, reward immutability, replay/conflict/duplicate/occupied intake, Store, Quick Sell, balance, second recovery, interruption recovery, upgrade/replay, reduced-motion state, analytics, proxy labeling, UI tokens, audio catalog, and scope flags.

## Manual Studio Scenarios

- Exercised Municipal, Insurance, and Collector source views/commits against server-derived costs, odds, risks, and guarantee information.
- Completed the unskipped first reveal, skipped repeat reveal, crane travel/landing, Store, Quick Sell, second recovery, visible upgrade, insufficient-cash rejection, occupied intake/storage behavior, and repeat loop without restarting Play.
- Closed the terminal during an active sequence; delivery continued and the committed result remained intact.
- Reset during an active committed sequence; the same recovery survived, cash was charged once, and disposition recovered after respawn.
- Repeated activation/replay paths produced no duplicate vehicle, charge, reward, or reroll.
- Common presentation was observed live; rare-tier presentation and extreme scenario behavior are deterministic Studio-test coverage and still need the owner's natural-play judgment.
- Final desktop and controller-started runs each ended with the expected 756-test runtime line and no unexpected Output entry.

## Mobile / Controller Validation

Studio Device Emulator used iPhone XR landscape with an effective 801 x 392 camera viewport. The prompt rendered in touch mode; the stacked terminal fit through scrolling; actual touch clicks activated recovery and Quick Sell; cash changed 6,500 -> 5,350 -> 5,941 and intake cleared. The UI displayed actual `IRONCLAD MULE` separately from `PROTOTYPE VISUAL // RAILBIRD SPORT`.

The automation bridge could not hold the touch proximity prompt long enough to open it, so the modal was exposed by a Play-only visibility diagnostic for layout before actual touch buttons were exercised. No source/saved object was changed.

Studio Controller Emulator reported one connected gamepad. Real virtual Button A changed last input to Gamepad1 and the world prompt switched from E to X. Because the automation bridge could not hold X for the prompt's production 0.2 seconds, HoldDuration was changed to 0 only in that Play session. Real X then opened the terminal, D-pad moved focus Municipal -> Insurance -> Collector -> Activate, and real A committed a recovery. The change vanished on Stop. Reduced-motion behavior passed automated tests but was not manually toggled at the OS level.

## Performance

The final runtime world measured 481 descendants, 403 BaseParts, 3 prompts, 2 particle emitters, 0 constraints, and **0 unanchored BaseParts**. The ScreenGui measured 92 descendants / 53 GuiObjects. Fan/lamp ambient motion shares one inexpensive client connection; steam rate is 2; landing emits only 20 particles. Studio process memory is not treated as a device metric. Phone frame time, tablet, and ultrawide performance still require owner/device observation.

## Warnings / Errors

- Final real Studio Play: 756/756.
- Unexpected warnings: 0.
- Unexpected errors: 0.
- Runtime endpoints: exactly one approved RemoteFunction and one server-to-client RemoteEvent; both required by UI and both absent after Stop.
- Edit-mode Workspace after final stop: Camera, SpawnLocation, Terrain, Baseplate only.
- Saved Phase 3 runtime world/remotes: absent.
- DataStore, commerce, live analytics dispatch, MessagingService/MemoryStore, HTTP post, dynamic code, numeric require, nondeterministic RNG, and secret scans: clear.

## Source Control

- PR #4 merged to `main` as `1760af753bd479d1b69f0075e7b156068b0826c9`.
- Controlled branch: `codex/phase-3-crane-vertical-slice`.
- Validated implementation commit: `1f8fa35bf14027965180772a72e7fa1bb555a933`.
- Rojo build/sourcemap: passed.
- Generated place SHA-256: `68C8BD6E2EA5FB7760B610A33C41CAF87D98AA7190F9AE1C3C9E0AD3C18E4CA5`.
- Filesystem/Studio normalized fingerprint parity: 101/101; zero missing, extra, class, length, or dual-hash differences.
- CreatorType Group; CreatorId `1072194538`; Game ID `10751983634`; Place ID `80302317643422`.
- Phase 3 must remain an unmerged draft until owner approval.

## Known Visual Weaknesses

- Vehicle families are intentionally simple primitive silhouettes; the crane carries a cosmetic proxy for the single approved Ironclad Mule definition.
- The straight cable, rigid hook, and anchored cargo path communicate the sequence but do not yet provide final chain slack, claw articulation, suspension rigging, or secondary wreck sway.
- Garage, clutter, future lots, fences, scrap, signage, and ground wear are authored replacement-grade primitives. Repetition and material scale need an art pass after the loop is approved.
- Six temporary audio files are reused across related cues; final mix, owned recordings, occlusion, and spatial sweetening are not complete.
- Phone layout is readable but information-dense. Tablet, portrait, ultrawide, and a range of physical devices have not received full visual QA.

## Known Gameplay Weaknesses

- The bounded decision is only Store versus Quick Sell; without inspection/restoration, the recovery's deeper part/history value is not yet actionable.
- Development cash, source costs, Quick Sell, capacity, and upgrade price are test balance, not production economy.
- One production family plus cosmetic proxies can reduce result identity despite explicit labeling.
- No persistence means leaving the server loses the development-memory lot. Reset recovery is covered; reconnect persistence is intentionally not.
- First-time guidance is deliberately light and the first Municipal pull is affordable rather than free; owner testing must determine whether direction and repeat motivation are sufficient.

## Exact Owner Playtest Instructions

Follow `docs/production/PHASE_3_OWNER_PLAYTEST.md` from a fresh Studio Play. Complete the unskipped Municipal first pull, Quick Sell, skipped Insurance/Collector repeat, Store, full-capacity rejection, visible upgrade, reset interruption, insufficient-cash/occupied-intake rejection, phone, and controller checks. Return nine required /5 ratings, the seven qualitative answers, input/audio comfort notes, and exactly one final verdict: Merge, Revise, or Reject.

## Phase 3 Gate Status

**TECHNICAL PASS - OWNER PLAYTEST PENDING.** All critical automated, authority, interruption, Studio Output, source parity, build, scope, and saved-pollution gates pass. Automated success does not close Phase 3. Do not merge until the owner personally plays the loop and gives an explicit `Merge` verdict.
