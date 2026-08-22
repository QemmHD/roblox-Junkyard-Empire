# Filesystem and Studio Synchronization

## Authority

The Git filesystem repository is authoritative for scripts, definitions, schemas, tests, and documentation. Studio remains authoritative for place layout, Studio-only properties, and approved asset instances until those surfaces have an explicit export workflow.

## Configured deterministic mapping

```text
src/shared/* -> ReplicatedStorage/Shared/*
src/server/* -> ServerScriptService/Server/*
Future src/client/* -> StarterPlayer/StarterPlayerScripts/Client/* after that tree exists
```

The checked-in `default.project.json` is non-destructive outside the two script roots: unknown instances are ignored and Workspace is not mapped. Rojo `7.7.0` is pinned by `tools\Install-Rojo.ps1`, including the official release archive SHA-256. The installer writes only to the ignored `.tools/` directory.

## Workflow

1. Start from a clean reviewed Git feature branch.
2. Edit files under `src/` and run static/deterministic checks.
3. Run `tools\Test-StudioSync.ps1` to build the project and sourcemap.
4. Serve `default.project.json` with the pinned Rojo executable and connect the Rojo Studio plugin to `127.0.0.1`, or use bounded AI-assisted Studio edits for the exact mapped files.
5. Review the Studio hierarchy and changed script sources before Play.
6. Run the real server playtest and inspect Output for unexpected errors or warnings.
7. Commit filesystem source and release evidence together.
8. Promote only the exact reviewed commit to staging; never copy untracked Studio code directly to production.

## Harmless controlled test

`Shared.Config.SourceSyncSentinel` contains a mapping version and inert marker. The foundation suite requires that exact filesystem value in the active Studio tree. A successful Rojo build/sourcemap plus a real Studio server test proves both the deterministic mapping and live source transfer without changing gameplay, layout, persistence, or commerce.

Studio-authored script edits must be copied back to the mapped filesystem file and reviewed before the next sync. Unaccounted Studio script changes are never promoted.

## Current limitation

A persistent live Rojo session requires the Studio plugin to be installed and loaded in the owner's Studio session. Bounded MCP mirroring remains acceptable for AI edits when changed sources are reviewed and the same sentinel/runtime gate is rerun. Bidirectional or destructive blind synchronization is prohibited.
