# Rapport pair-programming via Git — task `medusa_01_install`

- **Verdict final** : `APPROVED`
- **Itérations**    : 1 / 5
- **Durée**         : 323s (timeout : 2400s)
- **Modèle**        : claude-opus-4-7

## Historique Git de ce run

```
bbbd4a052b review(iter-1): APPROVED
8b56bb0ed7 producer(iter-1): **1.** Première proposition. Livrables ajoutés à la racine : `Dockerfile`
```

---

## Itération 1

### Proposition (Producer)

_(pas de proposal.md à cette itération)_

### Review (Reviewer)

_(pas de review.md à cette itération)_

---

## Livrable final

### `.dockerignore`

````
.git
.github
.pair-programming
**/node_modules
**/dist
**/build
**/.turbo
**/.next
**/.medusa
.yarn/cache
.yarn/install-state.gz
.yarn/build-state.yml
.env
.env.*
!.env.example
*.log
.DS_Store
.idea
.vscode
output.txt
thoughts
memory
````

### `.env.example`

````
# =============================================================================
# Medusa core monorepo - dockerized dev environment
# Copy this file to `.env` (`.env` is gitignored) and adjust values.
# Every variable referenced by docker-compose.yml or the Dockerfile is listed.
# =============================================================================

# ----- Compose project ------------------------------------------------------
# Used as Docker resource prefix. Change it to run several copies of this
# repo in parallel (e.g. medusa-feat-x, medusa-feat-y).
COMPOSE_PROJECT_NAME=medusa

# ----- Image versions (pin majors; never use :latest) -----------------------
# Node base image tag for the app workspace. Must satisfy `engines.node>=20`.
NODE_VERSION=20-alpine
# Postgres image tag. Medusa is tested against Postgres 14+.
POSTGRES_VERSION=15.8-alpine
# Redis image tag. Medusa Redis modules target Redis 6+.
REDIS_VERSION=7.4-alpine

# Internal image name produced by `docker compose build`.
APP_IMAGE=medusa-core-dev
APP_IMAGE_TAG=local

# ----- Host port mappings (change to avoid conflicts with other projects) ---
# Medusa server port (only used if you boot a Medusa app inside the workspace).
APP_PORT=9000
# Postgres port exposed on the host. Bump (e.g. 5433) if 5432 is taken.
POSTGRES_PORT=5432
# Redis port exposed on the host.
REDIS_PORT=6379

# ----- Service-to-service hostnames (rarely changed) ------------------------
# Hostname the app container uses to reach Postgres. Keep `postgres` unless
# you rename the service.
DB_HOST=postgres
# Hostname the app container uses to reach Redis.
REDIS_HOST=redis

# ----- Postgres credentials -------------------------------------------------
POSTGRES_USER=medusa
POSTGRES_DB=medusa
# REGENERATE before any non-local use. Example below is a long pseudo-random
# placeholder, NOT a safe production value.
POSTGRES_PASSWORD=ch4nge-me-7e2f9a4c1bd85a3f0e6c

# ----- Application secrets --------------------------------------------------
# JWT signing secret used by `@medusajs/medusa` HTTP layer / integration tests.
# REGENERATE for prod (e.g. `openssl rand -hex 32`).
JWT_SECRET=ch4nge-me-jwt-9b1d7e3a4f2c8a6e0d5b1f7c2a8e9d0b4c6f1a3e
# Cookie signing secret. REGENERATE for prod.
COOKIE_SECRET=ch4nge-me-cookie-3e5a8c1f0b2d9e7a4c6b8f1d3a5e7c9b0d2f4a6e

# ----- Runtime knobs --------------------------------------------------------
NODE_ENV=development
# Pino-style level: trace|debug|info|warn|error|fatal.
LOG_LEVEL=info

# ----- Persistence paths ----------------------------------------------------
# Default: named Docker volumes. Set to a host path (e.g. ./.data/postgres)
# to inspect / back up data from the host.
POSTGRES_DATA_PATH=postgres_data
REDIS_DATA_PATH=redis_data
````

### `docker-compose.yml`

````
# Dev-workspace orchestration for the Medusa core monorepo.
# All values are sourced from `.env` (copy `.env.example` first).

