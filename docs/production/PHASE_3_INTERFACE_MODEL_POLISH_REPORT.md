# Phase 3 Interface Model Polish Report

## Status

**TECHNICAL PASS - OWNER VISUAL/FEEL REVIEW PENDING.** This work is isolated on `codex/phase-3-interface-model-polish`, stacked on the still-draft Phase 3 crane branch. It must not merge ahead of PR #5 or substitute for the owner's full Phase 3 playtest.

## Scope

Build `0.5.1-phase-3-interface-model-polish` converts the existing functional crane UI into a clearer, more game-facing interface without changing the authoritative recovery loop. It deliberately does not add restoration, inspection, persistence, commerce, auctions, towing, multiplayer, a production map, a second production vehicle family, or new remote endpoints.

## Design Direction

The pass preserves Junkyard Empire's charcoal, steel, paper, orange, technical-blue, and restrained rarity language. It applies the useful traits seen across successful Roblox experiences—sparse gameplay HUD, one obvious action, readable mobile hierarchy, generous touch targets, fast feedback, and adaptive layouts—without copying another game's assets, exact composition, branding, or generic simulator effects.

The design review was evidence-led: the existing Phase 3 runtime was captured first, the UI was compared against Roblox mobile/adaptive guidance and current successful-game patterns, and the implementation was recaptured at target device sizes after each material correction.

## Implementation

- `RecoveryInterfaceModel` converts the bounded server view into frozen, testable HUD, supplier, CTA, odds, risk, guarantee, appraisal, storage, and disposition presentation data.
- `RecoverySourceViewService` now carries configured supplier segment and tone metadata with the existing server-derived odds and risks. No price, result, ownership, or value is supplied by the client.
- `VehicleViewportRenderer` builds five reusable primitive 3D vehicle families inside `WorldModel`/`ViewportFrame` scenes with deterministic paint, glass, wheels, lights, trim, patina, and rough-condition damage cues.
- The terminal now uses a numbered source -> reveal -> decision flow, stronger information hierarchy, input hints, compact source cards, an obscured pre-commit 3D preview, real 3D reel candidates, rarity color, and an appraisal-versus-guaranteed-offer disposition.
- Desktop keeps a simultaneous three-column decision view. Compact landscape layouts stack the same surfaces and automatically move the scroll position to the 3D reveal after the server commit.
- The HUD sits below Roblox-reserved top controls and adapts its objective/cash/storage widths. Primary controls meet the 48-pixel tap-target floor.
- Mouse, keyboard, controller, and touch presentation use distinct focus behavior. Touch no longer receives a stale keyboard focus rectangle during the reel.
- Spawn now begins close to and facing the crane terminal, improving first-loop direction while leaving the runtime-only map scope unchanged.

## Authority and Security

The server remains authoritative for source access, cost, cash, odds, risk, guarantee state, recovery result, vehicle identity, condition, valuation, ownership, and disposition. The presentation model formats only the bounded server response. This slice adds zero remotes and changes no transaction, ownership, generation, persistence, analytics-dispatch, or anti-exploit boundary.

Diff scans found no new debug prints, warnings, TODO/FIXME markers, numeric `require`, dynamic code, DataStore access, Marketplace/commerce access, HTTP mutation, hard-coded user authority, `RemoteEvent`, or `RemoteFunction` creation.

## Automated Validation

- Foundation baseline: 14
- Phase 0 contracts: 90
- Phase 1 core domain: 64
- Master foundation: 313
- Phase 2 probability/economy: 142
- Phase 3 crane and interface: 153
- Real Studio server total: **776/776 passed**
- Unexpected project warnings: **0**
- Unexpected project errors: **0**
- Rojo build: passed
- Rojo sourcemap: passed
- Deterministic filesystem source mapping: passed
- Mapped Luau scripts: 103

The final generated validation place was `tmp/interface-model-polish-release-qa.rbxlx`, SHA-256 `3105A1E505B40EFB92A65385B958EC2263346A988587B71B2C4A234CD9C5E574`.

## Visual Device Validation

The game is landscape-only (`StarterGui.ScreenOrientation = LandscapeSensor`). The runtime `ScreenGui` uses device-safe insets.

| Target | Native profile | Effective camera viewport | Result |
|---|---:|---:|---|
| Studio desktop | default | 2092 x 1132 | Full three-column terminal, 3D hidden-result preview, risk/odds panel, and action bar fit without overlap. |
| iPhone 17 Pro landscape | 874 x 402 | 749 x 361 | HUD values remain complete; supplier selection, cost/risk summary, auto-centered 3D reel, and model-backed disposition remain readable and tappable. |
| Samsung Galaxy A06 landscape | 800 x 360 | 705 x 338 | Low-height compact source and reveal views remain usable; the reel prioritizes vehicle imagery and the action remains continuously reachable. |

Studio Device Simulator was reset to `default` with landscape orientation after validation.

## Issues Found and Corrected During Visual QA

1. The first compact HUD made `$6,500` and `0 / 1` clip. Compact HUD width and objective allocation are now computed together.
2. A committed intake temporarily displayed `CLEAR INTAKE FIRST` during the reel. Active recovery now takes precedence until disposition.
3. Keyboard selection stayed attached to an off-screen source card after compact auto-scroll, drawing a large focus rectangle over the reveal. The reveal now clears stale selection, and touch surfaces do not force keyboard focus.
4. The compact layout initially left the reveal below the fold. It now scrolls to the incoming-recovery stage immediately after the server commit.
5. The iPhone disposition initially hid the new 3D model. Modern landscape phones now retain a reduced-height preview when width and height allow it; narrower/shorter profiles fall back to the text-first disposition.
6. Spawn was in range of several yard interactions but did not clearly favor the terminal. It now faces and begins nearer to the intended first interaction.

## Source Control Evidence

- Base branch: `codex/phase-3-crane-vertical-slice`
- Base commit: `4c25ff6093f15c638ef21e772b8107171bb9275e`
- Controlled branch: `codex/phase-3-interface-model-polish`
- Validated implementation commit: `3db97f71b26a75415fa584e71cc1341ba2518ce5`
- PR #5 remained draft and unmodified.
- The production Roblox experience was not published or mutated.

## Known Limitations

- The five UI models are intentional replacement-quality fictional proxies, not a final vehicle-art catalog.
- The screen pass improves clarity and anticipation but cannot establish fun, result desirability, or pull-again motivation without the owner's natural playtest.
- Device Simulator validates layout, not physical-device thermal/performance behavior or thumb comfort.
- Tablet and controller layout inherit the validated adaptive/controller contracts but were not re-run in this refinement pass; PR #5 retains its controller evidence.
- The bounded Store/Sell decision remains mechanically shallow until later discovery/restoration work is approved.

## Owner Review

Run `PHASE_3_INTERFACE_MODEL_POLISH_OWNER_REVIEW.md`, then complete the original `PHASE_3_OWNER_PLAYTEST.md`. Report `Accept UI` or `Revise UI` for this refinement and keep the full Phase 3 verdict as `Merge`, `Revise`, or `Reject`.
