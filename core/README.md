# core

Go service with a hexagonal structure (ports and adapters). It owns all business logic, the HTTP API and the PostgreSQL database.

New endpoints go into the OpenAPI contract first, then into code.
