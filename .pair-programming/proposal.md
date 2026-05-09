# Proposal — Itération 1 : install dockerisée du monorepo Medusa core

## Itération

Itération 1. Création de `Dockerfile`, `docker-compose.yml`, `.env.example`,
`INSTALL.md` à la racine. Le repo est le monorepo `@medusajs/medusa` v2.14.2
(framework lui-même, pas une app starter) — l'install vise le workflow
contributeur : build du monorepo + exécution des tests d'intégration.

## Choix techniques

- **Services orchestrés** : `app` (Node 20.18 + Yarn 3.2.1 via corepack), `postgres:15.8-alpine`, `redis:7.4-alpine`. Pas d'autre service : seuls Postgres et Redis sont effectivement consommés par les modules (`workflow-engine-redis`, `cache-redis`, `event-bus-redis`, `locking-redis`, `integration-tests/http/medusa-config.js`).
- **Container `app` long-running** (`sleep infinity`) : ce repo n'a pas de "service à démarrer" par défaut, c'est un workspace dev. L'utilisateur fait `docker compose exec app yarn install/build/test`. Volume anonyme sur `node_modules` pour ne pas le faire écraser par le bind mount.
- **Contraintes spec respectées** : tous les ports paramétrés (`${APP_PORT:-9000}`, etc.), tous les credentials en `${VAR:?}` (refus de démarrer si absent), versions pinnées majeur+mineur, `.env` déjà dans `.gitignore`, `INSTALL.md` 199 lignes (≤ 300), workflow bare-metal `yarn install` non cassé (Docker s'ajoute en parallèle).

## Fichiers livrés

- `Dockerfile` (multi-stage : base / deps / dev, user non-root `medusa`, tini)
- `docker-compose.yml` (3 services + healthchecks + 4 volumes nommés)
- `.env.example` (toutes les vars du compose, secrets placeholders à régénérer)
- `INSTALL.md` (7 sections obligatoires, anglais, tableaux denses)
