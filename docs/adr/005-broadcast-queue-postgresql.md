# 005. Broadcast queue in PostgreSQL

Status: Accepted
Date: 2026-12-23

## Context

Admins send a message to many applicants. Telegram allows about 30 messages per second, so a broadcast takes time and can be interrupted by a restart. Admins also need to see how many messages were delivered.

## Decision

The queue is durable and lives in PostgreSQL, in a separate `broadcast` schema. There is no external message broker.

1. The core stores the campaign and one row per recipient in `broadcast.broadcast_recipients` with a status: `PENDING`, `SENT`, `FAILED` or `BLOCKED`.
2. The bot's worker asks the core for a batch. The core claims rows with `FOR UPDATE SKIP LOCKED` and gives them a lease with a timeout.
3. The worker sends messages with a rate limiter and reports each result to the core.
4. If the worker dies, the lease expires and the unreported rows are claimed again.

A 403 from Telegram marks the recipient as `BLOCKED`. On a 429 the worker waits `retry_after`. Users who unsubscribed are not included.

## Alternatives

- **RabbitMQ, Kafka or NATS.** One more service to run, while the volume is small and the recipients are already in PostgreSQL.
- **A queue in Redis.** Redis is not a source of truth in this project ([004](004-redis-dialog-state.md)), and delivery statistics would need PostgreSQL anyway.
- **A loop in the bot's memory.** A restart loses the position.

## Consequences

- The same tables are used for sending and for reporting.
- Several workers can run at once without taking the same row.
- Delivery is at least once. If the worker sends a message and dies before reporting it, that recipient can get it twice, because the Telegram Bot API has no idempotency key. Reporting right after every message keeps this window small.
