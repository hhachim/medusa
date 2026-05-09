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
