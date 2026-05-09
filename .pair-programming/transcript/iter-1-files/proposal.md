# Proposal — dockerized install for the Medusa core monorepo

## Itération

**1.** Première proposition. Livrables ajoutés à la racine : `Dockerfile`
(multi-stage `builder` → `dev`, base `node:20-alpine`), `docker-compose.yml`
(services `app` + `postgres` + `redis` avec healthchecks et `depends_on`),
`.env.example` exhaustif, `INSTALL.md` (183 lignes, 7 sections dans l'ordre
imposé), `.dockerignore`. `.env` est déjà dans `.gitignore` du repo.

## Choix techniques

- **Le repo est un monorepo de packages, pas une app**. Le service `app` est
  donc un *workspace dev* (Node 20 + Yarn 3.2.1 + node_modules pré-installés)
  qui tourne en idle (`tail -f /dev/null`) ; on l'utilise via
  `docker compose exec app yarn …`. Une note explicite ouvre `INSTALL.md`.
- **Services réellement utilisés uniquement** : Postgres (lu par
  `integration-tests/setup-env.js` + `DATABASE_URL` du framework) et Redis
  (modules `workflow-engine-redis`, `event-bus-redis`, `cache-redis`). Pas
  de MinIO/Mailhog/etc. inventés.
- **Yarn 3.2.1 bundlé via `.yarn/releases/`** copié dans le builder pour
  garder l'install reproductible (`--immutable`) sans dépendre d'un Corepack
  réseau au build.
- **Toutes les valeurs paramétrées** : ports, versions d'image, credentials,
  hostnames, chemins de volumes, project name. Secrets en `${VAR:?...}` pour
  échouer tôt si oubliés. Aucun `:latest`, tags `15.8-alpine` / `7.4-alpine`
  / `20-alpine`.

## Réponse à la review

_(Pas de `review.md` à cette itération.)_
