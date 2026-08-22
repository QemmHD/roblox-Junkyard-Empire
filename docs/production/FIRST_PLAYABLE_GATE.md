# Phase 1 - First Playable Gate

## Current bounded milestone

Build `0.1.0-core-loop-prototype` implements the first acquisition-loop proof only:

- deterministic single-family Ironclad Mule wreck generation;
- server-owned discovery and hidden-trait inspection;
- server-resolved price, cash, and one-slot acquisition decision;
- replay-safe acquisition through Candidate → Reserved → Acquired → InTransit → Stored;
- profile and vehicle ownership retained in development-only memory abstractions;
- one runtime-only primitive wreck with a sequential touch/keyboard/gamepad ProximityPrompt.

Map production, repairs, sell/keep/scrap, real DataStore persistence, commerce, public remotes, and content expansion remain out of scope for this milestone.

## Build order

1. Reference vehicle: Ironclad Mule compact pickup, healthy/dirty/worn/repaired states, stable chassis, safe spawn/reset/despawn.
2. Deterministic vehicle definition and generator with correlated condition, one hidden fault, one positive trait, bounded cost/value, and 1,000-fixture validation.
3. Compact candidate yard with two readable candidates, server spawn, comparison, reservation lock, and decline/reset.
4. Atomic acquisition with in-memory cash, capacity validation, operation ID, exactly-once charge, and analytics.
5. Inspection reveal that cannot reroll and changes confidence, value range, and strategy context.
6. Two repairs: clean/decontaminate and service a start/run component.
7. Sell, keep, and scrap outcomes with lock, settlement, cleanup, margin report, and second hunt.
8. Minimal persistence for cash, one vehicle, repair/reveal state, tutorial step, and transaction tail.
9. Uncoached prototype testing.

## Success criteria

- The same seed/content version always creates the same initial vehicle record.
- 1,000 generated records remain compatible, affordable, and inside configured bounds.
- Candidate acquisition cannot double-charge or duplicate under repeat input.
- Hidden traits reveal exactly once and cannot be client-selected or rerolled.
- Both repairs change at least two feedback channels and settle cost/value exactly once.
- Sell, keep, and scrap each leave a valid profile and cannot run twice.
- Forced exits do not lose or duplicate progress.
- The complete flow works on touch without keyboard or hover dependence.
- At least 70% of uncoached observed testers complete the loop.
- At least 45-50% immediately start another hunt in the prototype setting.
- Players can explain why the vehicle's value changed.
- No known critical exploit, data-loss path, or output error remains.
