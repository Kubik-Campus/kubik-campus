<!-- One card per pull request. Keep it small. This repository is public: no secrets, personal data, server details or links to internal tools. -->

## What changed


## Why
<!-- The card ID only (for example CORE-6), no link to the board, and one sentence on the problem it solves. -->
Card:

## How to test
<!-- Steps for the reviewer. Add a screenshot for changes in the bot dialogs or the web UI. -->


## Checklist
<!-- Delete the lines that do not apply. -->
- [ ] Tests are in this pull request; coverage stays at 100%
- [ ] API changed: OpenAPI updated first, generated clients regenerated, Bot and Web told
- [ ] Database migration: `down` works; no merged migration was edited
- [ ] New environment variable: added to `.env.example`, Infra told
- [ ] Personal data: collected, stored or logged data changed, and `docs/personal-data.md` is updated
- [ ] Docs updated (folder README, `docs/`, diagrams); an ADR added for an architecture decision
