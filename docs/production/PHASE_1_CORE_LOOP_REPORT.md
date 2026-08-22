# Phase 1 Core Loop Prototype Report

Date: August 22, 2026

Build: `0.1.0-core-loop-prototype`

Status: **IMPLEMENTED AND VALIDATED — BOUNDED PROTOTYPE ONLY**

## Player loop represented

1. A deterministic Ironclad Mule wreck is generated in server custody.
2. The player discovers it and records the vehicle family in collection state.
3. Inspection reveals one stable hidden fault and one stable positive trait without rerolling.
4. The server presents the acquisition decision from authoritative cash, price, capacity, and state.
5. A valid operation charges exactly once and follows every approved vehicle transition.
6. The final `Stored` vehicle is owned by the player in both the profile reference and memory vehicle repository.

The runtime demonstration creates a single corroded primitive wreck with a sequential ProximityPrompt. The player chooses acquisition by activating the final price-labelled prompt. Touch, keyboard, and gamepad input use Roblox's built-in prompt surface; no public custom remotes exist.

## Safety and scope

- Hidden facts stay server-side until inspection.
- The client never provides price, owner, condition, or final state.
- Replayed operations cannot charge twice or duplicate ownership.
- Another player cannot act on the session's candidate.
- Unaffordable and over-capacity decisions do not mutate cash or ownership.
- Profile and vehicle records satisfy the approved schema version 1 contracts.
- Development storage is memory-only and does not survive server shutdown.
- No map, repairs, disposition, commerce, or broader content was implemented.

## Evidence

- 167/167 Studio server checks passed.
- 1,000 generated wreck fixtures passed identity, schema, uniqueness, and price-bound checks.
- 40/40 filesystem scripts match the active Studio script tree.
- Final Studio Output contained two expected readiness lines and no warnings or errors.
- Game ID `10751983634`, Place ID `80302317643422`, and group CreatorId `1072194538` remain verified.
