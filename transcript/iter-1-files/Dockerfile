# syntax=docker/dockerfile:1.7
# Dev/build image for the Medusa monorepo (Yarn 3 workspaces).
# Single-stage on purpose: this repo is a library monorepo, not a runnable app
# at root level. The image provides Node + Yarn 3.2.1 + native build deps so
# `yarn install`, `yarn build`, `yarn test` and integration tests run inside it.

ARG NODE_VERSION=20.18-alpine
FROM node:${NODE_VERSION}

# Tools required at install/build time:
#  - git: some yarn deps reference git URLs
#  - python3/make/g++: native modules (e.g. node-gyp users) build cleanly
#  - bash: scripts/*.sh assume bash
#  - postgresql-client: handy for `psql` from inside the workspace
#  - tini: clean PID 1 for long-lived dev containers
RUN apk add --no-cache \
        bash \
        git \
        make \
        g++ \
        python3 \
        postgresql-client \
        tini

# Activate the exact Yarn version pinned in package.json (yarn@3.2.1).
RUN corepack enable && corepack prepare yarn@3.2.1 --activate

ARG WORKDIR=/workspace
WORKDIR ${WORKDIR}

# We do NOT copy sources here: docker-compose mounts the repo as a bind volume
# so edits on the host are picked up live. The image only carries the toolchain.

ENV NODE_ENV=development \
    CI=false \
    YARN_ENABLE_GLOBAL_CACHE=false

# tini handles signals so `docker compose down` exits fast.
ENTRYPOINT ["/sbin/tini", "--"]

# Default command: install deps once, then idle. Override with
# `docker compose exec workspace <cmd>` to run yarn build/test/etc.
CMD ["sh", "-c", "yarn install --immutable || yarn install; echo 'workspace ready — exec into me with: docker compose exec workspace bash'; tail -f /dev/null"]
