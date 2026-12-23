# 004. Bot dialog state in Redis

Status: Accepted
Date: 2026-12-23

## Context

Registration, the calculator and the quiz are dialogs of several steps. aiogram keeps the current step in a finite state machine. The default in-memory storage loses it on every restart, and every deploy is a restart.

## Decision

The bot stores dialog state in Redis through aiogram `RedisStorage`.

Redis holds only dialog state. It is never the source of truth: everything that matters is saved in the core as soon as the user finishes a step or the dialog.

## Alternatives

- **In-memory storage.** Dialogs are lost on restart, and only one copy of the bot can run.
- **Dialog state in PostgreSQL through the core.** The core would have to know about bot dialogs, which breaks [001](001-hexagonal-core.md).

## Consequences

- A restart or a deploy does not interrupt a dialog.
- The bot can run in several copies.
- One more service to run. If its data is lost, users start the current dialog again, but no saved data is lost.
- Dialog data can contain personal data (for example, scores), so keys need an expiry time.
