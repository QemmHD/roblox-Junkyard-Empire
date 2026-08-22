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

The place is now published, but publication alone does not make it staging or production. It remains development-only until ownership, permissions, data access, and release controls are explicitly reviewed.

## Development

Fast iteration, Studio/MCP access, debug diagnostics, memory adapters, test fixtures, and mock commerce only. Development identifiers and data namespaces must never be reused in production.

## Staging

A separate private production-like experience/place owned by the approved community/group. It receives reviewed release candidates, staging-only data namespaces/product IDs, limited debug access, migration fixtures, multi-client/device tests, and rollback drills.

## Production

A separate group-owned public experience with least-privilege permissions, production-only data/product identifiers, debug grants disabled, signed release manifests, tested rollback/kill switches, and explicit human publish approval.

## When additional publishing is useful

Create staging and production only after the owner community/group and permissions are confirmed. Staging becomes necessary before real DataStore, commerce, migration, multi-server, device, or release-candidate testing. Production publishing is useful only after the commercial release gate; it is not a method for suppressing a development warning.