services:
  app:
    build:
      context: .
      dockerfile: Dockerfile
      target: dev
      args:
        NODE_VERSION: ${NODE_VERSION:-20-alpine}
    image: ${APP_IMAGE:-medusa-core-dev}:${APP_IMAGE_TAG:-local}
    container_name: ${COMPOSE_PROJECT_NAME:-medusa}-app
    environment:
      NODE_ENV: ${NODE_ENV:-development}
      LOG_LEVEL: ${LOG_LEVEL:-info}
      # Integration-tests Postgres (read by integration-tests/setup-env.js)
      DB_HOST: ${DB_HOST:-postgres}
      DB_USERNAME: ${POSTGRES_USER:-medusa}
      DB_PASSWORD: ${POSTGRES_PASSWORD:?set POSTGRES_PASSWORD in .env}
      # Generic DATABASE_URL for the framework / commands
      DATABASE_URL: postgres://${POSTGRES_USER:-medusa}:${POSTGRES_PASSWORD}@${DB_HOST:-postgres}:5432/${POSTGRES_DB:-medusa}
      # Redis (workflow-engine-redis, event-bus-redis, cache-redis)
      REDIS_URL: redis://${REDIS_HOST:-redis}:6379
      # Secrets used by integration tests / dev server
      JWT_SECRET: ${JWT_SECRET:?set JWT_SECRET in .env}
      COOKIE_SECRET: ${COOKIE_SECRET:?set COOKIE_SECRET in .env}
    ports:
      # Medusa server port — only used if you boot a Medusa app inside the
      # workspace (e.g. `yarn medusa develop` from a generated project).
      - "${APP_PORT:-9000}:9000"
    volumes:
      - .:/workspace
      - app_node_modules:/workspace/node_modules
      - app_yarn_cache:/workspace/.yarn/cache
    working_dir: /workspace
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
    tty: true
    stdin_open: true

  postgres:
    image: postgres:${POSTGRES_VERSION:-15.8-alpine}
    container_name: ${COMPOSE_PROJECT_NAME:-medusa}-postgres
    environment:
      POSTGRES_USER: ${POSTGRES_USER:-medusa}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:?set POSTGRES_PASSWORD in .env}
      POSTGRES_DB: ${POSTGRES_DB:-medusa}
    ports:
      - "${POSTGRES_PORT:-5432}:5432"
    volumes:
      - ${POSTGRES_DATA_PATH:-postgres_data}:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${POSTGRES_USER:-medusa} -d ${POSTGRES_DB:-medusa}"]
      interval: 5s
      timeout: 5s
      retries: 10

  redis:
    image: redis:${REDIS_VERSION:-7.4-alpine}
    container_name: ${COMPOSE_PROJECT_NAME:-medusa}-redis
    command: ["redis-server", "--appendonly", "yes"]
    ports:
      - "${REDIS_PORT:-6379}:6379"
    volumes:
      - ${REDIS_DATA_PATH:-redis_data}:/data
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 5s
      timeout: 3s
      retries: 10

volumes:
  app_node_modules:
  app_yarn_cache:
  postgres_data:
  redis_data:
````

### `Dockerfile`

````
# syntax=docker/dockerfile:1.7
# Dev-workspace image for the Medusa core monorepo.
# This is NOT a runtime application image: the repo is the monorepo of
# Medusa packages, not a Medusa server. The container stays alive so
# developers can `docker compose exec app yarn ...` against it.

ARG NODE_VERSION=20-alpine

# ---- builder: produces node_modules with the bundled Yarn 3.2.1 -----------
FROM node:${NODE_VERSION} AS builder

RUN apk add --no-cache \
        bash \
        git \
        python3 \
        make \
        g++ \
        libc6-compat \
        postgresql-client

WORKDIR /workspace

# Copy only the bits Yarn 3 needs to resolve before the rest of the tree.
# This maximizes Docker layer caching across rebuilds.
COPY .yarnrc.yml package.json yarn.lock ./
COPY .yarn/releases ./.yarn/releases
COPY .yarn/plugins ./.yarn/plugins
COPY .yarn/patches ./.yarn/patches

# Workspaces require their package.json files to be present at install time.
COPY packages ./packages
COPY integration-tests ./integration-tests
COPY www ./www

