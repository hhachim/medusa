# Review — Itération 1

## Points conformes

- **Livrables présents** : `Dockerfile` (multi-stage `builder` → `dev`),
  `docker-compose.yml`, `.env.example`, `INSTALL.md`, `.dockerignore` —
  tous à la racine, conformes au point 1-4 du Livrable.
- **Sections `INSTALL.md` dans l'ordre imposé** : `# Installation` →
  `## Prerequisites` → `## Quick start` → `## Configuration` → `## Services`
  → `## Common operations` → `## Troubleshooting` (l1, l15, l24, l44, l89,
  l100, l128). Aucune section manquante ni hors ordre.
- **Densité** : 183 lignes (≤ 300 imposé).
- **Quick start** : 5 commandes (`git clone && cd`, `cp`, `docker compose
  build`, `docker compose up -d`, `docker compose exec app yarn build`) —
  sous le plafond de 6.
- **Aucun port hardcodé** : `${APP_PORT:-9000}:9000`,
  `${POSTGRES_PORT:-5432}:5432`, `${REDIS_PORT:-6379}:6379`. Côté container
  les ports natifs sont conservés (correct, ce qui doit être paramétrable
  c'est l'exposition côté hôte).
- **Aucun credential hardcodé** : `POSTGRES_PASSWORD`, `JWT_SECRET`,
  `COOKIE_SECRET` viennent tous de `.env` via `${VAR:?...}` (échec rapide
  si oubliés — bonus appréciable).
- **`.env` déjà gitignoré** : `.gitignore:1` contient `.env` ; rien à
  ajouter.
- **Versions fixées** : `node:20-alpine`, `postgres:15.8-alpine`,
  `redis:7.4-alpine`. Aucun `:latest`.
- **Pas de service halluciné** : `postgres` est consommé par
  `integration-tests/.env.test` (`DB_HOST/DB_USERNAME/DB_PASSWORD`) et le
  framework (`DATABASE_URL`) ; `redis` est consommé par les modules
  `workflow-engine-redis`, `event-bus-redis`, `cache-redis` (vérifié dans
  `packages/modules/`). Pas de MinIO/Mailhog inventés.
- **`.env.example` exhaustif** : toutes les variables référencées dans
  `docker-compose.yml` (NODE_VERSION, APP_IMAGE/_TAG, COMPOSE_PROJECT_NAME,
  NODE_ENV, LOG_LEVEL, DB_HOST, POSTGRES_*, REDIS_*, JWT_SECRET,
  COOKIE_SECRET, APP_PORT, *_DATA_PATH) sont présentes avec commentaire et
  défaut.
- **Pas de mots de passe triviaux** : valeurs longues pseudo-aléatoires
  préfixées `ch4nge-me-…`, accompagnées d'un commentaire qui force la
  régénération en prod.
- **Build reproductible** : `yarn install --immutable`, Yarn 3.2.1 bundlé
  via `.yarn/releases/yarn-3.2.1.cjs` copié dans le builder (vérifié
  présent), copie sélective des manifests pour maximiser le cache.
- **Idempotence** : `app_node_modules` est un named volume initialisé
  depuis l'image au premier `up`, donc `down -v && up -d` reconstitue un
  état propre sans intervention manuelle.
- **Workflows bare-metal préservés** : aucun fichier existant du repo
  modifié (Dockerfile/compose/INSTALL/.dockerignore/.env.example sont
  tous neufs). `yarn install && yarn build` continuent de fonctionner.
- **Anglais** : `INSTALL.md`, commentaires Dockerfile, commentaires
  `.env.example` — conforme.
- **Troubleshooting** : couvre les 3 cas exigés (conflit de port avec
  remédiation `.env`, build cache stale avec `--no-cache`, dépendance
  unhealthy avec `logs` + lien `depends_on`/healthcheck). Bonus : recette
  reset `node_modules`/`yarn cache`.
- **Note pédagogique honnête** : l'avertissement liminaire (le repo est
  un monorepo de packages, pas une app runnable seule) évite de
  sur-promettre une URL fonctionnelle out-of-the-box.

## Problèmes bloquants

_(Aucun.)_

## Suggestions non bloquantes

- L'étape `docker compose build` du Quick start est redondante avec le
  build implicite de `docker compose up -d --build` ; on pourrait gagner
  une commande, mais ça reste sous le plafond.
- `docker compose exec app yarn build` est long (≈30 packages) ; un
  encart "expect ~5–10 min for the first build" dans Quick start
  préviendrait l'utilisateur. Cosmétique.
- `psql` est invoqué via `docker compose exec postgres psql` (ligne 119
  de `INSTALL.md`) ; le client est aussi dans l'image `app` (`apk add
  postgresql-client`), donc on pourrait l'exécuter depuis l'app. Détail.

## Réponses aux contre-propositions du producer

_(Aucune contre-proposition à cette itération — première proposition.)_

VERDICT: APPROVED