# Review — Itération 1

## Points conformes

- **Livrables présents** : `Dockerfile`, `docker-compose.yml`, `.env.example`,
  `INSTALL.md` à la racine. Choix d'organisation justifié dans `proposal.md`.
- **Services réellement utilisés** : Postgres (lu par `packages/medusa-test-utils`)
  et Redis (`cache-redis`, `event-bus-redis`, `workflow-engine-redis` confirmés
  dans `packages/modules/`). Pas de service halluciné.
- **Aucun port hardcodé côté hôte** : tous les `ports:` du compose passent par
  `${VAR:-default}` (`MEDUSA_PORT`, `ADMIN_PORT`, `POSTGRES_PORT`, `REDIS_PORT`,
  + bind addresses paramétrées). Le pattern est exactement celui de la spec
  (`"${APP_PORT:-9000}:9000"`).
- **Aucun credential hardcodé** : `POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}` /
  `REDIS_PASSWORD` injectés depuis `.env`. Pas de défaut trivial dans le compose.
- **Versions pinnées** : `postgres:15.8-alpine`, `redis:7.4-alpine`,
  `node:20.18-alpine`. Aucune image `:latest`.
- **`.env.example` exhaustif** : toutes les variables référencées par
  `docker-compose.yml` et `Dockerfile` sont présentes (vérification croisée
  faite : `COMPOSE_PROJECT_NAME`, `*_VERSION`, `*_HOST_BIND`, `*_PORT`,
  `POSTGRES_*`, `REDIS_*`, `DB_*`, `WORKSPACE_*`, `NODE_ENV`, `LOG_LEVEL`).
- **Mots de passe non triviaux** : `ChangeMe-LocalDevOnly-…` + commentaire
  `openssl rand -base64 24`, conformément à la spec.
- **`.env` déjà gitignore** (ligne 1 de `.gitignore`).
- **`INSTALL.md` 196 lignes ≤ 300**, anglais, structure imposée respectée
  dans l'ordre exact (`# Installation` → `## Prerequisites` → `## Quick start`
  → `## Configuration` → `## Services` → `## Common operations` →
  `## Troubleshooting`).
- **Quick start ≤ 6 commandes** (5 commandes effectives).
- **Troubleshooting** : 3 sections concrètes couvrant exactement les cas
  exigés par la spec (conflit de port + résolution via `.env` ; build avec
  `--no-cache` ; service `depends_on` + healthchecks + `docker compose logs`).
- **Workflow bare-metal préservé** : aucun fichier sous `packages/` modifié,
  noté explicitement dans la dernière section troubleshooting.
- **Idempotence** : `down -v` documenté + healthchecks + `restart: unless-stopped`,
  `tini` comme PID 1 pour signaux propres.
- **Multi-stage non requis** : justifié dans `proposal.md` (toolchain dev, pas
  d'app runtime à packager) — choix défendable étant donné la nature
  monorepo-bibliothèque du repo.

## Problèmes bloquants

(aucun)

## Suggestions non bloquantes

- `POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}` (sans `:-default`) émet un warning
  Docker si `.env` n'est pas copié — c'est volontaire pour échouer fort plutôt
  que silencieusement, mais un commentaire dans le compose pourrait l'expliciter.
- Le `CMD` du `Dockerfile` exécute `yarn install --immutable || yarn install`
  (fallback non immutable) — pratique en dev mais éloigne légèrement de la
  reproductibilité stricte. Acceptable car la spec parle de `--frozen-lockfile`
  équivalent comme attendu *au build*, et ici c'est le runtime du dev container.
- `DB_USERNAME`, `DB_PASSWORD`, `DB_NAME` n'apparaissent pas comme variables
  dans `.env.example` (volontairement réutilisés depuis `POSTGRES_*` côté
  compose, expliqué dans `INSTALL.md`). C'est cohérent et documenté, mais
  pourrait dérouter un lecteur cherchant ces noms exacts.

## Réponses aux contre-propositions du producer

(pas de section "Réponse à la review" — première itération.)

VERDICT: APPROVED