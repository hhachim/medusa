# Installation

This guide sets up a fully containerised development environment for the
Medusa **framework monorepo**: Postgres, Redis, and a Node 20 / Yarn 3 toolbox
container with the workspace bind-mounted. You build, test, and develop the
Medusa packages by running `yarn` / `turbo` commands inside the toolbox via
`docker compose exec app …`. The traditional non-Docker workflow
(`yarn install && yarn build` on the host) is unchanged.

## Prerequisites

- **Docker Engine 24+** (or Docker Desktop / OrbStack / Colima) — provides
  BuildKit and Compose v2.
- **Docker Compose v2.20+** — bundled with recent Docker Desktop / Engine.

That is the entire host requirement. You do **not** need Node, Yarn, Postgres,
or Redis installed locally.

## Quick start

```bash
git clone https://github.com/medusajs/medusa.git && cd medusa
cp .env.example .env
docker compose build
docker compose up -d
docker compose exec app yarn build
```

The toolbox container is reachable as the `app` service. Run the test suite
or any workspace command from there, e.g.
`docker compose exec app yarn workspace @medusajs/medusa test`.

## Configuration

All values below come from `.env` (copied from `.env.example`). Override any
of them per developer to avoid port / credential clashes.

### Compose

| Variable               | Default          | Role                                             |
|------------------------|------------------|--------------------------------------------------|
| `COMPOSE_PROJECT_NAME` | `medusa`         | Project name; change to run multiple stacks side by side. |

### Image versions (no `:latest` — pin in lockstep with CI)

| Variable          | Default                  | Role                          |
|-------------------|--------------------------|-------------------------------|
| `NODE_VERSION`    | `20.18-bookworm-slim`    | Base image for the toolbox.   |
| `POSTGRES_VERSION`| `15.7-alpine`            | Postgres image tag.           |
| `REDIS_VERSION`   | `7.4-alpine`             | Redis image tag.              |

### App container

| Variable               | Default              | Role                                       | Local | Prod              |
|------------------------|----------------------|--------------------------------------------|-------|-------------------|
| `APP_IMAGE`            | `medusa-monorepo`    | Local image name.                          | keep  | registry path     |
| `APP_TAG`              | `dev`                | Image tag.                                 | keep  | git sha           |
| `NODE_ENV`             | `development`        | Node environment.                          | keep  | `production`      |
| `LOG_LEVEL`            | `info`               | Medusa logger verbosity.                   | keep  | `warn`            |
| `APP_BIND`             | `0.0.0.0`            | Bind address inside the container.         | keep  | keep              |
| `APP_CONTAINER_PORT`   | `9000`               | Port Medusa listens on inside.             | keep  | keep              |
| `APP_HOST_PORT`        | `9000`               | Port published on the host.                | free port | reverse-proxied |

### Postgres

| Variable               | Default                              | Role                                          | Local | Prod                |
|------------------------|--------------------------------------|-----------------------------------------------|-------|---------------------|
| `POSTGRES_USER`        | `medusa`                             | DB user.                                      | keep  | dedicated user      |
| `POSTGRES_PASSWORD`    | example value (replace)              | DB password.                                  | keep  | strong, secret-mgr  |
| `POSTGRES_DB`          | `medusa`                             | DB name.                                      | keep  | per environment     |
| `POSTGRES_HOST_PORT`   | `5432`                               | Host port for `psql` access.                  | free port | not exposed     |
| `POSTGRES_DATA_VOLUME` | `postgres-data`                      | Named volume for `/var/lib/postgresql/data`.  | keep  | managed volume      |
| `DATABASE_URL`         | composed from the four above         | Full URL; override only if you know why.      | unset | unset / managed     |

### Redis

| Variable               | Default                  | Role                                  | Local | Prod                |
|------------------------|--------------------------|---------------------------------------|-------|---------------------|
| `REDIS_PASSWORD`       | example value (replace)  | Redis password (`requirepass`).       | keep  | strong, secret-mgr  |
| `REDIS_HOST_PORT`      | `6379`                   | Host port for `redis-cli` access.     | free port | not exposed     |
| `REDIS_DATA_VOLUME`    | `redis-data`             | Named volume for `/data`.             | keep  | managed volume      |
| `REDIS_URL`            | composed                 | Full URL; override only if you know why. | unset | unset / managed |

### Medusa secrets — regenerate with `openssl rand -hex 32`

| Variable        | Default (replace)        | Role                                    |
|-----------------|--------------------------|-----------------------------------------|
| `JWT_SECRET`    | placeholder              | Signs Medusa-issued JWTs.               |
| `COOKIE_SECRET` | placeholder              | Signs Medusa session cookies.           |

