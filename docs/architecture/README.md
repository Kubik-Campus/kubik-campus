# Architecture

The diagrams are drawn in [draw.io](https://www.drawio.com/). To change one, edit the `.drawio` file, export the PNG again and commit both. Decisions and their reasons are in [`../adr/`](../adr/).

This repository is public: do not add servers, hosting, addresses or storage of copies to the diagrams.

## System context (C4, level 1)

Source: [`c4.drawio`](c4.drawio), page 1.

![System context](c4-1-context.png)

## Containers (C4, level 2)

Source: [`c4.drawio`](c4.drawio), page 2.

![Containers](c4-2-containers.png)

## Core components (C4, level 3)

Source: [`c4.drawio`](c4.drawio), page 3. The reasons are in [ADR 001](../adr/001-hexagonal-core.md).

![Core components](c4-3-core.png)

## Use cases

Source: [`use-case.drawio`](use-case.drawio).

![Use cases](use-case.png)

## Data model

Source: [`data-model.drawio`](data-model.drawio). When the first migrations are merged, the schema in `core/migrations/` is the source of truth, and this diagram follows it.

![Data model](data-model.png)
