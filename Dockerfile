# syntax=docker/dockerfile:1.7

# -----------------------------------------------------------------------------
# Medusa monorepo dev image
#
# This is the Medusa framework monorepo (yarn workspaces + turbo). The image
# provides a reproducible Node + Yarn toolchain so contributors can build,
# test, and develop packages without installing Node/Yarn on the host.
#
# Two stages:
#   - deps: installs yarn workspace dependencies (cached on yarn.lock)
#   - dev:  long-running container with the toolchain ready; the host workspace
#           is bind-mounted at runtime via docker-compose so edits are live
# -----------------------------------------------------------------------------

ARG NODE_VERSION=20.18-bookworm-slim

# -----------------------------------------------------------------------------
# Stage: deps
#   Pre-installs node_modules with the exact yarn version pinned by the repo
#   (.yarnrc.yml + .yarn/releases). Used to seed an anonymous volume so the
#   container's node_modules survive across host bind-mounts.
# -----------------------------------------------------------------------------
FROM node:${NODE_VERSION} AS deps

# Build deps required by some native modules (sharp, bcrypt, pg-native, etc.).
# python3/make/g++ are common build-essentials; libvips for sharp; git is used
# by some yarn dependencies that resolve git+ urls.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      python3 \
      make \
      g++ \
      git \
      libvips-dev \
      ca-certificates \
      curl \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /workspace

# Copy only what is needed to resolve dependencies first, so yarn install can
# be cached when only source code changes.
COPY package.json yarn.lock .yarnrc.yml ./
COPY .yarn ./.yarn

# Yarn workspaces require all workspace package.json files to be present at
# install time. Bring the rest of the tree in; node_modules will live in an
# anonymous volume mounted by docker-compose so this layer is just a seed.
COPY . .

# Honour the lockfile strictly. Yarn 3 uses --immutable instead of yarn 1's
# --frozen-lockfile.
RUN --mount=type=cache,target=/usr/local/share/.cache/yarn,sharing=locked \
    yarn install --immutable

# -----------------------------------------------------------------------------
# Stage: dev
#   Runtime image used by docker-compose. The workspace is bind-mounted at
#   runtime by docker-compose, and node_modules is provided by an anonymous
#   volume seeded from this stage. Default command tails /dev/null so the
#   container stays alive; contributors run yarn / turbo via docker compose
#   exec.
# -----------------------------------------------------------------------------
FROM node:${NODE_VERSION} AS dev

# Same build deps in the runtime image so post-install rebuilds (e.g. when a
# contributor adds a native dep) work without leaving the container.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      python3 \
      make \
      g++ \
      git \
      libvips-dev \
      ca-certificates \
      curl \
      postgresql-client \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /workspace

# Seed node_modules from the deps stage. docker-compose mounts an anonymous
# volume on /workspace/node_modules so this content is preserved when the host
# /workspace bind-mount overlays the rest.
COPY --from=deps /workspace/node_modules /workspace/node_modules

# Default: keep the container alive so `docker compose exec app …` works.
# Override via `command:` in docker-compose for one-shot tasks.
CMD ["tail", "-f", "/dev/null"]
