# Itération 1 — install Docker du monorepo Medusa

## Itération

Première version. Le repo cible est le **monorepo `medusajs/medusa`** (yarn 3
workspaces, paquets `@medusajs/*`), pas une app déployable. La spec est donc
interprétée comme : « environnement de dev 100 % Docker pour installer,
builder et tester le monorepo ». Quatre fichiers livrés à la racine :
`Dockerfile`, `docker-compose.yml`, `.env.example`, `INSTALL.md` (145 lignes).

## Choix techniques

- **Stack services** : `app` (Node 20.18 + Yarn 3.2.1 via corepack) + `postgres:15.8-alpine` (requis par `integration-tests`, cf. `setup-env.js` → `DB_HOST/DB_USERNAME/DB_PASSWORD`) + `redis:7.4-alpine` (requis par les modules `*-redis` et `setup-server.js`). Pas de service inventé.
- **Container `app` = toolchain long-running** (`sleep infinity` + `tini`) que le dev pilote via `docker compose exec app yarn ...`. Évite de prescrire un `yarn install` au build de l'image (le repo a 950 KB de `yarn.lock`, l'install est long et reste local au cache nommé `app_yarn_cache`). Le workflow bare-metal existant (`yarn install` côté hôte) n'est pas touché — contrainte spec respectée.
- **Paramétrage exhaustif via `${VAR:-default}`** pour ports/images/volumes ; **`${VAR:?…}`** sur les secrets sans défaut sûr (`POSTGRES_PASSWORD`, `REDIS_PASSWORD`, `JWT_SECRET`, `COOKIE_SECRET`) → `compose up` échoue tôt et explicitement si `.env` est incomplet. `.env.example` fournit des hex 32-byte non triviaux marqués « regenerate » plutôt que `password`/`admin`. `.env` est déjà dans `.gitignore` du repo.

## Réponse à la review

(Pas de `review.md` à cette itération.)
