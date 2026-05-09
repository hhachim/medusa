# Rapport pair-programming via Git — task `medusa_01_install`

- **Verdict final** : `APPROVED`
- **Itérations**    : 1 / 5
- **Durée**         : 413s (timeout : 2400s)
- **Modèle**        : claude-opus-4-7

## Historique Git de ce run

```
95b1fc21ce review(iter-1): APPROVED
4873c48600 producer(iter-1): Itération 1. Création de `Dockerfile`, `docker-compose.yml`, `.env.example`,
```

---

## Itération 1

### Proposition (Producer)

_(pas de proposal.md à cette itération)_

### Review (Reviewer)

_(pas de review.md à cette itération)_

---

## Livrable final

### `.env.example`

````
# =============================================================================
# Medusa core monorepo — local environment.
# Copy this file: `cp .env.example .env` then adjust values.
# `.env` is gitignored. Never commit real secrets.
# =============================================================================

# -----------------------------------------------------------------------------
# Compose project / images
# -----------------------------------------------------------------------------
# Compose project name — change to run multiple isolated stacks side by side.
COMPOSE_PROJECT_NAME=medusa-core

# Node base image used by the app Dockerfile. Pin major+minor.
NODE_IMAGE=node:20.18-bookworm-slim

# Built dev image name/tag (local only, not pushed).
APP_IMAGE_NAME=medusa-core-dev
APP_IMAGE_TAG=local

# Match your host UID/GID to avoid root-owned files on the bind mount.
# On Linux: run `id -u` and `id -g`. On macOS / Docker Desktop, defaults are fine.
APP_UID=1000
APP_GID=1000

# -----------------------------------------------------------------------------
# Application ports (host side). Change to avoid conflicts on shared machines.
# -----------------------------------------------------------------------------
# Medusa HTTP API (when you run `yarn medusa start` inside the app container).
APP_PORT=9000
# Admin dashboard / Vite dev server when running locally.
ADMIN_PORT=7001

# -----------------------------------------------------------------------------
# Postgres
# -----------------------------------------------------------------------------
POSTGRES_VERSION=15.8-alpine
POSTGRES_PORT=5432
POSTGRES_USER=medusa
POSTGRES_DB=medusa
# REQUIRED. Replace with a strong password before first `up`. Example below
# is a placeholder — regenerate with: `openssl rand -base64 24`.
POSTGRES_PASSWORD=CHANGE_ME_dev_8s7Hk2pQwLrXbNvMcZ
# Named docker volume that holds Postgres data. Change to wipe / isolate.
POSTGRES_DATA_VOLUME=medusa-postgres-data

# -----------------------------------------------------------------------------
# Redis (used by event-bus-redis, cache-redis, workflow-engine-redis,
# locking-redis modules during integration tests).
# -----------------------------------------------------------------------------
REDIS_VERSION=7.4-alpine
REDIS_PORT=6379
# warning|notice|verbose|debug
REDIS_LOG_LEVEL=warning
REDIS_DATA_VOLUME=medusa-redis-data

# -----------------------------------------------------------------------------
# Application runtime
# -----------------------------------------------------------------------------
# development | production
NODE_ENV=development
# error | warn | info | http | debug | silly
LOG_LEVEL=info

# -----------------------------------------------------------------------------
# Secrets — REQUIRED. Generate fresh values for any non-throwaway environment.
# Suggested: `openssl rand -hex 32`.
# -----------------------------------------------------------------------------
JWT_SECRET=CHANGE_ME_dev_jwt_3f9c1e8a2d4b7f6a5c8e1d2b4f6a9c3e
COOKIE_SECRET=CHANGE_ME_dev_cookie_b2d5f7a9c1e3f4a6b8d0c2e4f6a8b1d3
````

### `docker-compose.yml`

````
# Medusa core monorepo — fully dockerized dev environment.
# All ports, credentials and image tags are parametrized via .env.
# See INSTALL.md and .env.example for the full variable reference.

name: ${COMPOSE_PROJECT_NAME:-medusa-core}

