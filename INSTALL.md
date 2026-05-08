# Installation

This document describes how to run the Medusa monorepo (this repository)
entirely in Docker. You only need Docker on your machine — Node.js, Yarn,
PostgreSQL and Redis all run inside containers.

> The repo is a Yarn 3 workspace of packages, not a single runnable app.
> The Docker setup gives you a **dev container** (`workspace`) with Node 20
> and Yarn 3.2.1, plus the backing services (`postgres`, `redis`) used by the
> integration tests in `packages/medusa-test-utils` and
> `packages/modules/workflow-engine-redis`.

## Prerequisites

- **Docker Engine** ≥ 24.0 (Docker Desktop, OrbStack, Colima, or native Linux).
- **Docker Compose** v2 (`docker compose ...`, bundled with recent Docker).

Nothing else. No Node, no Yarn, no Postgres on the host.

## Quick start

```bash
git clone https://github.com/medusajs/medusa.git && cd medusa
cp .env.example .env
docker compose up -d --build
docker compose logs -f workspace   # wait until you see "workspace ready"
docker compose exec workspace yarn build
```

Then exec into the container to run anything else:

```bash
docker compose exec workspace bash
```

`yarn install` runs automatically the first time the `workspace` service
starts. Postgres and Redis are reachable from inside the container at
`postgres:5432` and `redis:6379`.

## Configuration

All variables live in `.env`. Defaults below assume a single dev on
`127.0.0.1`. Change ports if you run several Medusa checkouts in parallel.

### Compose / images

| Variable               | Default              | Role                                                        |
|------------------------|----------------------|-------------------------------------------------------------|
| `COMPOSE_PROJECT_NAME` | `medusa-dev`         | Isolates containers/volumes between checkouts.              |
| `NODE_VERSION`         | `20.18-alpine`       | Base image for the workspace container.                     |
| `POSTGRES_VERSION`     | `15.8-alpine`        | Postgres image tag.                                         |
| `REDIS_VERSION`        | `7.4-alpine`         | Redis image tag.                                            |
| `WORKSPACE_IMAGE`      | `medusa-workspace:dev` | Tag used when Compose builds the workspace image.         |

### Workspace (Node + Yarn)

| Variable           | Default       | Role / Recommended value                                                |
|--------------------|---------------|-------------------------------------------------------------------------|
| `WORKSPACE_DIR`    | `/workspace`  | Path where the repo is mounted inside the container.                    |
| `NODE_ENV`         | `development` | Keep `development` locally. Use `production` only for ad-hoc builds.    |
| `LOG_LEVEL`        | `error`       | Matches `integration-tests/.env.test`. Raise to `debug` to investigate. |
| `MEDUSA_HOST_BIND` | `127.0.0.1`   | Host interface for the Medusa server port. Use `0.0.0.0` for LAN dev.   |
| `ADMIN_HOST_BIND`  | `127.0.0.1`   | Host interface for the Admin UI dev server port.                        |
| `MEDUSA_PORT`      | `9000`        | Host port forwarded to the workspace container's `9000`.                |
| `ADMIN_PORT`       | `7001`        | Host port forwarded to the workspace container's `7001`.                |

### PostgreSQL

| Variable                 | Default                                  | Role                                                  |
|--------------------------|------------------------------------------|-------------------------------------------------------|
| `POSTGRES_PORT`          | `5432`                                   | Host port forwarded to the Postgres container.        |
| `POSTGRES_HOST_BIND`     | `127.0.0.1`                              | Host interface for Postgres.                          |
| `POSTGRES_USER`          | `medusa`                                 | DB superuser.                                         |
| `POSTGRES_PASSWORD`      | `ChangeMe-LocalDevOnly-…`                | **Regenerate** with `openssl rand -base64 24` in prod-like setups. |
| `POSTGRES_DB`            | `medusa`                                 | Default database created on first start.              |
| `POSTGRES_DATA_VOLUME`   | `medusa_pgdata`                          | Named volume for `/var/lib/postgresql/data`.          |
| `DB_HOST`                | `postgres`                               | Used by integration tests (in-network service name).  |
| `DB_PORT`                | `5432`                                   | Used by integration tests.                            |
| `DB_TEMP_NAME`           | `medusa-integration-tests`               | Throwaway DB created/dropped by `pg-god` in tests.    |

