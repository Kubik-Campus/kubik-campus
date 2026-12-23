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
| `PENDING` | not sent yet; it can be leased only while its campaign is `SENDING` |
| `SENT` | Telegram accepted the message |
| `UNREACHABLE` | Telegram answered 403: the user blocked the bot, deleted the account or never started the bot |
| `FAILED` | another permanent error, or the attempts are used up |

The bot's worker calls the core over HTTP, so a database transaction cannot stay open while messages are sent. The main protection is therefore a lease:

1. **Claim.** The core takes `PENDING` rows of campaigns in the `SENDING` status that have no lease or whose `lease_until` has passed, and whose `next_attempt_at` has come. It sets a new `lease_until` and a new `lease_token` and returns the batch. `FOR UPDATE SKIP LOCKED` protects only this short step, so parallel claims do not take the same rows.
2. **Send.** The worker sends messages with a rate limiter. It stops using the batch when the lease ends.
3. **Report.** The worker reports each result with its `lease_token` right after sending. The core accepts a report only if the token matches the current one in the row, so a late report from an old worker cannot overwrite a newer result.
4. **Recovery.** If the worker dies, the lease ends and the unreported rows can be claimed again.

Users who unsubscribed are not included.

### Errors and retries

Each row has an `attempts` counter. After 3 attempts (a setting) the row becomes `FAILED`, so no row is retried forever.

| What happened | Result | Counts as an attempt |
|---|---|---|
| 429 | the worker waits `retry_after` from the `parameters` field of the answer and reports it to the core; the row stays `PENDING` | no |
| 429 with `retry_after` longer than the rest of the lease | the same, but the worker does not wait with the batch: it returns the unsent rows | no |
| 403 | `UNREACHABLE` | final |
| 401, or the same 400 for several recipients in a row (5, a setting) | the problem is in the bot or the message, not in the recipient: the worker stops and returns the batch, these rows stay `PENDING`, the campaign becomes `ERROR` | no |
| another 4xx for one recipient | `FAILED` | final |
| 5xx, a timeout or a broken connection | the row stays `PENDING`, `next_attempt_at` is set with a growing delay | yes |
| the lease ended without a report | the row is claimed again | yes |
| the worker stops normally and returns unsent rows | the row stays `PENDING` | no |

A 429 is about the whole bot, not about one worker. The core stores one shared time, "give out no rows before", and until then no worker gets a batch.

A timeout is ambiguous: Telegram may have delivered the message. We retry anyway, because for important dates a rare duplicate is better than a lost message.

### Campaign status

| Status | Meaning |
|---|---|
| `DRAFT` | the admin is preparing it |
| `SENDING` | the core gives out its rows |
| `DONE` | set by the core when no row is `PENDING` |
| `ERROR` | stopped because of a problem with the bot or the message; the admin sees the reason |
| `CANCELLED` | stopped by the admin, final |

- When a campaign becomes `ERROR`, the core returns its rows that are `FAILED` with the same error to `PENDING`. Otherwise the first recipients, who failed before the limit was reached, would never get the message.
- From `ERROR` the admin can go back to `SENDING` after the cause is fixed, or cancel. Recipients who already got the message do not get it again.
- After cancelling, the core gives out no more rows. A batch that is already leased can still be sent, so cancelling takes effect after one batch at most per worker. Rows that were not sent stay `PENDING`, and the report shows them as "not sent".
- There is no pause.

## Alternatives

- **RabbitMQ, Kafka or NATS.** One more service to run, while the volume is small and the recipients are already in PostgreSQL.
- **A queue in Redis.** Redis is not a source of truth in this project ([004](004-redis-dialog-state.md)), and delivery statistics would need PostgreSQL anyway.
- **A loop in the bot's memory.** A restart loses the position.
- **Telegram paid broadcasts.** They raise the limit to 1000 messages per second, but need at least 100,000 Stars on the balance and 100,000 monthly active users. Several thousand recipients take only minutes at the free limit.

## Consequences

- The same tables are used for sending and for reporting.
- Several workers can run at once, but the Telegram limit is for the whole bot: they must share it, and ordinary replies need a part of it too.
- The lease must be longer than the time needed to send one batch, including a short `retry_after`.
- Delivery is at least once. If the worker sends a message and dies before reporting it, or the answer is lost in a timeout, that recipient can get it twice, because `sendMessage` has no idempotency key. Reporting after every message keeps this window small.
- Possible later: Telegram sends a `my_chat_member` update when a user blocks or unblocks the bot in a private chat. With it, unreachable users can be skipped before a broadcast starts.
