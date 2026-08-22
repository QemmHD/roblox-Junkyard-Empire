# Phase 3 Interface Model Polish Owner Review

This is a short visual/interaction review for the interface branch. It does not replace the complete Phase 3 owner playtest and does not authorize a live publish.

## Setup

1. Check out `codex/phase-3-interface-model-polish` at or after implementation commit `3db97f71b26a75415fa584e71cc1341ba2518ce5`.
2. Start a normal Studio Play session. Keep Output visible and stop if an unexpected project warning or error appears.
3. Test keyboard/mouse first, then use Device Simulator in landscape on a current iPhone and one small/low-end phone profile.

## Desktop Pass

1. At spawn, decide whether the objective, terminal, cash, and project capacity are legible without competing with the world.
2. Open the terminal and compare Municipal, Insurance, and Collector. Confirm their price, personality, Rare+ chance, condition risk, and guarantee are scannable before activating.
3. Activate Municipal. Watch the 3D reel and confirm it creates anticipation without suggesting that the client can reroll the server result.
4. At delivery, compare estimated market range against the guaranteed offer and decide whether Keep versus Sell is immediately understandable.
5. Repeat once with another supplier. Use mouse hover, keyboard focus, Skip, Close, Store, and Sell where available.

## Phone Pass

1. Confirm the full cash value and project-bay count are visible in the HUD.
2. Open the terminal and tap each source. Confirm the selected state and source differences remain clear without keyboard-style focus noise.
3. Activate recovery. Confirm the interface moves to the 3D reel automatically and the action/status copy remains visible.
4. Confirm Close and every primary action feel comfortably tappable.
5. On the delivered-wreck panel, confirm the vehicle model remains useful on the current iPhone profile and that the low-end profile still provides a clear text-first decision.

## Questions

Score each from 1 to 5:

- UI quality
- Information clarity
- Mobile readability
- Vehicle-model readability
- Reveal anticipation
- Supplier-choice confidence
- Keep/Sell decision clarity

Answer briefly:

- Does this feel like an intentional automotive game interface rather than a generic simulator UI?
- Does any panel feel too dense, too small, or too slow?
- Do the 3D vehicle previews improve curiosity, or do they still feel too placeholder-heavy?
- Is the distinction between server-committed result and cosmetic presentation clear?
- Which single visual or interaction change would most improve the next pull?

Finish with one UI verdict: `Accept UI` or `Revise UI`. Then complete `PHASE_3_OWNER_PLAYTEST.md` and provide the separate full Phase 3 verdict: `Merge`, `Revise`, or `Reject`.
