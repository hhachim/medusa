# Review — Itération 1

## Points conformes

- **Livrables présents et bien placés** : `Dockerfile` (multi-stage), `docker-compose.yml` (3 services), `.env.example` (exhaustif), `INSTALL.md` (199 lignes ≤ 300) tous à la racine. `.env` déjà dans `.gitignore` (ligne 1).
- **Aucun port hardcodé** : les 4 mappings dans `docker-compose.yml` passent tous par `${VAR:-default}:internal` (postgres, redis, app, admin).
- **Aucun credential hardcodé** : `POSTGRES_PASSWORD`, `JWT_SECRET`, `COOKIE_SECRET` utilisent `${VAR:?...}` (refus de démarrer si absent), conformément à la spec § "credentials hardcodés".
- **Versions pinnées majeur+mineur** : `postgres:15.8-alpine`, `redis:7.4-alpine`, `node:20.18-bookworm-slim`. Aucun `:latest`.
- **Services réellement utilisés** : Postgres et Redis sont effectivement consommés (modules `cache-redis`, `event-bus-redis`, `workflow-engine-redis`, `locking-redis`, `integration-tests/http/medusa-config.js`). Pas d'hallucination de service.
- **`.env.example` exhaustif** : croisement avec `docker-compose.yml` OK — les 22 variables référencées sont toutes documentées avec commentaire et valeur par défaut sûre. Mots de passe non triviaux (`CHANGE_ME_dev_8s7Hk2pQwLrXbNvMcZ`, `openssl rand -hex 32` documenté).
- **Workflow bare-metal préservé** : Docker s'ajoute, ne remplace rien.
- **`INSTALL.md` structuré** : 7 sections obligatoires dans le bon ordre (Installation → Prerequisites → Quick start → Configuration → Services → Common operations → Troubleshooting), anglais, tableaux denses regroupés par service.
- **Quick start ≤ 6 commandes** : exactement 6 (`git clone`, `cp`, `compose up --build`, `yarn install`, `yarn build`, `bash`).
- **Troubleshooting** : couvre les 3 cas exigés par la spec (conflit de port, stale build cache + `--no-cache`, dépendance/healthcheck) + bonus EACCES UID.
- **Healthchecks + `depends_on: condition: service_healthy`** sur `app`, ce qui couvre l'idempotence applicative au sens "containers viennent up dans le bon ordre".
- **Choix container long-running justifié** : ce repo est un framework/monorepo sans "app à démarrer" par défaut ; le pattern `sleep infinity` + `docker compose exec app yarn ...` est cohérent avec la nature contributeur du dépôt et explicitement documenté dans `proposal.md`.

## Problèmes bloquants

(aucun)

## Suggestions non bloquantes

- **Volumes nommés paramétrables vs déclaration top-level** : `docker-compose.yml` utilise `${POSTGRES_DATA_VOLUME:-medusa-postgres-data}:/var/lib/postgresql/data` mais la section `volumes:` top-level ne déclare que `medusa-postgres-data:` / `medusa-redis-data:` (en dur). Si l'utilisateur change `POSTGRES_DATA_VOLUME=foo` dans `.env`, compose va se plaindre que `foo` est un volume non déclaré. Soit (a) retirer ces deux variables d'`.env.example` (l'isolation inter-stack est déjà assurée par `COMPOSE_PROJECT_NAME` qui préfixe les volumes), soit (b) déclarer aussi le top-level via `${POSTGRES_DATA_VOLUME:-medusa-postgres-data}:` et `${REDIS_DATA_VOLUME:-medusa-redis-data}:`. Option (a) plus simple.
- **Stage `deps` du `Dockerfile`** : ne fait que `yarn --version` et n'est pas référencé par `dev` (qui descend directement de `base`). Le commentaire admet honnêtement le pis-aller, mais le stage est aujourd'hui inerte — il pourrait être supprimé pour réduire le bruit de lecture, ou réellement câblé via un mécanisme de cache (BuildKit cache mount sur `~/.yarn/berry/cache` au lancement de `yarn install`).
- **`Common operations` mentionne `yarn medusa start`** dans la section Quick start commentée à `APP_PORT=9000`, mais aucun service de l'image Medusa CLI n'est démarré automatiquement. Une mini-recette "comment démarrer un Medusa runnable contre cette stack" (point d'entrée concret pour un nouveau contributeur) serait un plus, pas un must.
- **`POSTGRES_USER=medusa` / `POSTGRES_DB=medusa`** restent hors de la liste des secrets mais peuvent gagner un commentaire "OK pour local, à durcir si exposé sur LAN" — détail cosmétique.

## Réponses aux contre-propositions du producer

Pas de section "Réponse à la review" dans `proposal.md` (itération 1, premier passage). Les choix techniques exposés (services minimaux, `sleep infinity`, volumes anonymes pour `node_modules`, `${VAR:?}` pour les secrets requis) sont tous cohérents avec la spec et acceptés.

VERDICT: APPROVED