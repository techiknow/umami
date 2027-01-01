# Deploy Guide (`umami`)

- **Stack path:** `/opt/stacks/umami` (Dockge)
- **Domain:** `analytics.techiknow.com`

## 1. Ensure External Docker Networks Exist

```zsh
docker network inspect proxy_net >/dev/null 2>&1 || docker network create proxy_net
docker network inspect services_net >/dev/null 2>&1 || docker network create --internal services_net
```

## 2. Provision PostgreSQL Role & Database

Requires the shared `postgres` container running on `services_net`.

```zsh
export UMAMI_DB_PASSWORD="$(openssl rand -hex 24)"

docker exec -i postgres sh -c 'psql -U "$POSTGRES_USER" -d "${POSTGRES_DB:-$POSTGRES_USER}" -v ON_ERROR_STOP=1' <<SQL
CREATE ROLE umami WITH LOGIN PASSWORD '${UMAMI_DB_PASSWORD}';
CREATE DATABASE umami OWNER umami;
SQL

docker exec -i postgres sh -c 'psql -U "$POSTGRES_USER" -d umami -v ON_ERROR_STOP=1' <<'SQL'
GRANT ALL ON SCHEMA public TO umami;
SQL

echo "DATABASE_URL=postgresql://umami:${UMAMI_DB_PASSWORD}@postgres:5432/umami"
```

## 3. Create `.env` & Generate Secrets

```zsh
cp .env.example .env
chmod 600 .env
openssl rand -hex 32 # APP_SECRET
openssl rand -hex 32 # TWO_FACTOR_ENCRYPTION_KEY
```

Set `DATABASE_URL`, `APP_SECRET`, and `TWO_FACTOR_ENCRYPTION_KEY` in `.env`.

## 4. Build, Start & Verify

`docker compose up -d --build` downloads the latest `GeoLite2-City.mmdb` into `/app/geo` inside the image and mounts `./data` at `/app/data`. To override the bundled database without rebuilding, place a custom file at `./data/geo/GeoLite2-City.mmdb`.

```zsh
GIT_HASH=$(git rev-parse --short HEAD) docker compose up -d --build
docker compose ps # confirm container "umami" is healthy
```

## 5. Nginx Proxy Manager Ingress (`proxy_net`)

| Setting | Value |
| --- | --- |
| Domain | `analytics.techiknow.com` |
| Forward Target | `http://umami:3000` (or `http://umami:<PORT>` if `PORT` is overridden in `.env`) |
| TLS | SSL + Force SSL + HTTP/2 + HSTS |
