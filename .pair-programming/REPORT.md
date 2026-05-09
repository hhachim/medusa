# Rapport pair-programming via Git — task `medusa_01_install`

- **Verdict final** : `APPROVED`
- **Itérations**    : 1 / 5
- **Durée**         : 389s (timeout : 2400s)
- **Modèle**        : claude-opus-4-7

## Historique Git de ce run

```
2f51cc2dfb review(iter-1): APPROVED
b999c7476c producer(iter-1): Première version. Le repo cible est le **monorepo `medusajs/medusa`** (yarn 3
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
# Medusa monorepo — Docker dev environment
# Copy to `.env` and adjust. Never commit `.env`.
#   cp .env.example .env
# All values are consumed by docker-compose.yml.
# =============================================================================

# ---- Compose / project isolation ---------------------------------------------
# Lets several developers / clones coexist on the same host without volume,
# network or container name collisions. Change per clone if needed.
COMPOSE_PROJECT_NAME=medusa-dev

# ---- Image versions (pinned, reproducible) -----------------------------------
NODE_VERSION=20.18
POSTGRES_VERSION=15.8
REDIS_VERSION=7.4

# Local image name/tag built from ./Dockerfile (no registry push expected).
APP_IMAGE=medusa-dev
APP_IMAGE_TAG=local

# ---- Host UID/GID for the in-container `node` user ---------------------------
# Match your host user so files written via bind-mount stay editable on the
# host. On Linux: `id -u` / `id -g`. On macOS / Docker Desktop: leave 1000.
APP_UID=1000
APP_GID=1000

# ---- Host port mappings (change to avoid collisions across stacks) ----------
# Postgres exposed on the host (set to a free port if 5432 is busy).
POSTGRES_PORT=5432
# Redis exposed on the host.
REDIS_PORT=6379
# Medusa HTTP server (only used if you actually start one inside the container).
MEDUSA_PORT=9000
# Port the Medusa server binds to inside the container (rarely changed).
MEDUSA_INTERNAL_PORT=9000

# ---- Postgres credentials ----------------------------------------------------
POSTGRES_USER=medusa
POSTGRES_DB=medusa
# REQUIRED. Example below is a 32-byte hex placeholder; regenerate before any
# non-local use:  openssl rand -hex 32
POSTGRES_PASSWORD=4f1c2d8e9a7b3c5d6e0f1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b1c2d

# ---- Redis credentials -------------------------------------------------------
# REQUIRED. Regenerate before any non-local use: openssl rand -hex 32
REDIS_PASSWORD=9b8a7c6d5e4f3a2b1c0d9e8f7a6b5c4d3e2f1a0b9c8d7e6f5a4b3c2d1e0f9a8b

# ---- Medusa runtime secrets --------------------------------------------------
# Required by Medusa server packages. REGENERATE for any deployed environment.
#   openssl rand -hex 64
JWT_SECRET=CHANGE_ME_dev_only_jwt_4f1c2d8e9a7b3c5d6e0f1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b1c2d
COOKIE_SECRET=CHANGE_ME_dev_only_cookie_9b8a7c6d5e4f3a2b1c0d9e8f7a6b5c4d3e2f1a0b9c8d7e6f5a4b3c2d1e0f9a8b

# ---- Runtime knobs -----------------------------------------------------------
NODE_ENV=development
# error | warn | info | debug | trace
LOG_LEVEL=info

# ---- Volume names (rename to keep multiple clones isolated) ------------------
POSTGRES_DATA_VOLUME=postgres_data
REDIS_DATA_VOLUME=redis_data
````

### `docker-compose.yml`

````
# Dev environment for the Medusa monorepo.
# Services:
#   - app      : Node 20 + Yarn 3.2.1 (toolchain, source bind-mounted)
#   - postgres : required by integration tests and any Medusa runtime work
#   - redis    : optional, required by *-redis modules / integration tests
#
# All ports / credentials / images are parameterised via .env (see .env.example).
# Run:  cp .env.example .env && docker compose up -d

name: ${COMPOSE_PROJECT_NAME:-medusa-dev}

services:
  postgres:
    image: postgres:${POSTGRES_VERSION:-15.8}-alpine
    restart: unless-stopped
    environment:
      POSTGRES_USER: ${POSTGRES_USER:-medusa}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:?POSTGRES_PASSWORD must be set in .env}
      POSTGRES_DB: ${POSTGRES_DB:-medusa}
    ports:
      - "${POSTGRES_PORT:-5432}:5432"
    volumes:
      - ${POSTGRES_DATA_VOLUME:-postgres_data}:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${POSTGRES_USER:-medusa} -d ${POSTGRES_DB:-medusa}"]
      interval: 5s
      timeout: 5s
      retries: 20

  redis:
    image: redis:${REDIS_VERSION:-7.4}-alpine
    restart: unless-stopped
    command: ["redis-server", "--requirepass", "${REDIS_PASSWORD:?REDIS_PASSWORD must be set in .env}"]
    ports:
      - "${REDIS_PORT:-6379}:6379"
    volumes:
      - ${REDIS_DATA_VOLUME:-redis_data}:/data
    healthcheck:
      test: ["CMD", "redis-cli", "-a", "${REDIS_PASSWORD}", "PING"]
      interval: 5s
      timeout: 5s
      retries: 20

  app:
    build:
      context: .
      dockerfile: Dockerfile
      args:
        NODE_VERSION: ${NODE_VERSION:-20.18}
        APP_UID: ${APP_UID:-1000}
        APP_GID: ${APP_GID:-1000}
    image: ${APP_IMAGE:-medusa-dev}:${APP_IMAGE_TAG:-local}
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
    environment:
      NODE_ENV: ${NODE_ENV:-development}
      LOG_LEVEL: ${LOG_LEVEL:-info}
      # Composed connection strings consumed by Medusa packages / tests.
      DATABASE_URL: postgres://${POSTGRES_USER:-medusa}:${POSTGRES_PASSWORD}@postgres:5432/${POSTGRES_DB:-medusa}
      REDIS_URL: redis://:${REDIS_PASSWORD}@redis:6379
      # Variables consumed by integration-tests/setup-env.js
      DB_HOST: postgres
      DB_USERNAME: ${POSTGRES_USER:-medusa}
      DB_PASSWORD: ${POSTGRES_PASSWORD}
      # Default port a Medusa server would bind to inside the container.
      PORT: ${MEDUSA_INTERNAL_PORT:-9000}
      # Secrets consumed when the developer scaffolds / runs an actual app.
      JWT_SECRET: ${JWT_SECRET:?JWT_SECRET must be set in .env}
      COOKIE_SECRET: ${COOKIE_SECRET:?COOKIE_SECRET must be set in .env}
    ports:
      # Host port mapping for any Medusa server the dev decides to start
      # from inside the container (e.g. yarn workspace ... start).
      - "${MEDUSA_PORT:-9000}:${MEDUSA_INTERNAL_PORT:-9000}"
    volumes:
      # Source tree is bind-mounted so edits on the host hot-reload inside.
      - .:/workspace:cached
      # node_modules in named volumes to keep host fs clean and avoid the
      # macOS bind-mount perf hit on huge dependency trees.
      - app_node_modules:/workspace/node_modules
      - app_yarn_cache:/home/node/.yarn/berry/cache

volumes:
  postgres_data:
  redis_data:
  app_node_modules:
  app_yarn_cache:
````

### `Dockerfile`

````
# syntax=docker/dockerfile:1.7

# Dev image for the Medusa monorepo: Node 20 + Yarn 3.2.1 (via corepack).
# This is NOT a production runtime: this monorepo ships @medusajs/* packages,
# it is not a deployable app. The image provides the toolchain to install,
# build and test the workspaces.

# ---- base: pinned Node, system deps for native builds (pg, sharp, swc...) ----
ARG NODE_VERSION=20.18
FROM node:${NODE_VERSION}-bookworm-slim AS base

# Tools needed by some yarn install steps (node-gyp, prisma, sharp, etc.).
# Pinned package list; no apt cache leftovers.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      git \
      python3 \
      make \
      g++ \
      ca-certificates \
      curl \
      tini \
 && rm -rf /var/lib/apt/lists/*

# Yarn berry (3.2.1) is shipped in-repo via .yarn/releases; corepack just
# needs to be enabled to honour the "packageManager" field of package.json.
RUN corepack enable

WORKDIR /workspace

# Non-root user matched to the typical host UID/GID so bind-mounted files
# stay editable from the host without chown gymnastics.
ARG APP_UID=1000
ARG APP_GID=1000
RUN groupmod -g "${APP_GID}" node 2>/dev/null || true \
 && usermod  -u "${APP_UID}" -g "${APP_GID}" node 2>/dev/null || true \
 && chown -R node:node /workspace

USER node

# Default command keeps the container alive; the developer drives the
# workflow via `docker compose exec app yarn ...`.
ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["sleep", "infinity"]
````

### `INSTALL.md`

````
# Installation

A 100% Dockerised dev environment for the Medusa monorepo. You only need
Docker on the host: Node, Yarn, PostgreSQL and Redis all run in containers.

> This repository ships the `@medusajs/*` packages — it is **not** a
> deployable Medusa application. The setup below provides the toolchain
> (Node 20 + Yarn 3.2.1) and backing services (Postgres, Redis) needed to
> install dependencies, build packages, and run unit / integration tests.
> The pre-existing bare-metal workflow (`yarn install && yarn build` on
> the host) is unchanged.

## Prerequisites

- Docker Engine **>= 24.0** (Docker Desktop, OrbStack, Colima, or native).
- Docker Compose **v2** (ships with Docker Desktop / `docker compose` plugin).

Nothing else. No host install of Node, Yarn, Postgres or Redis is required.

## Quick start

```bash
git clone <this-repo> medusa && cd medusa
cp .env.example .env
docker compose up -d --build
docker compose exec app yarn install
docker compose exec app yarn build
```

App container is reachable via `docker compose exec app bash`. Postgres is
exposed on `localhost:${POSTGRES_PORT}` (default `5432`), Redis on
`localhost:${REDIS_PORT}` (default `6379`).

## Configuration

All values come from `.env` (copied from `.env.example`). Override any
variable to isolate parallel stacks (different ports, project name,
volume names).

### Project / images

| Variable | Default | Role | Local | Prod |
| --- | --- | --- | --- | --- |
| `COMPOSE_PROJECT_NAME` | `medusa-dev` | Compose project namespace (containers, network, volumes) | `medusa-dev` | n/a |
| `NODE_VERSION` | `20.18` | Pinned Node base image tag | `20.18` | pin to release line |
| `POSTGRES_VERSION` | `15.8` | Pinned Postgres image tag | `15.8` | match prod major |
| `REDIS_VERSION` | `7.4` | Pinned Redis image tag | `7.4` | match prod major |
| `APP_IMAGE` / `APP_IMAGE_TAG` | `medusa-dev` / `local` | Local image name built from `Dockerfile` | as-is | n/a |
| `APP_UID` / `APP_GID` | `1000` / `1000` | UID/GID for in-container `node` user; match host (`id -u`/`id -g`) | host id | n/a |

### Ports (host side, set to any free port to avoid collisions)

| Variable | Default | Service | Local | Prod |
| --- | --- | --- | --- | --- |
| `POSTGRES_PORT` | `5432` | Postgres on the host | free port | not exposed |
| `REDIS_PORT` | `6379` | Redis on the host | free port | not exposed |
| `MEDUSA_PORT` | `9000` | Medusa HTTP server on the host | free port | behind reverse proxy |
| `MEDUSA_INTERNAL_PORT` | `9000` | Port Medusa binds to inside the container | `9000` | `9000` |

### Credentials and secrets (no defaults — must be set in `.env`)

| Variable | Role | Local | Prod |
| --- | --- | --- | --- |
| `POSTGRES_USER` | Postgres role | `medusa` | dedicated user |
| `POSTGRES_DB` | Database name | `medusa` | dedicated db |
| `POSTGRES_PASSWORD` | Postgres password | random hex | secret manager |
| `REDIS_PASSWORD` | Redis `requirepass` | random hex | secret manager |
| `JWT_SECRET` | Medusa JWT signing key | random 64-byte hex | secret manager |
| `COOKIE_SECRET` | Medusa cookie signing key | random 64-byte hex | secret manager |

Generate strong values with `openssl rand -hex 32` (or `64` for JWT/cookie).

### Runtime knobs

| Variable | Default | Role | Local | Prod |
| --- | --- | --- | --- | --- |
| `NODE_ENV` | `development` | Node mode | `development` | `production` |
| `LOG_LEVEL` | `info` | App log verbosity | `info` / `debug` | `warn` |
| `POSTGRES_DATA_VOLUME` | `postgres_data` | Named volume for Postgres data (rename to fork data) | as-is | managed disk |
| `REDIS_DATA_VOLUME` | `redis_data` | Named volume for Redis data | as-is | managed disk |

## Services

| Service | Image | Role | Default host port | Volumes |
| --- | --- | --- | --- | --- |
| `app` | `medusa-dev:local` (built from `./Dockerfile`) | Toolchain container (Node 20 + Yarn 3.2.1). Source bind-mounted at `/workspace`. Stays alive via `sleep infinity`; you drive it with `docker compose exec app ...` | `${MEDUSA_PORT}` (only if you start a Medusa server inside) | `.:/workspace`, `app_node_modules`, `app_yarn_cache` |
| `postgres` | `postgres:15.8-alpine` | Required for integration tests and any Medusa app run inside `app` | `${POSTGRES_PORT}` | `${POSTGRES_DATA_VOLUME}` |
| `redis` | `redis:7.4-alpine` | Required by `*-redis` modules and their integration tests; safe to leave running otherwise | `${REDIS_PORT}` | `${REDIS_DATA_VOLUME}` |

Both `postgres` and `redis` declare healthchecks; `app` waits on
`service_healthy` before starting.

## Common operations

```bash
# Tail logs
docker compose logs -f app
docker compose logs -f postgres

# Open a shell in the toolchain container
docker compose exec app bash

# Install / build / test
docker compose exec app yarn install
docker compose exec app yarn build
docker compose exec app yarn test
docker compose exec app yarn test:integration:packages:fast

# psql against the dev database
docker compose exec postgres psql -U "${POSTGRES_USER:-medusa}" -d "${POSTGRES_DB:-medusa}"

# Stop everything (keep data)
docker compose stop

# Full reset: remove containers, networks AND named volumes (DB wiped)
docker compose down -v
```

## Troubleshooting

**Port already in use** — symptoms: `bind: address already in use` on
`docker compose up`. Cause: another stack already binds `5432`, `6379` or
`9000` on the host. Fix: edit `.env` and set free ports, e.g.
`POSTGRES_PORT=55432`, `REDIS_PORT=56379`, `MEDUSA_PORT=59000`, then
`docker compose up -d`. Internal container ports never change.

**Build fails with stale cache** — symptoms: `yarn install` fails with a
package version mismatch after pulling new commits, or the `app` image
keeps an outdated apt layer. Fix: rebuild without cache and recreate the
container:
`docker compose build --no-cache app && docker compose up -d --force-recreate app`.

**`app` exits immediately with `database "medusa" does not exist` or
connection refused** — symptoms: `app` starts before Postgres / Redis is
ready. Diagnose: `docker compose ps` (check `STATUS` column for
`healthy`) and `docker compose logs postgres`. The compose file already
declares `depends_on: { postgres: service_healthy, redis: service_healthy }`
plus healthchecks; if Postgres is unhealthy, it almost always means a
stale `${POSTGRES_DATA_VOLUME}` from a prior run with different
credentials. Fix: `docker compose down -v` then `docker compose up -d`.

**Missing variable error like `POSTGRES_PASSWORD must be set in .env`** —
symptoms: compose refuses to start, complaining about a `:?` variable.
Cause: you skipped `cp .env.example .env`, or removed a required
variable. Fix: re-copy `.env.example` and fill in the secrets.
````

