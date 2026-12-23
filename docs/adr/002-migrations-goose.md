# 002. Migrations with goose and timestamp versions

Status: Accepted
Date: 2026-12-23

## Context

Several people change the PostgreSQL schema in parallel branches. Queries are generated with `sqlc`, which needs the current schema. A schema change must be repeatable and reversible.

## Decision

- Tool: goose, with SQL files in `core/migrations/`. `sqlc` reads the same files as the schema.
- Versions are timestamps, not sequential numbers.
- A separate command, `cmd/migrate` (`up`, `down`, `status`), runs as a deploy step before the new core starts. The server never runs migrations at startup.
- Every migration has a working `down`.
- A merged migration is never edited. A mistake is fixed by a new migration.
- CI runs up, down to zero and up again on a clean database, and checks `sqlc diff`.

## Alternatives

- **Sequential numbers.** Two branches easily take the same number.
- **Migrations at server startup.** Several copies of the server could run them at the same time, and a failed migration would look like a failed start.

## Consequences

- One set of files describes the schema for both the database and `sqlc`.
- A branch merged later can contain an older timestamp than a migration that is already applied. By default goose reports it as missing and stops. Before merging, give the new migration a fresh timestamp.
- `down` can lose data. In production, fixing forward with a new migration is usually safer.
