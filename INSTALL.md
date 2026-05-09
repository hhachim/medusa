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
