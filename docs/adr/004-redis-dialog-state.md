# 004. Bot dialog state in Redis

Status: Accepted
Date: 2026-12-23

## Context

Registration, the calculator and the quiz are dialogs of several steps. aiogram keeps the current step in a finite state machine. The default `MemoryStorage` loses it on every restart, and every deploy is a restart.

## Decision

The bot stores dialog state in Redis through aiogram `RedisStorage`:

- `state_ttl` and `data_ttl` are always set, so abandoned dialogs disappear. Dialog data can contain personal data, for example scores.
- `RedisEventIsolation` is always on. By default aiogram does not isolate events at all, so two quick updates from one user could change the state at the same time.

Redis holds only dialog state. It is never the source of truth: everything that matters is saved in the core as soon as the user finishes a step or the dialog.

## Alternatives

- **`MemoryStorage`.** Dialogs are lost on restart, and the state cannot be shared between copies of the bot.
- **Dialog state in PostgreSQL through the core.** The core would have to know about bot dialogs, which breaks [001](001-hexagonal-core.md).

## Consequences

- A restart or a deploy does not interrupt a dialog.
- The bot can run in several copies, but only in webhook mode. With long polling Telegram accepts one consumer of `getUpdates` and answers the others with `409 Conflict`.
- The isolation lock has a timeout (60 seconds by default), so handlers must be short.
- One more service to run. If its data is lost, users start the current dialog again, but no saved data is lost.
