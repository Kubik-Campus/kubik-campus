# deploy

Docker Compose files, reverse proxy configuration and deployment scripts.

Secrets come only from the environment. Never commit `.env` files or server addresses.

## How a deploy works

A merge into `main` starts `.github/workflows/deploy.yml`. It deploys a component (`core` or `bots`) when the merge changed it and both files exist:

- `<component>/Dockerfile`: the image is built in CI and pushed to `ghcr.io/kubik-campus/<component>:<commit SHA>`;
- `deploy/<component>/compose.yml`: how the component runs.

Rules for `compose.yml`:

- use the image `ghcr.io/kubik-campus/<component>:${IMAGE_TAG}`;
- give every service a `healthcheck` and a memory limit. If the new version is not healthy in 2 minutes, the previous one is started again and the job is red;
- read secrets with `env_file: /etc/kubik/<component>.env`. This file is created on the server by hand;
- publish ports only on the address that needs them, for example `127.0.0.1:8080:8080`. Ports published by Docker bypass the usual firewall rules.

A return to the previous version does not undo database migrations.

## By hand

Actions → Deploy → Run workflow, on `main`:

- `check`: tests the connection and changes nothing;
- `core` or `bots` with an empty SHA: builds and deploys the current `main`;
- `core` or `bots` with an older SHA of `main`: rollback.

## On the server

`server/kubik-deploy` is installed as `/usr/local/sbin/kubik-deploy`. The CI key can run only this script, and the script accepts only commits that are in `main`. A change of this file does not reach the server by itself: an administrator installs it by hand.
