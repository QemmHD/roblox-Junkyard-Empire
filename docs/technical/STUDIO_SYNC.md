# Filesystem and Studio Synchronization

## Authority

The Git filesystem repository is the authoritative source for scripts, definitions, schemas, tests, and documentation. Studio remains authoritative for place layout, Studio-only properties, and approved asset instances until those surfaces have an explicit export workflow.

## Recommended workflow

1. Start from a clean reviewed Git branch.
2. Edit files under `src/` and run static/deterministic checks.
3. Synchronize only the mapped script tree into the development place using Roblox Script Sync or another owner-approved deterministic mapping.
4. Review the Studio hierarchy and script diff before Play.
5. Run server/client playtests and inspect Output.
6. Commit filesystem source and release evidence together.
7. Promote the exact reviewed commit to staging; never copy untracked Studio code directly to production.

## Proposed mapping

```text
src/shared/* -> ReplicatedStorage/Shared/*
src/server/* -> ServerScriptService/Server/*
src/client/* -> StarterPlayer/StarterPlayerScripts/Client/*
```

## Current limitation

No persistent Script Sync/Rojo project configuration is installed. This slice mirrors source through bounded MCP edits after filesystem changes and verifies hierarchy/runtime afterward. Do not enable a bidirectional or destructive sync until the mapping and ownership workflow are explicitly approved and the place is backed up.

