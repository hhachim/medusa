# Spécification — Install entièrement dockerisée et paramétrable du repo cible

## Contexte

Le repo cible est cloné dans le workspace courant (cf. `tmp/<task>/`). Tu peux et tu dois lire le repo pour comprendre sa nature avant de produire le livrable. Lire en priorité :

- `README.md` (description, stack, scripts mentionnés)
- `package.json` à la racine (et éventuellement les `package.json` des sous-packages s'il s'agit d'un monorepo) — pour identifier le gestionnaire de dépendances, la version de Node attendue, les scripts disponibles
- Tout fichier `.nvmrc`, `.node-version`, `Dockerfile`, `docker-compose.yml`, `Makefile`, `compose.yaml`, `.env.example` qui donne des indices sur les pré-requis et la stack
- `CONTRIBUTING.md` ou équivalent (parfois contient déjà des instructions d'install partielles)
- Le code applicatif minimal nécessaire pour identifier les **services dépendants** (base de données, cache, broker, storage…)

## Objectif

Fournir une **install 100 % dockerisée** du repo cible, telle que :

- Un développeur qui n'a **que Docker** sur sa machine (pas de Node, pas de DB, pas de Redis, etc.) peut cloner le repo, copier un `.env.example` en `.env`, lancer `docker compose up` (ou équivalent), et avoir tout qui tourne en local en quelques minutes.
- **Tous les ports** exposés (app, DB, cache, admin UI, etc.) sont paramétrables via variables d'environnement → permet à plusieurs développeurs / instances de cohabiter sans conflit de port.
- **Tous les credentials** (mots de passe DB, secrets JWT, clés API factices) sont dans des variables d'environnement, jamais hardcodés.
- **Tout ce qui peut raisonnablement varier** (URLs, chemins de volumes, versions, niveaux de log, bind addresses, etc.) est exposé en env var avec une valeur par défaut sensée.

## Livrable

L'agent décide de la **meilleure organisation des fichiers** (à la racine, sous `docker/`, sous `infra/`…). Il documente son choix dans `proposal.md`. Mais le résultat doit comporter **au minimum** :

1. **Un ou plusieurs `Dockerfile`** — pour le build de l'application elle-même. Multi-stage si pertinent (build / runtime). Versions de base fixées.
2. **Un `docker-compose.yml`** (ou `compose.yaml`) à la racine — orchestre tous les services nécessaires, lit les valeurs depuis `.env`. Toutes les valeurs `port`, `password`, `volumes`, `image:tag` paramétrées via `${VAR:-default}`.
3. **Un `.env.example`** — exhaustif, **toutes** les variables citées par `docker-compose.yml` et les Dockerfile. Chaque variable a un commentaire explicatif et une valeur d'exemple **sûre par défaut** (pas de mot de passe trivial type `admin`/`password`).
4. **Un `INSTALL.md`** — guide d'installation, en anglais, suivant la structure imposée ci-dessous.
5. (Optionnel) Tout script utilitaire que l'agent juge nécessaire (`scripts/bootstrap-db.sh`, `Makefile` cible `make up`, etc.) à condition d'être justifié et idempotent.

## Structure obligatoire de `INSTALL.md`

Sections dans cet ordre (anglais, markdown standard) :

1. `# Installation`
2. `## Prerequisites` — uniquement Docker + Docker Compose (versions minimales). Si autre chose est strictement nécessaire (ex: `make`), le mentionner et justifier.
3. `## Quick start` — séquence courte (≤ 6 commandes) :  `git clone`, `cp .env.example .env`, `docker compose up -d`, et l'URL d'accès. Pour avoir l'app qui tourne en moins d'1 minute après build.
4. `## Configuration` — tableau des variables d'env exposées (groupées par service : ports, credentials, options). Chaque variable : nom, défaut, rôle, valeur recommandée en local vs prod.
5. `## Services` — liste des services orchestrés par `docker compose` (app + DB + cache + …) avec leur rôle, image, volumes, et port externe par défaut.
6. `## Common operations` — recettes courtes : voir les logs (`docker compose logs -f <svc>`), exécuter une commande dans le container app (ex: créer un admin user), reset complet (`docker compose down -v`).
7. `## Troubleshooting` — au moins 3 problèmes concrets et leur solution. Doivent inclure : conflit de port (et comment le résoudre via `.env`), build qui échoue à cause d'un cache (et `docker compose build --no-cache`), service qui ne démarre pas par dépendance (et `docker compose logs` + `depends_on` / healthchecks).

## Contraintes — non négociables

- **Aucun port hardcodé** dans `docker-compose.yml`, les Dockerfile ou les scripts. Tout port doit passer par `${PORT_VAR:-default}`.
- **Aucun credential hardcodé** : pas de `password: admin` dans `docker-compose.yml`. Tout vient de `.env` via `${VAR}`.
- **Aucun `.env` réel** ne doit être créé / committé : seul `.env.example` est versionné. Ajouter `.env` au `.gitignore` du repo s'il n'y est pas déjà.
- **`docker compose up` doit suffire** pour tout démarrer. Pas de pré-étape "exécute tel script Node" ou "installe telle CLI globale".
- **Idempotence** : `docker compose down -v && docker compose up -d` doit reproduire un état fonctionnel propre, sans intervention manuelle.
- **Versions fixées** : les images Docker (`postgres:15`, `node:20-alpine`, etc.) doivent avoir un tag majeur+mineur explicite. Pas de `:latest`.
- **Les workflows non-Docker existants du repo ne doivent pas être cassés** : si le projet propose déjà `npm run dev` en bare metal, ça doit continuer à marcher (l'agent ajoute Docker, ne le substitue pas).
- **Anglais** uniquement pour `INSTALL.md`, `.env.example` (commentaires), Dockerfile (commentaires).
- **`INSTALL.md` ≤ 300 lignes** (lignes vides comprises). Densité.

## Cas d'incohérence à éviter

Le reviewer veillera notamment à :

- **Hallucination de services** : un service Redis dans `docker-compose.yml` alors que rien dans la codebase ne l'appelle. Ne mettre que ce qui est réellement utilisé.
- **Port hardcodé** dans une section `ports:` : `- "9000:9000"` au lieu de `- "${APP_PORT:-9000}:9000"`.
- **Credentials hardcodés** : `POSTGRES_PASSWORD: medusa` dans le compose au lieu de `POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}`.
- **`.env.example` incomplet** : une variable utilisée dans le compose mais absente de l'example → casse silencieusement le quick start.
- **Mot de passe trivial dans `.env.example`** : `password=password` ou `secret=12345`. Préférer des valeurs longues, pseudo-aléatoires marquées comme "à régénérer en prod".
- **`:latest` sur des images Docker** ou versions non reproductibles.
- **`INSTALL.md` qui décrit autre chose** que ce qui est dans `docker-compose.yml` (commandes inventées, ports incohérents).
- **Quick start verbeux** (> 6 commandes) ou **section `Configuration` absente / incomplète** (variable non documentée).
- **Sections absentes ou hors ordre** dans `INSTALL.md`.
- **Build non reproductible** : Dockerfile qui télécharge sans pin de version, sans `--frozen-lockfile` / équivalent.

## Précision pédagogique

Le lecteur cible est un dev qui :

- A Docker installé (Docker Desktop, OrbStack, Colima, ou Docker Engine sur Linux).
- N'a **pas** Node, npm, yarn, pnpm, Postgres, Redis, etc. installés localement.
- Veut faire tourner le projet sans polluer sa machine.
- Travaille peut-être sur plusieurs projets simultanément → besoin que les ports / credentials soient totalement isolables via `.env`.

`INSTALL.md` doit l'amener à un projet qui tourne en moins de 5 minutes (build inclus, hors download des images Docker la 1ère fois).
