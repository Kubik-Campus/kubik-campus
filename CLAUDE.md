# FCSC KNU applicant bot: project context

This file is a short summary of project decisions. Markers:
**[decision]** confirmed by the project owner; **[recommendation]** proposed, not yet approved by the team; **[open]** needs clarification; **[hypothesis]** a possible direction, taken into work only after separate approval.
Documentation, code and communication in this repository are in English.

FCSC = Faculty of Computer Science and Cybernetics, Taras Shevchenko National University of Kyiv (KNU).

## 1. Goal
A Telegram bot and a supporting system for FCSC KNU applicants. This is stage 1 of a larger system. **[decision]** We build step by step: applicants first. A student part (schedule, grades, scholarship rating, announcement board, etc.) is **[hypothesis]**: only if approved.

Business logic must not depend on Telegram, so another client (for example Discord, a Mini App or a website) can be added quickly when needed. **[decision]**

## 2. Stage 1 scope (MVP)
**[decision]** The MVP includes:
- applicant registration with consent to data processing;
- FAQ;
- specialties and educational programs;
- competitive score calculator;
- educational program quiz;
- welcome message for new members of the applicant chat;
- broadcasts with unsubscribe;
- simple admin tools (editing FAQ, programs and the quiz, running broadcasts, statistics). If time is short, start with admin commands in the bot itself for listed Telegram IDs. A super admin assigns and removes admins;
- usage analytics for admins: registration funnel, feature usage, traffic sources (see section 5).

**Not in the MVP:** Mini App, applicant rating analysis (historical cut-off scores, admission chances), schedule, grades, scholarship rating, announcement board.

**[decision]** The Mini App comes after the launch (stage 1.5). Stage 1 includes only the web app skeleton in `web/` with the admin panel look on sample data (PRODUCT-4); it does not block the launch, and the Mini App is built on it later.

**[open]** The team mentioned that the bot's features had been described earlier; that list is not here. Check the list above against it.

## 3. Architecture
- **[decision]** The bot is written in Python (aiogram 3). Go is used for the business logic core.
- **[decision]** The core has a hexagonal structure (ports and adapters). The bot is not part of the hexagon: it is an external thin client that calls the Go core over HTTP.
- **[recommendation]** One core service in Go: API, database, authorization, background jobs, broadcasts. One PostgreSQL. Clients (the bot, later a Mini App, web, admin panel) use the same API.
- **[recommendation]** The API contract is written in OpenAPI first; the Python client and the frontend client are generated from it. Agree on the contract first (the first 2-3 days), then everyone works in parallel, on stubs.
- **[decision]** Monorepo: `core/` (Go), `bots/` (Python), `web/` (frontend), `deploy/`, `docs/`.
- **[recommendation]** All business logic lives only in the core. The bot only collects input, calls the API and shows the answers.
- If a Python library is needed inside the core, the core defines a port and a Go adapter calls a separate Python service over HTTP/gRPC (an outbound adapter).
- Diagrams (C4, use cases, data model) are in `docs/architecture/`.

