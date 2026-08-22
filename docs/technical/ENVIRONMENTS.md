# Environment Strategy

## Current verified environment

- Intended role: Development
- Experience name: Junkyard Empire
- Universe/Game ID: `10751983634`
- Place ID: `80302317643422`
- Data namespace reserved in configuration: `JunkyardEmpire_Development_v1`
- Real persistence: disabled
- Commerce: disabled
- Public-release approval: not granted
- Current creator type: User (`CreatorId 4951704620`), verified August 22, 2026

The place is now published, but publication alone does not make it staging or production. It remains development-only. The approved target is a dedicated owner-controlled Roblox Community/Group, but the current live metadata proves the transfer has not completed.

## Development

Fast iteration, Studio/MCP access, debug diagnostics, memory adapters, test fixtures, and mock commerce only. Development identifiers and data namespaces must never be reused in production.

## Staging

A separate private production-like experience/place owned by the approved community/group. It receives reviewed release candidates, staging-only data namespaces/product IDs, limited debug access, migration fixtures, multi-client/device tests, and rollback drills.

Reserved namespace: `JunkyardEmpire_Staging_v1`. Staging is created before real DataStore, commerce, migration, multi-server, device, or release-candidate testing—not merely to duplicate the early prototype.

## Production

A separate group-owned public experience with least-privilege permissions, production-only data/product identifiers, debug grants disabled, signed release manifests, tested rollback/kill switches, and explicit human publish approval.

Reserved namespace: `JunkyardEmpire_Production_v1`. Production product IDs and data identifiers may never be copied into development configuration.

## When additional publishing is useful

Create staging and production only after the owner community/group and permissions are confirmed. Production publishing is useful only after the commercial release gate; it is not a method for suppressing a development warning.