services:
  postgres:
    image: postgres:${POSTGRES_VERSION:-15.8-alpine}
    restart: unless-stopped
    environment:
      POSTGRES_USER: ${POSTGRES_USER:-medusa}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:?POSTGRES_PASSWORD must be set in .env}
      POSTGRES_DB: ${POSTGRES_DB:-medusa}
    ports:
      - "${POSTGRES_PORT:-5432}:5432"
    volumes:
      - ${POSTGRES_DATA_VOLUME:-medusa-postgres-data}:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${POSTGRES_USER:-medusa} -d ${POSTGRES_DB:-medusa}"]
      interval: 5s
      timeout: 3s
      retries: 20

  redis:
    image: redis:${REDIS_VERSION:-7.4-alpine}
    restart: unless-stopped
    command: ["redis-server", "--save", "60", "1", "--loglevel", "${REDIS_LOG_LEVEL:-warning}"]
    ports:
      - "${REDIS_PORT:-6379}:6379"
    volumes:
      - ${REDIS_DATA_VOLUME:-medusa-redis-data}:/data
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 5s
      timeout: 3s
      retries: 20

  app:
    build:
      context: .
      dockerfile: Dockerfile
      target: dev
      args:
        NODE_IMAGE: ${NODE_IMAGE:-node:20.18-bookworm-slim}
        APP_UID: ${APP_UID:-1000}
        APP_GID: ${APP_GID:-1000}
    image: ${APP_IMAGE_NAME:-medusa-core-dev}:${APP_IMAGE_TAG:-local}
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
    environment:
      NODE_ENV: ${NODE_ENV:-development}
      LOG_LEVEL: ${LOG_LEVEL:-info}
      # DB wiring used by integration-tests/http and packages/medusa.
      DB_HOST: postgres
      DB_USERNAME: ${POSTGRES_USER:-medusa}
      DB_PASSWORD: ${POSTGRES_PASSWORD}
      DB_NAME: ${POSTGRES_DB:-medusa}
      DATABASE_URL: postgres://${POSTGRES_USER:-medusa}:${POSTGRES_PASSWORD}@postgres:5432/${POSTGRES_DB:-medusa}
      # Redis wiring (event-bus-redis, cache-redis, workflow-engine-redis).
      REDIS_URL: redis://redis:6379
      # Secrets — MUST be overridden in production.
      JWT_SECRET: ${JWT_SECRET:?JWT_SECRET must be set in .env}
      COOKIE_SECRET: ${COOKIE_SECRET:?COOKIE_SECRET must be set in .env}
      # Yarn / Node tuning.
      YARN_ENABLE_GLOBAL_CACHE: "false"
    ports:
      # Optional: expose the Medusa HTTP server when running `medusa start`.
      - "${APP_PORT:-9000}:9000"
      # Optional: admin dashboard / Vite dev server when running locally.
      - "${ADMIN_PORT:-7001}:7001"
    volumes:
      - .:/workspace
      # Anonymous volume preserves node_modules created inside the container,
      # so the host bind-mount does not shadow them.
      - medusa-node-modules:/workspace/node_modules
      - medusa-yarn-cache:/home/medusa/.yarn/berry/cache
    working_dir: /workspace
    # Keep alive; users exec into it (`docker compose exec app bash`).
    command: ["sleep", "infinity"]

volumes:
  medusa-postgres-data:
  medusa-redis-data:
  medusa-node-modules:
  medusa-yarn-cache:
````

### `Dockerfile`

````
# syntax=docker/dockerfile:1.7
# Medusa core monorepo dev container.
# Multi-stage: deps (yarn install) -> dev (interactive shell with built workspace).
# Pinned base image to avoid silent drift; bump deliberately.

ARG NODE_IMAGE=node:20.18-bookworm-slim

# ----- Stage: base ---------------------------------------------------------
# System deps required by some native modules (sharp, node-gyp) and dev UX.
FROM ${NODE_IMAGE} AS base