### Technologies
- **[decision]** HTTP router: `chi` (handlers stay plain `http.Handler`; zero dependencies; route groups). Do not use Gin; do not enable `RedirectSlashes` in chi.
- **[decision]** Database: PostgreSQL, driver `pgx` + `pgxpool`, queries generated with `sqlc`.
- **[decision]** Migrations: goose. Versions are timestamps, not sequential numbers (parallel branches). Migrations run as a separate command `cmd/migrate` (up, down, status) as a deploy step before the new core starts, never by the server at startup. Down is mandatory; CI runs up → down to zero → up on a clean database and checks `sqlc diff`. A merged migration is never edited; add a new one instead.
- **[decision]** Transactions and mapping: `ports.TxManager.WithinTx(ctx, fn)` puts the transaction into `context` and a nested call reuses it; repositories get `querier(ctx, pool)`. Repositories take and return domain models, never sqlc types; mapping lives in one `mappers.go` per adapter; the adapter maps `pgx.ErrNoRows` to the domain `ErrNotFound`; every repository method must work inside a transaction.
- **[recommendation]** Logging: standard `log/slog`.
- **[recommendation]** Dependency security: `govulncheck` in CI.
- **[recommendation]** Code quality: SonarQube Cloud in CI.
- **[recommendation]** Mock server: Prism, started from the OpenAPI file with `make mock`; local development only.
- **[decision]** API errors follow Google AIP-193: `{"error": {"code", "status", "message", "details"}}`. `details` always carries `google.rpc.ErrorInfo` (`reason`, `domain`, `metadata`) and, for validation, also `google.rpc.BadRequest` with `fieldViolations` (`field`, `reason`, `description`). Clients branch on `status` + `reason`, never on the message text; `message` is English for developers, and clients build user texts from `reason`. Status mapping: `INVALID_ARGUMENT` 400, `FAILED_PRECONDITION` 400 (for example `reason: CONSENT_REQUIRED`), `UNAUTHENTICATED` 401, `PERMISSION_DENIED` 403, `NOT_FOUND` 404, `ALREADY_EXISTS` 409, `RESOURCE_EXHAUSTED` 429, `INTERNAL` 500, `UNAVAILABLE` 503. Details: `docs/adr/003-api-errors-aip-193.md`. All `reason` values are an enum in OpenAPI; one Go helper builds every error.
- **[recommendation]** Content (FAQ, specialties, programs, coefficients, quiz questions and weights, welcome text) is kept in YAML seed files in the repository and loaded into the database on deploy; a full content editor comes later with the admin panel.
- Roles are stored in separate `roles` and `user_roles` tables (APPLICANT, STUDENT, PARENT, ADMIN, SUPERADMIN), so stage 2 needs no rework; user IDs are `uuid`, Telegram accounts are in a separate `telegram_users` table. For the Mini App, plan Telegram `initData` verification (HMAC) in advance.

### Bot (aiogram)
- **[recommendation]** The mode is switched by `MODE=polling|webhook`: polling locally and in CI, webhook over HTTPS in production. For development, use a separate test bot from @BotFather (one token cannot be used for polling and webhook at the same time).
- **[decision]** FSM state (where the user is in a dialog) is stored in Redis (aiogram `RedisStorage`), so a restart does not lose dialogs. `state_ttl`, `data_ttl` and `RedisEventIsolation` are always set. Several copies of the bot are possible only in webhook mode. Redis holds only dialog state, never the source of truth: everything that matters is saved in the core.
- Webhook: answer `200 OK` immediately and do heavy work in the background; idempotency by `update_id`; check `secret_token` (header `X-Telegram-Bot-Api-Secret-Token`); secret path.
- Telegram limits: about 30 messages/s overall and ~1 message/s per chat. Handle 429 (`TelegramRetryAfter`, `retry_after`) and 403 (the user blocked the bot, deleted the account or never started it).

### Broadcasts
- **[decision]** The broadcast queue is durable and lives in PostgreSQL, in the separate `broadcast` schema; no external message broker. The same tables are used for reporting.
- The core stores the campaign and one row per recipient in `broadcast.broadcast_recipients` with a status (`PENDING`, `SENT`, `FAILED`, `UNREACHABLE`). The bot's worker claims a batch through the core and gets a lease (`lease_until`, `lease_token`), sends it with a rate limiter and reports each result with the token. If the worker dies, the lease expires and unreported rows are claimed again. Temporary errors are retried up to a limit of attempts, then the row is `FAILED`; 429 does not count. An error of the bot or the message itself (401, the same 400 in a row) stops the campaign with the status `ERROR` instead of failing its recipients. A rare duplicate is possible (at-least-once delivery). Details: `docs/adr/005-broadcast-queue-postgresql.md`.
- **[decision]** A broadcast can have several link buttons (text + link). **[recommendation]** They are stored in `broadcast.broadcast_buttons` (order by `position`) and sent under the message, followed by the unsubscribe button.
- **[decision]** Presses on link buttons are not counted: the bot does not see them, and there is no redirect link.
- 403 (mark the recipient `UNREACHABLE`) and 429 (wait `retry_after`) handling, unsubscribe.

