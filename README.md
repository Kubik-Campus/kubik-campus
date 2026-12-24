# Kubik Campus

Telegram bot and supporting system for applicants of the Faculty of Computer Science and Cybernetics (FCSC), Taras Shevchenko National University of Kyiv.

## Structure

| Folder | Contents |
|---|---|
| [`core/`](core/) | Go service: business logic, API, database |
| [`bots/`](bots/) | Python Telegram bot (aiogram 3), a thin client of the core API |
| [`web/`](web/) | Web frontend: admin panel, later a Mini App |
| [`deploy/`](deploy/) | Docker Compose, reverse proxy, server setup |
| [`docs/`](docs/) | Documentation, architecture diagrams, decision records |

## Workflow

Direct pushes to `main` are blocked. Every change goes through a pull request:

```sh
git switch -c feature/short-name
git push -u origin feature/short-name
gh pr create
```

This repository is public. Never commit secrets, tokens, passwords, personal data or server addresses.

## License

[MIT](LICENSE)
