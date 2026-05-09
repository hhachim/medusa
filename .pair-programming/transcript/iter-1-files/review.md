# Review — Itération 1

## Points conformes

- **Fichiers livrés** : `Dockerfile`, `docker-compose.yml`, `.env.example`, `INSTALL.md` à la racine — conforme au livrable minimum (spec §Livrable 1–4).
- **Aucun port hôte hardcodé** : `${POSTGRES_PORT:-5432}:5432`, `${REDIS_PORT:-6379}:6379`, `${MEDUSA_PORT:-9000}:${MEDUSA_INTERNAL_PORT:-9000}`. Les ports container (côté droit) restent sur les ports standards des images, ce qui est l'usage attendu.
- **Aucun credential hardcodé** : `POSTGRES_PASSWORD`, `REDIS_PASSWORD`, `JWT_SECRET`, `COOKIE_SECRET` tous via `${VAR:?…}` → fail-fast explicite si `.env` est incomplet (gestion plus stricte que ce que la spec demande).
- **`.env.example` exhaustif** : croisé contre `docker-compose.yml`, les 22 variables référencées par le compose sont toutes présentes et commentées. Aucune variable orpheline.
- **Mots de passe non triviaux** : hex 32-byte + marqueurs `CHANGE_ME` / `regenerate` (spec §Cas d'incohérence à éviter).
- **Versions pinnées** : `node:20.18-bookworm-slim`, `postgres:15.8-alpine`, `redis:7.4-alpine`. Aucun `:latest`.
- **`.env` non créé, `.env` déjà dans `.gitignore`** racine (vérifié `grep`).
- **`INSTALL.md`** : 145 lignes (≤ 300), 7 sections dans l'ordre imposé, anglais, Quick start = 5 commandes (≤ 6), Troubleshooting = 4 problèmes concrets couvrant les 3 cas exigés (port conflict, build cache, dépendance/healthcheck).
- **Healthchecks + `depends_on: service_healthy`** sur `postgres` et `redis` → `app` attend que les deps soient prêts (cohérent avec le troubleshooting #3).
- **Workflow bare-metal préservé** : le Dockerfile et le compose ajoutent une voie Docker sans toucher aux scripts existants.
- **Anglais partout** dans `INSTALL.md`, `.env.example`, `Dockerfile`.

## Problèmes bloquants

(Aucun.)

## Suggestions non bloquantes

- **Volume `app_yarn_cache`** monté sur `/home/node/.yarn/berry/cache` : Yarn 3 (berry) utilise par défaut un cache **project-local** (`.yarn/cache`) déjà couvert par le bind-mount `.:/workspace`. Le named volume risque d'être inutile sauf si le Dockerfile force `yarn config set enableGlobalCache true`. À vérifier ou retirer.
- **Quick start** : `docker compose up -d --build` puis `yarn install && yarn build` côté `app` — l'utilisateur final pourrait gagner à voir une note explicite « le 1er `yarn install` prend N minutes » (info pédagogique, vu la taille du monorepo).
- **`Configuration` ligne `MEDUSA_INTERNAL_PORT`** : le défaut `9000` n'est utile que si le dev démarre vraiment un serveur Medusa dans `app` ; un mot dans la colonne « Role » sur ce caractère conditionnel pourrait éviter la confusion.

## Réponses aux contre-propositions du producer

(Pas de contre-proposition à cette itération — première passe.)

VERDICT: APPROVED