## 4. Timeline and process
- **[decision]** Coding starts on 4 January 2027.
- Estimate: the MVP without rating analysis and the Mini App launches on **25 January** (backup date 1 February). Rating analysis and the Mini App come after the launch, about 2-3 weeks.
- Week-by-week plan:
  - 4-8 January: foundation (monorepo, OpenAPI, DB schema, Compose environment, CI, skeletons of the bot, core and frontend).
  - 11-19 January: registration, FAQ, programs, calculator, quiz, broadcasts, admin tools, usage analytics. No new features after 19 January (feature freeze).
  - 20-22 January: production bot, runbook, testing with 10-20 people, docs; launch on Monday 25 January.
- **[recommendation]** Process: Scrumban. One-week iterations (Monday planning, Friday demo and retro, daily async stand-up in the team chat); pull-based flow with WIP limits (**[decision]** In progress: 1 active card per person; a card that only waits for its final check against the real core does not count; Review: 4). Done means merged to `main` through a PR with green CI. Estimates in story points (Fibonacci; one pair-day is about 3 SP); planned MVP total is about 116 SP. Done also means docs are updated (see section 6).
- **[decision]** Repository: public monorepo. `main` accepts changes only through a PR; force push and deletion are blocked. When CI exists, its checks are required and branches must be up to date before merging. Folders may add their own `CLAUDE.md` with rules for that part.

## 5. Data, law, security
- The bot collects applicants' personal data: we need a consent text, unsubscribe and data deletion. Agree on them with the faculty management before launch.
- Data for the calculator (formulas, coefficients, admission rules) and FAQ texts must come from the faculty; they change every year.
- **[open]** Data source for rating analysis: current lists are published by ЄДЕБО; check whether there is an official export or permission, and the terms of use of third-party sites. Live data appears only during the admission campaign (summer); in spring only history and forecasts are available. The result must be marked as an estimate.
- Access: split permissions between the bot (service token), the Mini App (initData) and the admin panel (separate login).
- **[decision]** Some applicants are under 18. Collect the minimum data. **[open]** Ask the faculty what this changes for consent (for example, parental consent) before the consent text is agreed.
- **[decision]** Only admins see statistics.
- **[decision]** Extended analytics is part of stage 1 (CORE-12, BOT-10): usage events in `analytics.events`, recorded by the core; the bot sends interface events to one endpoint. `user_id` is empty before consent and is cleared on data deletion; no message texts, names, phone numbers or exact scores in events; a failed event write never breaks the user's action. Traffic source: the code from `?start=<code>`, saved in `core.users.source_code` at registration (CORE-6, BOT-4), so it is collected even if events come later. If CORE-12 is not started by the end of 18 January, CORE-12 and BOT-10 move to after the launch. **[recommendation]** The campaign link generator (CORE-13, `analytics.sources`) is optional and comes after the launch; until then links are written by hand.
- **[decision]** No Telegram channel next to the bot: broadcasts are measured by delivery and button presses, without view counts.

## 6. Working rules
- Do not add business logic to the bot or the frontend; everything that has rules lives in `core/`.
- New endpoints go into OpenAPI first, then into code.
- Tests for calculations (calculator, rating) are mandatory.
- **[decision]** Test coverage of hand-written Go and Python code is 100%, enforced by CI; tests come in the same PR as the code.
- **[recommendation]** Excluded from coverage: generated code (`sqlc`, `oapi-codegen`, the generated Python client) and `cmd/*/main.go`; any other exclusion needs an inline comment with the reason. Integration tests use a real PostgreSQL, handler tests validate responses against OpenAPI, and a smoke test runs after every deploy.
- Secrets only from the environment; the repository contains only `.env.example`.
- When finishing a task, list what was changed and what remains unresolved.
- This repository is public. Never write secrets, tokens, passwords, personal data, server addresses, hosting details or links to internal tools (task board, designs, documents) into any file, commit or PR.
- When a decision is made, record it here with the right marker and as an ADR in `docs/adr/`; only the project owner changes a **[decision]**.
- A change in behavior or setup updates the docs in the same PR: the folder's README, `docs/`, OpenAPI, diagrams in `docs/architecture/`. The repository is the source of truth for documentation.

## 7. Open questions
1. The list of bot features the team described earlier (check against section 2).
2. Data source for rating analysis and permission to use it.
3. Consent text and data retention policy.
