# 002. Migrations with goose and timestamp versions

Status: Accepted
Date: 2026-12-23

## Context

Several people change the PostgreSQL schema in parallel branches. Queries are generated with `sqlc`, which needs the current schema. A schema change must be repeatable and reversible.

## Decision

- Tool: goose, with SQL files in `core/migrations/`. `sqlc` reads the same files as the schema.
- Versions are timestamps, not sequential numbers.
- A separate command, `cmd/migrate` (`up`, `down`, `status`), runs as a deploy step before the new core starts. The server never runs migrations at startup.
- `cmd/migrate` uses the goose provider with `WithSessionLocker` (a PostgreSQL advisory lock), so two overlapping deploys cannot migrate at the same time.
- Every migration has a working `down`.
- A merged migration is never edited. A mistake is fixed by a new migration.
- CI runs up, down to zero and up again on a clean database, and checks `sqlc diff`. It also fails if a new migration is older than the newest one in `main`.
- The `main` ruleset must have "Require branches to be up to date before merging" turned on together with the required CI checks. Without it the timestamp check is not reliable: two pull requests can both be green, and the one with the older migration can be merged second.

## Alternatives

- **Sequential numbers.** Two branches easily take the same number.
- **Hybrid versioning.** The goose authors recommend timestamps during development and sequential numbers in production, converted with `goose fix`. We deploy after every merge, so there is no moment between the merge and the deploy to renumber files. It would also need automatic commits to the protected `main` and would rename merged migrations.
- **`-allow-missing`.** goose would apply late migrations out of order, so production could get a different order than the clean database in CI.
- **Migrations at server startup.** A lock makes parallel starts safe, but a failed migration would still look like a failed start, and the server would need the right to change the schema.

## Consequences

- One set of files describes the schema for both the database and `sqlc`.
- A branch merged later can contain an older timestamp than a migration that is already applied. By default goose reports it as missing and stops. Before merging, update the branch and give the new migration a fresh timestamp.
- After every merge the other open pull requests must be updated and run CI again. For a small team this is acceptable; if it becomes slow, a merge queue solves the same problem.
- `down` can lose data. In production, fixing forward with a new migration is usually safer.
