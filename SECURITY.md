# Security Policy

Junkyard Empire treats every client as untrusted.

- The server validates ownership, state, price, reward, quantity, timing, and operation identity.
- Irreversible operations use server-issued operation IDs, state locks, and exactly-once settlement.
- Client code never receives hidden vehicle traits or privileged definitions before reveal authorization.
- Debug grants, production credentials, product secrets, and administrative permissions never replicate to clients.
- Data or commerce failures put affected operations into a safe state rather than guessing success.

No commerce, real persistence, or public remotes are enabled in the current Phase 1 core-loop slice. Acquisition and cash mutation are enabled only inside the server-owned development memory abstraction.

Future client/server endpoints must use named intent schemas, reject unknown fields, enforce per-player/action rate limits, authorize ownership/permissions, validate state and context, and route important mutations through replay-safe transaction operation IDs.