RUN corepack enable \
 && yarn install --immutable

# ---- dev: image used by docker compose for an interactive workspace -------
FROM node:${NODE_VERSION} AS dev

ENV NODE_ENV=development \
    YARN_CACHE_FOLDER=/workspace/.yarn/cache

RUN apk add --no-cache \
        bash \
        git \
        python3 \
        make \
        g++ \
        libc6-compat \
        postgresql-client \
        tini

WORKDIR /workspace

# Bring the resolved node_modules + yarn binary over from the builder.
COPY --from=builder /workspace /workspace

RUN corepack enable

EXPOSE 9000

# Default command: idle so `docker compose exec app ...` works from the host.
# Override with `command:` in compose or `docker compose run app <cmd>` for
# one-shot tasks.
ENTRYPOINT ["/sbin/tini", "--"]
CMD ["tail", "-f", "/dev/null"]
````

### `INSTALL.md`

````
# Installation

This guide brings up a fully dockerized development environment for the
Medusa core monorepo. The container ships Node 20 + Yarn 3.2.1 with
`node_modules` already installed, plus a Postgres and Redis service used by
integration tests and the `workflow-engine-redis` / `event-bus-redis` /
`cache-redis` modules.

> Note: this monorepo is not a runnable Medusa server on its own — it
> contains the framework packages. The workspace container is meant for
> building, testing, and developing those packages. To boot a Medusa
> application, use `create-medusa-app` and point its `DATABASE_URL` /
> `REDIS_URL` at the services started here.

## Prerequisites

- Docker Engine **24+** (Docker Desktop, OrbStack, Colima, or Linux Docker)
- Docker Compose **v2.20+** (bundled with Docker Desktop / OrbStack;
  `docker compose version` to check)

Nothing else is required on the host. No Node, Yarn, Postgres, or Redis
install needed.

## Quick start

```bash
git clone https://github.com/medusajs/medusa.git && cd medusa
cp .env.example .env
docker compose build
docker compose up -d
docker compose exec app yarn build
```

Verify the workspace is alive:

```bash
docker compose exec app yarn --version   # → 3.2.1
```

The Medusa server port is exposed on `http://localhost:${APP_PORT}` (default
`9000`) but only serves traffic when you start a Medusa app inside the
workspace container.

## Configuration

All settings live in `.env`. Defaults are safe for local use except
secrets, which must be regenerated for any non-local environment.

### Image versions

| Variable           | Default          | Role                                       |
| ------------------ | ---------------- | ------------------------------------------ |
| `NODE_VERSION`     | `20-alpine`      | Base image tag for the app workspace.      |
| `POSTGRES_VERSION` | `15.8-alpine`    | Postgres image tag. Medusa supports 14+.   |
| `REDIS_VERSION`    | `7.4-alpine`     | Redis image tag. Medusa supports 6+.       |
| `APP_IMAGE`        | `medusa-core-dev`| Local image name produced by build.        |
| `APP_IMAGE_TAG`    | `local`          | Local image tag.                           |

### Ports (host side — change to avoid conflicts)

| Variable        | Default | Role                                         |
| --------------- | ------- | -------------------------------------------- |
| `APP_PORT`      | `9000`  | Medusa HTTP server (when booted in app).     |
| `POSTGRES_PORT` | `5432`  | Postgres exposed on the host.                |
| `REDIS_PORT`    | `6379`  | Redis exposed on the host.                   |

### Credentials & secrets

| Variable            | Default (example)                                   | Role                                 | Local        | Prod                          |
| ------------------- | --------------------------------------------------- | ------------------------------------ | ------------ | ----------------------------- |
| `POSTGRES_USER`     | `medusa`                                            | Postgres role.                       | keep         | use a dedicated app role      |
| `POSTGRES_DB`       | `medusa`                                            | Database name.                       | keep         | per-env DB                    |
| `POSTGRES_PASSWORD` | `ch4nge-me-7e2f9a4c…`                               | Postgres password.                   | keep example | **regenerate** (`openssl rand -hex 24`) |
| `JWT_SECRET`        | `ch4nge-me-jwt-…`                                   | JWT signing key.                     | keep example | **regenerate** (`openssl rand -hex 32`) |
| `COOKIE_SECRET`     | `ch4nge-me-cookie-…`                                | Cookie signing key.                  | keep example | **regenerate** (`openssl rand -hex 32`) |

