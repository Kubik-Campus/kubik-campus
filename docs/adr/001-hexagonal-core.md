# 001. Hexagonal core in Go, clients outside it

Status: Accepted
Date: 2026-12-23

## Context

The first client is a Telegram bot. Later there will be a web admin panel and a Mini App, and possibly other clients. The rules (registration, consent, score calculation, quiz, broadcasts) must be the same for all of them and must be testable without Telegram.

## Decision

All business logic lives in one Go service, `core/`, built with ports and adapters:

- the domain and use cases do not import HTTP, SQL or Telegram packages;
- inbound adapters (HTTP handlers) call use cases;
- outbound ports are interfaces defined by the core, for example repositories; adapters implement them, for example with PostgreSQL.

The Python bot is not a part of the hexagon. It is a thin client that collects input, calls the core over HTTP and shows the answers. The web frontend works the same way. The API contract is written in OpenAPI first.

If the core needs a Python library, it defines a port, and a Go adapter calls a separate Python service.

## Alternatives

- **All logic in the bot.** Faster to start, but every new client would repeat the rules.
- **Several services from the start.** More deployment and network work than this project needs now.

## Consequences

- A new client needs no changes in the business logic.
- Use cases are tested with fake ports, without a database or network.
- There is more code between layers: ports, adapters and mappers.
- Every bot feature needs an API endpoint, so the contract must be agreed early.
