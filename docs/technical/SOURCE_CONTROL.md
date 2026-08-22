# Source-Control Workflow

## Verified state

- Current controlled work branch: `codex/phase-1-master-foundation`
- Stable integration branch: `main`
- GitHub owner: `QemmHD`
- Repository: `QemmHD/junkyard-empire`
- Visibility: private
- Remote: `origin` (`https://github.com/QemmHD/junkyard-empire.git`)
- Default branch: `main`

The existing Phase 0 history was pushed without rebuilding it. `main` and `codex/phase-0-foundation` were established from the same reviewed baseline, and feature work continues away from `main`.

## Protection limitation

GitHub returned HTTP 403 when branch protection was requested: private-repository protection requires an account-plan upgrade or a public repository. The repository must remain private, so this limitation does not block prototype work.

Until the plan supports enforcement, the operational policy is:

- never push normal development directly to `main`;
- use `codex/*` or `feature/*` branches;
- merge only tested milestone commits;
- do not force-push or delete `main`;
- inspect status, diff, tests, and secret scan before every milestone merge.

## Release workflow

- Required merge checks: tests, diff review, secret scan, and owner review for production-impacting changes.
- Release evidence: commit hash, place/environment IDs, schema/content/config versions, test output, known risks, and rollback target.
- No production publish or Studio synchronization is triggered automatically by a normal branch push.
