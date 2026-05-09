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
