# 005. Broadcast queue in PostgreSQL

Status: Accepted
Date: 2026-12-23

## Context

Admins send a message to many applicants. Telegram allows about 30 messages per second for one bot, so a broadcast takes time and can be interrupted by a restart. Admins also need to see how many messages were delivered.

## Decision

The queue is durable and lives in PostgreSQL, in a separate `broadcast` schema. There is no external message broker.

The core stores the campaign and one row per recipient in `broadcast.broadcast_recipients` with a status:

| Status | Meaning |
|---|---|
| `PENDING` | not finished; it can be leased by a worker |
| `SENT` | Telegram accepted the message |
| `UNREACHABLE` | Telegram answered 403: the user blocked the bot, deleted the account or never started the bot |
| `FAILED` | another final error |

The bot's worker calls the core over HTTP, so a database transaction cannot stay open while messages are sent. The main protection is therefore a lease:

1. **Claim.** The core takes `PENDING` rows that have no lease or whose `lease_until` has passed, sets a new `lease_until` and a new `lease_token`, and returns the batch. `FOR UPDATE SKIP LOCKED` protects only this short step, so parallel claims do not take the same rows.
2. **Send.** The worker sends messages with a rate limiter. It stops using the batch when the lease ends.
3. **Report.** The worker reports each result with its `lease_token` right after sending. The core accepts a report only if the token matches the current one in the row, so a late report from an old worker cannot overwrite a newer result.
4. **Recovery.** If the worker dies, the lease ends and the unreported rows can be claimed again.

On a 429 the worker waits `retry_after` from the `parameters` field of the answer. Users who unsubscribed are not included.

## Alternatives

- **RabbitMQ, Kafka or NATS.** One more service to run, while the volume is small and the recipients are already in PostgreSQL.
- **A queue in Redis.** Redis is not a source of truth in this project ([004](004-redis-dialog-state.md)), and delivery statistics would need PostgreSQL anyway.
- **A loop in the bot's memory.** A restart loses the position.
- **Telegram paid broadcasts.** They raise the limit to 1000 messages per second, but need at least 100,000 Stars on the balance and 100,000 monthly active users. Several thousand recipients take only minutes at the free limit.

## Consequences

- The same tables are used for sending and for reporting.
- Several workers can run at once, but the Telegram limit is for the whole bot: they must share it, and ordinary replies need a part of it too.
- The lease must be longer than the time needed to send one batch, including a possible `retry_after`.
- Delivery is at least once. If the worker sends a message and dies before reporting it, that recipient can get it twice, because `sendMessage` has no idempotency key. Reporting after every message keeps this window small.
- Possible later: Telegram sends a `my_chat_member` update when a user blocks or unblocks the bot in a private chat. With it, unreachable users can be skipped before a broadcast starts.
