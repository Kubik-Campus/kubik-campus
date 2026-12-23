# Migration rules

The decision and its reasons are in [ADR 002](../../docs/adr/002-migrations-goose.md).

- Tool: goose, SQL files. The version is a timestamp: `YYYYMMDDHHMMSS_short_name.sql`.
- One logical change per file.
- Every file has `-- +goose Up` and a working `-- +goose Down`.
- Never edit or rename a migration that is already in `main`. Add a new one.
- Before merging, update your branch (GitHub will require it) and check that your timestamp is newer than the last one in `main`. We do not use `goose fix` or `-allow-missing`.
- After a schema change run `sqlc generate` and commit the result in the same PR.
- Migrations run through `cmd/migrate`, never at server startup.
- No real personal data in migrations.
