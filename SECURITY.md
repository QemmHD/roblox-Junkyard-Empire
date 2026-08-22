# Security Policy

Junkyard Empire treats every client as untrusted.

- The server validates ownership, state, price, reward, quantity, timing, and operation identity.
- Irreversible operations use server-issued operation IDs, state locks, and exactly-once settlement.
- Client code never receives hidden vehicle traits or privileged definitions before reveal authorization.
- Debug grants, production credentials, product secrets, and administrative permissions never replicate to clients.
- Data or commerce failures put affected operations into a safe state rather than guessing success.

No commerce, real persistence, production analytics, remotes, or player-facing gameplay runtime is enabled in Master Phase 1. The prior acquisition code remains regression-tested but is feature-locked off.

Permanent part identity is protected twice: `PartInstanceService` rejects changes to original float, wear seeds, origin, matching-number fact, originality, and definition identity; the persistence boundary independently rejects those mutations for an existing record.

Transactions write a Pending record before policy/handler execution, block an in-flight duplicate, reject the same operation ID with a different canonical request fingerprint, and replay an identical completed result without executing settlement twice.

Future client/server endpoints must use named intent schemas, reject unknown fields, enforce per-player/action rate limits, authorize ownership/permissions, validate state and context, and route important mutations through replay-safe transaction operation IDs.
