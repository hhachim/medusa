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
