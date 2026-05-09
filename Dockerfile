# syntax=docker/dockerfile:1.7

# Dev image for the Medusa monorepo: Node 20 + Yarn 3.2.1 (via corepack).
# This is NOT a production runtime: this monorepo ships @medusajs/* packages,
# it is not a deployable app. The image provides the toolchain to install,
# build and test the workspaces.

# ---- base: pinned Node, system deps for native builds (pg, sharp, swc...) ----
ARG NODE_VERSION=20.18
FROM node:${NODE_VERSION}-bookworm-slim AS base

# Tools needed by some yarn install steps (node-gyp, prisma, sharp, etc.).
# Pinned package list; no apt cache leftovers.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      git \
      python3 \
      make \
      g++ \
      ca-certificates \
      curl \
      tini \
 && rm -rf /var/lib/apt/lists/*

# Yarn berry (3.2.1) is shipped in-repo via .yarn/releases; corepack just
# needs to be enabled to honour the "packageManager" field of package.json.
RUN corepack enable

WORKDIR /workspace

# Non-root user matched to the typical host UID/GID so bind-mounted files
# stay editable from the host without chown gymnastics.
ARG APP_UID=1000
ARG APP_GID=1000
RUN groupmod -g "${APP_GID}" node 2>/dev/null || true \
 && usermod  -u "${APP_UID}" -g "${APP_GID}" node 2>/dev/null || true \
 && chown -R node:node /workspace

USER node

# Default command keeps the container alive; the developer drives the
# workflow via `docker compose exec app yarn ...`.
ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["sleep", "infinity"]
