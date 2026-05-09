# syntax=docker/dockerfile:1.7
# Medusa core monorepo dev container.
# Multi-stage: deps (yarn install) -> dev (interactive shell with built workspace).
# Pinned base image to avoid silent drift; bump deliberately.

ARG NODE_IMAGE=node:20.18-bookworm-slim

# ----- Stage: base ---------------------------------------------------------
# System deps required by some native modules (sharp, node-gyp) and dev UX.
FROM ${NODE_IMAGE} AS base

ENV DEBIAN_FRONTEND=noninteractive \
    YARN_VERSION=3.2.1 \
    PNP_NODE_LINKER=node-modules

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates \
      git \
      python3 \
      make \
      g++ \
      curl \
      bash \
      tini \
 && rm -rf /var/lib/apt/lists/*

# Activate the exact Yarn version declared in package.json (Yarn 3.2.1, Berry).
RUN corepack enable && corepack prepare yarn@${YARN_VERSION} --activate

WORKDIR /workspace

# ----- Stage: deps ---------------------------------------------------------
# Pre-warm the Yarn cache by copying only files that affect dependency
# resolution. Real source is mounted at runtime by docker compose.
FROM base AS deps

# Copy minimal set of files for `yarn install`. We do NOT copy package.json
# of every workspace here (too brittle in this monorepo); instead we rely on
# bind mount + `yarn install` at first `docker compose up`. This stage exists
# to pre-pull the Yarn binary and warm caches.
COPY .yarnrc.yml package.json yarn.lock ./
COPY .yarn ./.yarn

# Best-effort: do not fail the image build if workspace package.jsons are
# missing here. The authoritative `yarn install` happens at runtime against
# the bind-mounted repo.
RUN yarn --version

# ----- Stage: dev ----------------------------------------------------------
# Final image: a long-running shell ready for `yarn install`, `yarn build`,
# `yarn test:integration:*`, etc. The repository is bind-mounted at runtime.
FROM base AS dev

# Non-root user to avoid root-owned files on the host bind mount.
ARG APP_UID=1000
ARG APP_GID=1000
RUN groupadd -g ${APP_GID} medusa \
 && useradd -m -u ${APP_UID} -g ${APP_GID} -s /bin/bash medusa \
 && mkdir -p /workspace /home/medusa/.cache \
 && chown -R medusa:medusa /workspace /home/medusa

USER medusa
WORKDIR /workspace

# tini reaps zombies from `yarn` / `node` child processes.
ENTRYPOINT ["/usr/bin/tini", "--"]

# Default: keep the container alive so the dev can `docker compose exec app bash`.
# Override via `command:` in docker-compose.yml or `docker compose run app <cmd>`.
CMD ["sleep", "infinity"]
