# Source-Control Workflow

## Verified state

- Local branch: `codex/phase-0-foundation`
- Existing baseline commits: `8752863`, `fa0fd82`
- GitHub CLI: authenticated
- Active GitHub account: `QemmHD`
- Secondary authenticated account: `Qemmmm`
- Configured Git remote: none
- Exact `junkyard-empire` repository under either authenticated account: none found

Because two possible owners are authenticated and no exact repository exists, creating an external repository would require guessing ownership and visibility. This slice therefore does not create or push a repository.

## Recommended repository

- Owner: the user-approved GitHub account or organization
- Name: `junkyard-empire`
- Initial visibility: private until public-source rights and security posture are intentionally approved
- Default branch: `main`, protected against force push/deletion
- Work branches: `codex/<bounded-task>` or `feature/<bounded-task>`
- Required merge checks: tests, diff review, secret scan, and owner review for production-impacting changes
- Release evidence: commit hash, place/environment IDs, schema/content/config versions, test output, known risks, and rollback target

No production publish or Studio synchronization should be triggered automatically by a normal branch push.

