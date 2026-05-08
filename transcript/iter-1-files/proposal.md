Première itération — install Docker du monorepo Medusa.

## Itération

Itération 1. Création de `Dockerfile`, `docker-compose.yml`, `.env.example`,
`INSTALL.md` à la racine. La cible est ce monorepo Yarn 3 — il n'expose pas
d'app runnable au root, donc l'install fournit un dev container `workspace`
(Node 20 + Yarn 3.2.1) plus les services réellement utilisés par le code :
Postgres (lu par `packages/medusa-test-utils/src/database.ts` via
`DB_HOST/PORT/USERNAME/PASSWORD/NAME`) et Redis (lu par
`packages/modules/workflow-engine-redis/.../database.ts` via `REDIS_URL`).

## Choix techniques

- Fichiers à la racine (pas de `docker/` ou `infra/`) : 1 seul environnement,
  pas de variantes, garde la quick start lisible.
- `Dockerfile` mono-stage : pas d'app runtime à packager, juste un toolchain
  reproductible (Node pinné, Yarn 3.2.1 via corepack, build deps natives).
- `workspace` idle après `yarn install` ; les devs lancent `yarn build/test`
  via `docker compose exec` — n'écrase pas le workflow bare-metal existant.
- Pas de service halluciné : pas de MinIO, pas de Meilisearch, pas de SMTP —
  rien dans la codebase ne les requiert pour l'install. Postgres + Redis
  uniquement, parce qu'ils sont effectivement référencés par le code.
- `.gitignore` contient déjà `.env` (ligne 1) — rien à ajouter.

## Notes

- Mots de passe `.env.example` = chaînes pseudo-aléatoires marquées
  `ChangeMe-LocalDevOnly-...` + commentaire `openssl rand -base64 24`.
- Tous les ports/host binds passent par `${VAR:-default}`, toutes les images
  sont pinnées (`postgres:15.8-alpine`, `redis:7.4-alpine`, `node:20.18-alpine`).
- `INSTALL.md` = 196 lignes (≤ 300), structure imposée respectée à la lettre.
