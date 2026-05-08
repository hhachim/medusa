# Installation

A fully dockerized development environment for the Medusa monorepo. Clone, copy
the example env, run one command — you get Node 20, PostgreSQL and Redis with
nothing installed on your host beyond Docker.

## Prerequisites

- **Docker Engine 24+** (Docker Desktop, OrbStack, Colima, or native).
- **Docker Compose v2** (bundled with Docker Desktop / OrbStack / Colima; on
  Linux install `docker-compose-plugin`).

No Node, Yarn, Postgres or Redis is required on the host. `make` and other
helpers are *not* required: `docker compose` is enough.

The non-Docker workflow described in `CONTRIBUTING.md` (host-side
`yarn install && yarn build`) keeps working — this stack only adds an
alternative path, it does not replace it.

## Quick start

```bash
git clone https://github.com/medusajs/medusa.git && cd medusa
cp .env.example .env
docker compose up -d --build
docker compose exec app yarn build      # first-time package build
docker compose exec app bash            # drop into the dev shell
```

After `up`, Postgres listens on `127.0.0.1:${POSTGRES_PORT}` (default
`5432`), Redis on `127.0.0.1:${REDIS_PORT}` (default `6379`), and the app
container stays alive so you can `exec` into it. If you start a sample
Medusa server inside the container it is reachable at
`http://127.0.0.1:${APP_PORT}` (default `9000`).

## Configuration

All variables live in `.env` (copied from `.env.example`). Defaults are safe
for local-only use; rotate every secret before exposing the stack.

### App container

| Variable                  | Default               | Role                                                             |
| ------------------------- | --------------------- | ---------------------------------------------------------------- |
| `COMPOSE_PROJECT_NAME`    | `medusa`              | Compose namespace — change to run several clones in parallel.    |
| `NODE_VERSION`            | `20.18`               | Base Node image tag used by the Dockerfile.                      |
| `ALPINE_VERSION`          | `3.20`                | Base Alpine image tag.                                           |
| `APP_BUILD_TARGET`        | `dev`                 | `dev` (bind-mount) or `build` (pre-built image for CI).          |
| `APP_IMAGE_NAME` / `_TAG` | `medusa-monorepo:local` | Local image identity.                                          |
| `NODE_ENV`                | `development`         | Standard Node env flag.                                          |
| `LOG_LEVEL`               | `info`                | Log verbosity for any Medusa server you start in the container.  |
| `APP_BIND_ADDR`           | `127.0.0.1`           | Host interface for the app port. Use `0.0.0.0` for LAN access.   |
| `APP_PORT`                | `9000`                | Host port for a Medusa server running inside the container.      |
| `ADMIN_BIND_ADDR`         | `127.0.0.1`           | Host interface for the admin dev server.                         |
| `ADMIN_PORT`              | `7001`                | Host port for the admin dev server.                              |
| `APP_NODE_MODULES_VOLUME` | `medusa_node_modules` | Named volume holding `node_modules` (cross-platform reliable).   |
| `APP_YARN_CACHE_VOLUME`   | `medusa_yarn_cache`   | Named volume holding the Yarn berry cache.                       |

### PostgreSQL

| Variable             | Default                            | Role                                            |
| -------------------- | ---------------------------------- | ----------------------------------------------- |
| `POSTGRES_IMAGE`     | `postgres`                         | Image repository.                               |
| `POSTGRES_VERSION`   | `15.8-alpine`                      | Pinned image tag (no `:latest`).                |
| `POSTGRES_BIND_ADDR` | `127.0.0.1`                        | Host interface for the DB port.                 |
| `POSTGRES_PORT`      | `5432`                             | Host port.                                      |
| `POSTGRES_USER`      | `medusa`                           | DB superuser created at first start.            |
| `POSTGRES_PASSWORD`  | example pseudo-random — **rotate** | DB password. Always replace before any non-local use. |
| `POSTGRES_DB`        | `medusa`                           | Default database name.                          |
| `POSTGRES_VOLUME`    | `medusa_pgdata`                    | Named volume for `/var/lib/postgresql/data`.    |
| `DB_HOST`            | `postgres`                         | Hostname used by the app container.             |
| `DB_TEMP_NAME`       | `medusa-integration`               | DB name created/dropped by `pg-god` in tests.   |

### Redis

