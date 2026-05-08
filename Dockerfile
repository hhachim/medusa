# syntax=docker/dockerfile:1.7
# Multi-stage Dockerfile for the Medusa monorepo development environment.
# Stage 1 (deps)  : install yarn workspace dependencies (cached separately).
# Stage 2 (dev)   : developer image with full source mounted at runtime.
# Stage 3 (build) : produce a built image (yarn build) for CI / integration runs.

ARG NODE_VERSION=20.18
ARG ALPINE_VERSION=3.20

# ---- base ---------------------------------------------------------------
FROM node:${NODE_VERSION}-alpine${ALPINE_VERSION} AS base

# Native build tools required by some transitive deps (node-gyp, sharp, etc.)
# and the postgres client used by the bootstrap script / docker compose exec.
RUN apk add --no-cache \
        bash \
        git \
        python3 \
        make \
        g++ \
        postgresql16-client \
        redis \
    && corepack enable

WORKDIR /workspace

# ---- deps ---------------------------------------------------------------
FROM base AS deps

# Copy only what is needed to resolve workspace dependencies so this layer
# is reused as long as lockfile + manifests do not change.
COPY package.json yarn.lock .yarnrc.yml ./
COPY .yarn ./.yarn
# Workspace manifests — copy whole packages tree's package.json files.
# Using a wildcard preserving directory structure via tar is simplest:
COPY packages ./packages
COPY integration-tests ./integration-tests
COPY www ./www

# Yarn 3.2.1 is pinned via .yarn/releases.
# --immutable guarantees lockfile is respected (reproducible build).
RUN --mount=type=cache,target=/root/.yarn/berry/cache \
    yarn install --immutable

# ---- dev ----------------------------------------------------------------
# Developer image: source is bind-mounted from the host at runtime via
# docker-compose, so we keep node_modules from the deps stage and let the
# host source override the rest.
FROM base AS dev

ENV NODE_ENV=development \
    CI=false

# Pre-populate node_modules from deps stage so the first container start
# does not need to reinstall when the host bind-mount kicks in.
COPY --from=deps /workspace/node_modules /workspace/node_modules
COPY --from=deps /workspace/.yarn /workspace/.yarn

# Default command keeps the container alive so developers can
# `docker compose exec app bash` and run yarn scripts at will.
CMD ["tail", "-f", "/dev/null"]

# ---- build --------------------------------------------------------------
# Optional fully-built image (used by `docker compose --profile build up`)
# for CI / smoke runs that need a pre-compiled monorepo.
FROM deps AS build

ENV NODE_ENV=production
RUN yarn build
CMD ["tail", "-f", "/dev/null"]