`DB_USERNAME`, `DB_PASSWORD` and `DB_NAME` (read by `medusa-test-utils`)
are wired in `docker-compose.yml` from the `POSTGRES_*` values, so you set
the password in one place only.

### Redis

| Variable               | Default                       | Role                                                       |
|------------------------|-------------------------------|------------------------------------------------------------|
| `REDIS_PORT`           | `6379`                        | Host port forwarded to the Redis container.                |
| `REDIS_HOST_BIND`      | `127.0.0.1`                   | Host interface for Redis.                                  |
| `REDIS_HOST`           | `redis`                       | In-network DNS name used to build `REDIS_URL`.             |
| `REDIS_PASSWORD`       | `ChangeMe-LocalDevOnly-…`     | **Regenerate** in prod-like setups.                        |
| `REDIS_DATA_VOLUME`    | `medusa_redisdata`            | Named volume for `/data`.                                  |

The workspace container automatically receives
`REDIS_URL=redis://:${REDIS_PASSWORD}@redis:6379` — this is the variable
read by `packages/modules/workflow-engine-redis/integration-tests/utils/database.ts`.

## Services

| Service     | Image (default tag)        | Role                                                                                    | Default host port |
|-------------|----------------------------|-----------------------------------------------------------------------------------------|-------------------|
| `workspace` | built from `./Dockerfile`  | Dev container with Node 20 + Yarn 3.2.1. Mounts the repo, runs `yarn install`, idles.   | `9000`, `7001`    |
| `postgres`  | `postgres:15.8-alpine`     | Database for integration tests (`packages/medusa-test-utils`) and any local Medusa app. | `5432`            |
| `redis`     | `redis:7.4-alpine`         | Cache + workflow engine backing store (used by `cache-redis`, `workflow-engine-redis`). | `6379`            |

Volumes: `medusa_pgdata` (Postgres data), `medusa_redisdata` (Redis data),
`medusa_node_modules` and `medusa_yarn_cache` (kept out of the host bind
mount for performance).

## Common operations

```bash
# Tail logs of one service
docker compose logs -f workspace
docker compose logs -f postgres

# Open a shell inside the workspace
docker compose exec workspace bash

# Run repo scripts inside the workspace
docker compose exec workspace yarn build
docker compose exec workspace yarn test
docker compose exec workspace yarn test:integration:packages

# Run a one-off psql against the dev DB
docker compose exec postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"

# Re-run yarn install after pulling
docker compose exec workspace yarn install --immutable

# Full reset (drops DB + Redis data + node_modules volume)
docker compose down -v
docker compose up -d --build
```

## Troubleshooting

### Port already in use (`bind: address already in use`)

Another process — often another Medusa checkout — is holding `5432`,
`6379`, `9000` or `7001`. Pick free ports in `.env`:

```dotenv
POSTGRES_PORT=55432
REDIS_PORT=56379
MEDUSA_PORT=19000
ADMIN_PORT=17001
```

Then `docker compose up -d`. The container-internal ports never change,
so nothing else needs to be edited.

### Build fails or uses a stale layer

Force a clean rebuild:

```bash
docker compose build --no-cache workspace
docker compose up -d --force-recreate workspace
```

If `yarn install` itself is the problem, also reset the cache volume:

```bash
docker compose down
docker volume rm "${COMPOSE_PROJECT_NAME:-medusa-dev}_medusa_yarn_cache" \
                "${COMPOSE_PROJECT_NAME:-medusa-dev}_medusa_node_modules"
docker compose up -d --build
```

### `workspace` keeps restarting / can't reach Postgres or Redis

The `workspace` service `depends_on` Postgres and Redis with
`condition: service_healthy`. If a backing service never becomes healthy,
`workspace` will not start. Inspect them:

```bash
docker compose ps
docker compose logs postgres
docker compose logs redis
```

Common causes:

- Wrong `POSTGRES_PASSWORD` after a partial reset → run `docker compose down -v`
  to wipe the stale Postgres volume, then `docker compose up -d`.
- Redis health check fails because `REDIS_PASSWORD` differs between
  `.env` and an old container → same fix: `docker compose down -v`.

### Non-Docker workflow still works

The Docker setup is additive. The historical bare-metal flow (install
Node 20 + Yarn 3.2.1 on the host, run `yarn install && yarn build` from
the repo root) is unchanged — none of the files in `packages/` are
modified by this setup.
