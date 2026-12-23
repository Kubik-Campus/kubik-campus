# Architecture decision records

One file per decision, named `NNN-short-title.md`. Copy [`000-template.md`](000-template.md) and take the next free number.

Corrections and details can be added to an accepted record. If the decision itself changes, add a new record and set the status of the old one to "Superseded by NNN".

| ADR | Decision | Status |
|---|---|---|
| [001](001-hexagonal-core.md) | Hexagonal core in Go, clients outside it | Accepted |
| [002](002-migrations-goose.md) | Migrations with goose and timestamp versions | Accepted |
| [003](003-api-errors-aip-193.md) | API errors follow Google AIP-193 | Accepted |
| [004](004-redis-dialog-state.md) | Bot dialog state in Redis | Accepted |
| [005](005-broadcast-queue-postgresql.md) | Broadcast queue in PostgreSQL | Accepted |