### Runtime & networking

| Variable               | Default          | Role                                                |
| ---------------------- | ---------------- | --------------------------------------------------- |
| `NODE_ENV`             | `development`    | Standard Node env.                                  |
| `LOG_LEVEL`            | `info`           | Pino level (`trace|debug|info|warn|error|fatal`).   |
| `DB_HOST`              | `postgres`       | Hostname the app uses to reach Postgres.            |
| `REDIS_HOST`           | `redis`          | Hostname the app uses to reach Redis.               |
| `COMPOSE_PROJECT_NAME` | `medusa`         | Resource prefix; change to run multiple checkouts.  |
| `POSTGRES_DATA_PATH`   | `postgres_data`  | Named volume or host path for Postgres data.        |
| `REDIS_DATA_PATH`      | `redis_data`     | Named volume or host path for Redis data.           |

## Services

| Service    | Image                              | Default host port | Volume(s)                                  | Role                                                                   |
| ---------- | ---------------------------------- | ----------------- | ------------------------------------------ | ---------------------------------------------------------------------- |
| `app`      | `medusa-core-dev:local` (built)    | `9000`            | bind `.:/workspace`, `app_node_modules`, `app_yarn_cache` | Dev workspace: Node 20 + Yarn 3.2.1, source mounted live, idle by default. |
| `postgres` | `postgres:15.8-alpine`             | `5432`            | `postgres_data`                            | Database used by integration tests and any Medusa app booted in `app`. |
| `redis`    | `redis:7.4-alpine` (AOF enabled)   | `6379`            | `redis_data`                               | Backend for `workflow-engine-redis`, `event-bus-redis`, `cache-redis`. |

Healthchecks gate the app on Postgres and Redis being ready (`depends_on:
condition: service_healthy`).

## Common operations

```bash
# Tail logs of one service
docker compose logs -f app
docker compose logs -f postgres

# Open a shell in the workspace
docker compose exec app bash

# Run a yarn script (build, test, lint)
docker compose exec app yarn build
docker compose exec app yarn workspace @medusajs/medusa test
docker compose exec app yarn lint

# Run integration tests against the bundled Postgres
docker compose exec app yarn test:integration:packages

# Open psql against the bundled Postgres
docker compose exec postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"

# Stop everything but keep volumes
docker compose stop

# Full reset (drops Postgres + Redis data + node_modules)
docker compose down -v
```

## Troubleshooting

### Port already in use

Symptom: `Bind for 0.0.0.0:5432 failed: port is already allocated`.

Another Postgres / app is using the port. Pick a free one in `.env`:

```bash
echo "POSTGRES_PORT=5433" >> .env
echo "APP_PORT=9001"      >> .env
docker compose up -d
```

To run a second checkout side-by-side, also bump `COMPOSE_PROJECT_NAME`
(e.g. `medusa-feat-x`) so container names don't collide.

### Build cached against stale dependencies

Symptom: `yarn install` was changed but the image keeps the old
`node_modules`, or you see odd resolution errors.

```bash
docker compose build --no-cache app
docker compose up -d --force-recreate app
```

### A service won't start because of a dependency

Symptom: `app` keeps restarting; `postgres` is `unhealthy`.

```bash
docker compose ps                      # see which one is unhealthy
docker compose logs postgres           # inspect the failing service first
docker compose logs app                # then the dependent one
```

The compose file declares `depends_on: { condition: service_healthy }` for
both `postgres` and `redis`. If `postgres` cannot start (most often: a
volume initialized with a different `POSTGRES_PASSWORD` than the current
`.env`), reset it:

```bash
docker compose down -v   # drops the postgres_data volume
docker compose up -d
```

### Yarn cache / `node_modules` look corrupt

```bash
docker compose down
docker volume rm "${COMPOSE_PROJECT_NAME:-medusa}_app_node_modules" \
                 "${COMPOSE_PROJECT_NAME:-medusa}_app_yarn_cache"
docker compose build --no-cache app
docker compose up -d
```
````