| Variable          | Default                            | Role                                          |
| ----------------- | ---------------------------------- | --------------------------------------------- |
| `REDIS_IMAGE`     | `redis`                            | Image repository.                             |
| `REDIS_VERSION`   | `7.4-alpine`                       | Pinned image tag.                             |
| `REDIS_BIND_ADDR` | `127.0.0.1`                        | Host interface for the Redis port.            |
| `REDIS_PORT`      | `6379`                             | Host port.                                    |
| `REDIS_HOST`      | `redis`                            | Hostname used by the app container.           |
| `REDIS_DB`        | `0`                                | Logical DB index in the `REDIS_URL`.          |
| `REDIS_PASSWORD`  | example pseudo-random — **rotate** | Redis AUTH password. Always replace in prod.  |
| `REDIS_VOLUME`    | `medusa_redisdata`                 | Named volume for `/data` (AOF persistence).   |

### Application secrets

| Variable        | Default                            | Role                                  |
| --------------- | ---------------------------------- | ------------------------------------- |
| `JWT_SECRET`    | example pseudo-random — **rotate** | Used by Medusa for JWT signing.       |
| `COOKIE_SECRET` | example pseudo-random — **rotate** | Used by Medusa for cookie signing.    |

## Services

| Service    | Image                                      | Role                                     | Default external port      |
| ---------- | ------------------------------------------ | ---------------------------------------- | -------------------------- |
| `app`      | built locally from `Dockerfile`            | Node 20 dev shell with the repo mounted. | `9000` (app), `7001` (admin) |
| `postgres` | `postgres:15.8-alpine`                     | Database for integration tests / sample apps. | `5432`                |
| `redis`    | `redis:7.4-alpine`                         | Cache, event bus, workflow engine, locking. | `6379`                  |

Volumes:

- `medusa_pgdata` — Postgres data directory.
- `medusa_redisdata` — Redis AOF persistence.
- `medusa_node_modules` — installed deps (kept in a named volume so the
  bind-mounted source does not collide with host-side `node_modules`).
- `medusa_yarn_cache` — Yarn 3 berry cache.

## Common operations

```bash
# Tail logs for one or all services
docker compose logs -f app
docker compose logs -f

# Drop into the app container
docker compose exec app bash

# Run a yarn script inside the container
docker compose exec app yarn build
docker compose exec app yarn test

# Run integration tests (Postgres + Redis must be healthy)
docker compose exec app yarn test:integration:packages

# Open a psql shell against the dev DB
docker compose exec postgres psql -U "$POSTGRES_USER" "$POSTGRES_DB"

# Open a redis-cli with auth
docker compose exec redis redis-cli -a "$REDIS_PASSWORD"

# Stop everything (data volumes preserved)
docker compose down

# Full reset: stop and wipe volumes (DB, Redis data, node_modules, yarn cache)
docker compose down -v
```

## Troubleshooting

**Port already in use (`bind: address already in use`).**
Another service on the host is bound to the same port. Edit `.env` and pick
a free one — for example `POSTGRES_PORT=15432` or `APP_PORT=19000` — then
`docker compose up -d`. All ports are configurable; nothing is hardcoded.

**Build fails with stale layers / weird "module not found" after upgrading
deps.** Docker is reusing a cached layer with the old lockfile. Force a
clean rebuild:

```bash
docker compose build --no-cache app
docker compose up -d --force-recreate
```

If the issue is in the Yarn cache, also wipe the cache volume with
`docker compose down -v` before rebuilding.

**`app` container restarts or fails because Postgres / Redis isn't ready.**
The compose file already declares `depends_on: condition: service_healthy`,
so `app` waits for healthy DB and Redis. If either healthcheck fails (wrong
password, port collision, corrupt volume), inspect:

```bash
docker compose ps                    # see which service is unhealthy
docker compose logs postgres         # or redis / app
```

A common cause is a stale Postgres volume keeping the *previous*
`POSTGRES_PASSWORD` — Postgres only initialises credentials on an empty
volume. Reset with `docker compose down -v` to recreate it from the
current `.env`.

**`yarn install` is slow on macOS / Windows.** This is a known bind-mount
performance penalty. The compose file already isolates `node_modules` and
the Yarn cache into named volumes (much faster than the host bind-mount);
if you still hit issues, switch the host engine to OrbStack or Colima with
VirtioFS, or build the `build` target image (`APP_BUILD_TARGET=build`) so
deps are baked into the image.