### Medusa CORS / misc

| Variable                  | Default                                                                   | Role                                  |
|---------------------------|---------------------------------------------------------------------------|---------------------------------------|
| `STORE_CORS`              | `http://localhost:8000`                                                   | Storefront origin allow-list.         |
| `ADMIN_CORS`              | `http://localhost:7000,http://localhost:7001,http://localhost:5173`       | Admin UI origin allow-list.           |
| `AUTH_CORS`               | same as `ADMIN_CORS`                                                      | Auth route origin allow-list.         |
| `MEDUSA_DISABLE_TELEMETRY`| `true`                                                                    | Disables CLI anonymous telemetry.     |

## Services

| Service    | Image                              | Role                                                                                       | Default host port      | Volume                                  |
|------------|------------------------------------|--------------------------------------------------------------------------------------------|------------------------|-----------------------------------------|
| `postgres` | `postgres:${POSTGRES_VERSION}`     | Primary datastore for all Medusa modules (DML, ORM, links, locking).                       | `${POSTGRES_HOST_PORT}`| `${POSTGRES_DATA_VOLUME}`               |
| `redis`    | `redis:${REDIS_VERSION}`           | Backs `event-bus-redis`, `cache-redis`, `workflow-engine-redis`, and integration tests.    | `${REDIS_HOST_PORT}`   | `${REDIS_DATA_VOLUME}`                  |
| `app`      | `${APP_IMAGE}:${APP_TAG}`          | Toolbox: Node 20 + Yarn 3 + Postgres client. Workspace bind-mounted at `/workspace`.       | `${APP_HOST_PORT}`     | `app-node-modules`, `app-yarn-cache`    |

`postgres` and `redis` are healthchecked; `app` waits for both to be healthy
(`depends_on.condition: service_healthy`).

## Common operations

```bash
# Tail logs of one service.
docker compose logs -f app
docker compose logs -f postgres

# Build all packages (turbo).
docker compose exec app yarn build

# Build one package.
docker compose exec app yarn workspace @medusajs/medusa build

# Run unit tests for one package.
docker compose exec app yarn workspace @medusajs/medusa test

# Open a shell in the toolbox.
docker compose exec app bash

# Connect to the database from the toolbox (psql is installed in the image).
docker compose exec app psql "$DATABASE_URL"

# Connect to Redis from the toolbox.
docker compose exec app redis-cli -u "$REDIS_URL" PING

# Re-install dependencies after a yarn.lock change.
docker compose exec app yarn install --immutable

# Reset everything (containers + volumes — wipes the DB and node_modules cache).
docker compose down -v
docker compose up -d
```

## Troubleshooting

**Port 5432 / 6379 / 9000 already in use.** Compose will fail to bind. Edit
`.env` and change the offending `*_HOST_PORT` to a free value, then
`docker compose up -d` again. Multiple developers can run isolated stacks on
the same host this way; `COMPOSE_PROJECT_NAME` keeps containers and volumes
separated.

**Build fails with a stale layer / phantom dependency.** Yarn or apt cache
may be poisoned. Force a clean rebuild:
```bash
docker compose build --no-cache app
docker compose up -d
```

**`app` keeps restarting / exits immediately.** Almost always a missing
dependency. Inspect the logs:
```bash
docker compose logs app
docker compose logs postgres
```
If `postgres` is not yet `healthy`, `app` is intentionally held back by
`depends_on.condition: service_healthy` — wait a few seconds and re-check
with `docker compose ps`. If Postgres itself fails, the most common cause is
a stale data volume from a previous password: `docker compose down -v` resets
it (destructive — wipes the DB).

**`docker compose up` complains `POSTGRES_PASSWORD must be set in .env`.**
You started before copying the example env file. Run
`cp .env.example .env` and retry. The `:?` syntax in `docker-compose.yml`
is intentional — it refuses to start with empty credentials rather than
silently using a default.

**Host edits are not visible inside the container.** The whole repo is
bind-mounted at `/workspace`, but `node_modules` is shadowed by an anonymous
volume so the image-baked install survives. If you added a dep on the host,
re-run `docker compose exec app yarn install --immutable` (or
`docker compose build app` to rebuild the seed layer).

**Native module rebuild errors (e.g. `sharp`, `pg-native`).** The image
ships `python3`, `make`, `g++`, and `libvips-dev` precisely for this. If a
rebuild still fails, do a clean install inside the container:
```bash
docker compose exec app rm -rf node_modules
docker compose exec app yarn install --immutable
```