ENV DEBIAN_FRONTEND=noninteractive \
    YARN_VERSION=3.2.1 \
    PNP_NODE_LINKER=node-modules

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates \
      git \
      python3 \
      make \
      g++ \
      curl \
      bash \
      tini \
 && rm -rf /var/lib/apt/lists/*

# Activate the exact Yarn version declared in package.json (Yarn 3.2.1, Berry).
RUN corepack enable && corepack prepare yarn@${YARN_VERSION} --activate

WORKDIR /workspace

# ----- Stage: deps ---------------------------------------------------------
# Pre-warm the Yarn cache by copying only files that affect dependency
# resolution. Real source is mounted at runtime by docker compose.
FROM base AS deps

# Copy minimal set of files for `yarn install`. We do NOT copy package.json
# of every workspace here (too brittle in this monorepo); instead we rely on
# bind mount + `yarn install` at first `docker compose up`. This stage exists
# to pre-pull the Yarn binary and warm caches.
COPY .yarnrc.yml package.json yarn.lock ./
COPY .yarn ./.yarn

# Best-effort: do not fail the image build if workspace package.jsons are
# missing here. The authoritative `yarn install` happens at runtime against
# the bind-mounted repo.
RUN yarn --version

# ----- Stage: dev ----------------------------------------------------------
# Final image: a long-running shell ready for `yarn install`, `yarn build`,
# `yarn test:integration:*`, etc. The repository is bind-mounted at runtime.
FROM base AS dev

# Non-root user to avoid root-owned files on the host bind mount.
ARG APP_UID=1000
ARG APP_GID=1000
RUN groupadd -g ${APP_GID} medusa \
 && useradd -m -u ${APP_UID} -g ${APP_GID} -s /bin/bash medusa \
 && mkdir -p /workspace /home/medusa/.cache \
 && chown -R medusa:medusa /workspace /home/medusa

USER medusa
WORKDIR /workspace

# tini reaps zombies from `yarn` / `node` child processes.
ENTRYPOINT ["/usr/bin/tini", "--"]

# Default: keep the container alive so the dev can `docker compose exec app bash`.
# Override via `command:` in docker-compose.yml or `docker compose run app <cmd>`.
CMD ["sleep", "infinity"]
````

### `INSTALL.md`

````
# Installation

Fully dockerized setup for the Medusa core monorepo. You only need Docker —
no Node, Yarn, Postgres or Redis on the host.

This setup does **not** replace the existing bare-metal workflow
(`yarn install && yarn build`); it adds an isolated, reproducible alternative.

## Prerequisites

- Docker Engine **24+** (or Docker Desktop / OrbStack / Colima with an
  equivalent engine).
- Docker Compose **v2.20+** (ships with recent Docker Desktop; on Linux
  install the `docker-compose-plugin` package).

Nothing else is required on the host. `make`, Node, Yarn, Postgres and
Redis live inside the containers.

## Quick start

```bash
git clone https://github.com/medusajs/medusa.git && cd medusa
cp .env.example .env                                  # then edit secrets
docker compose up -d --build                          # ~3-5 min the first time
docker compose exec app yarn install                  # install workspace deps
docker compose exec app yarn build                    # build all packages
docker compose exec app bash                          # interactive shell
```

The Medusa HTTP server (when started inside the container) is then
reachable at <http://localhost:9000> (override with `APP_PORT` in `.env`).

## Configuration

All variables live in `.env` (copied from `.env.example`). Compose injects
them into the services. Recommended defaults are local-only — regenerate
all secrets and passwords before any non-throwaway use.

### Compose & images

| Variable               | Default                       | Role                                                                 |
| ---------------------- | ----------------------------- | -------------------------------------------------------------------- |
| `COMPOSE_PROJECT_NAME` | `medusa-core`                 | Compose project name. Change to run multiple stacks side by side.    |
| `NODE_IMAGE`           | `node:20.18-bookworm-slim`    | Node base image for the app build. Pin major+minor only.             |
| `APP_IMAGE_NAME`       | `medusa-core-dev`             | Local tag for the built dev image.                                   |
| `APP_IMAGE_TAG`        | `local`                       | Local tag suffix.                                                    |
| `APP_UID` / `APP_GID`  | `1000` / `1000`               | UID/GID inside the app container — match host to avoid root files.   |

### Ports (host side)

| Variable        | Default | Role                                                       |
| --------------- | ------- | ---------------------------------------------------------- |
| `APP_PORT`      | `9000`  | Medusa HTTP API (when you run `yarn medusa start`).        |
| `ADMIN_PORT`    | `7001`  | Admin dashboard / Vite dev server.                         |
| `POSTGRES_PORT` | `5432`  | Postgres on the host. Bump if `5432` is taken.             |
| `REDIS_PORT`    | `6379`  | Redis on the host.                                         |

### Postgres

| Variable               | Default                  | Role                                                                          |
| ---------------------- | ------------------------ | ----------------------------------------------------------------------------- |
| `POSTGRES_VERSION`     | `15.8-alpine`            | Image tag. Pinned major+minor; avoid `:latest`.                               |
| `POSTGRES_USER`        | `medusa`                 | DB superuser inside the container.                                            |
| `POSTGRES_DB`          | `medusa`                 | Default database created at first boot.                                       |
| `POSTGRES_PASSWORD`    | *(must be set)*          | Required. Generate with `openssl rand -base64 24`. Rotate before prod.        |
| `POSTGRES_DATA_VOLUME` | `medusa-postgres-data`   | Named volume holding DB data. Rename to start fresh.                          |

### Redis

| Variable             | Default              | Role                                                |
| -------------------- | -------------------- | --------------------------------------------------- |
| `REDIS_VERSION`      | `7.4-alpine`         | Image tag. Pinned major+minor.                      |
| `REDIS_LOG_LEVEL`    | `warning`            | `warning`, `notice`, `verbose`, `debug`.            |
| `REDIS_DATA_VOLUME`  | `medusa-redis-data`  | Named volume for Redis persistence.                 |

### Application runtime

| Variable        | Default                | Role                                                              |
| --------------- | ---------------------- | ----------------------------------------------------------------- |
| `NODE_ENV`      | `development`          | `development` locally, `production` in prod.                      |
| `LOG_LEVEL`     | `info`                 | Medusa log level. Use `error` in CI.                              |
| `JWT_SECRET`    | *(must be set)*        | Required. Generate with `openssl rand -hex 32`. Never reuse.      |
| `COOKIE_SECRET` | *(must be set)*        | Required. Same generation rule as `JWT_SECRET`.                   |

`DATABASE_URL`, `REDIS_URL`, `DB_HOST`, `DB_USERNAME`, `DB_PASSWORD`,
`DB_NAME` are derived inside `docker-compose.yml` from the variables above
— do not set them directly in `.env`.

## Services

| Service    | Image                              | Role                                                                                  | Default host port |
| ---------- | ---------------------------------- | ------------------------------------------------------------------------------------- | ----------------- |
| `app`      | built locally from `Dockerfile`    | Dev container with Node 20, Yarn 3.2.1, the repo bind-mounted at `/workspace`.        | `APP_PORT` 9000   |
| `postgres` | `postgres:${POSTGRES_VERSION}`     | Primary database for the framework, integration tests and any local Medusa instance.  | `POSTGRES_PORT`   |
| `redis`    | `redis:${REDIS_VERSION}`           | Backing store for `event-bus-redis`, `cache-redis`, `workflow-engine-redis`, locking. | `REDIS_PORT`      |

Volumes:

- `medusa-postgres-data` — Postgres data files.
- `medusa-redis-data` — Redis AOF / RDB.
- `medusa-node-modules` — preserves `node_modules` inside the container so
  the host bind mount does not shadow it.
- `medusa-yarn-cache` — Yarn Berry cache, persisted across rebuilds.

## Common operations

```bash
# Tail logs of one or all services.
docker compose logs -f app
docker compose logs -f

# Open an interactive shell in the dev container.
docker compose exec app bash

# Run any yarn command without entering a shell.
docker compose exec app yarn install
docker compose exec app yarn build
docker compose exec app yarn test
docker compose exec app yarn test:integration:http

# psql into the database.
docker compose exec postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"

# redis-cli into Redis.
docker compose exec redis redis-cli

# Stop everything (keep data).
docker compose down

# Stop and wipe Postgres / Redis / node_modules / Yarn cache.
docker compose down -v

# Rebuild the app image (after Dockerfile changes).
docker compose build --no-cache app
```

## Troubleshooting

### Port already in use (`Bind for 0.0.0.0:5432 failed`)

Another Postgres / Redis / Medusa instance is bound on the host port.
Pick a free port in `.env` and re-up:

```bash
# .env
POSTGRES_PORT=55432
REDIS_PORT=56379
APP_PORT=19000
```

```bash
docker compose down
docker compose up -d
```

### Stale build cache (`yarn install` resolves wrong versions)

Compose caches image layers aggressively. After bumping `node`, `yarn` or
patching `package.json`, rebuild without cache:

```bash
docker compose build --no-cache app
docker compose up -d --force-recreate app
```

If `node_modules` itself is suspect, recreate the named volume:

```bash
docker compose down -v
docker compose up -d --build
docker compose exec app yarn install
```

### `app` exits or hangs because Postgres / Redis is not ready

`app` declares `depends_on` with `condition: service_healthy` for both
`postgres` and `redis`, so it waits for their healthchecks. If `app`
still misbehaves, inspect the dependencies first:

```bash
docker compose ps
docker compose logs postgres
docker compose logs redis
```

A common cause is `POSTGRES_PASSWORD` being empty in `.env` — the compose
file enforces `${POSTGRES_PASSWORD:?...}` and will refuse to start until
it is set.

### `yarn install` or `yarn build` fails with `EACCES` on bind mount

The container user (`medusa`, UID `1000` by default) cannot write to a
host directory owned by another UID. On Linux, set `APP_UID` / `APP_GID`
in `.env` to match `id -u` / `id -g`, then rebuild:

```bash
docker compose build --no-cache app
docker compose up -d --force-recreate app
```
````

