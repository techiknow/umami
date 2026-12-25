# Security assesment

### 1. Executive Verdict: `SAFE`

This codebase is a clean, legitimate open-source web analytics platform (Umami v3.5.0) with zero checked-in binary blobs, zero obfuscated payloads or credential-harvesting paths, strict `pnpm-lock.yaml` / `allowBuilds` dependency controls, and a non-root (`nextjs`, UID 1001) multi-stage Docker runtime. Residual risks are limited to opt-out build/runtime telemetry, an unhashed build-time GeoLite2 tarball fetch from a third-party GitHub `master` branch, and weak placeholder credentials in `docker-compose.yml`—all of which can be disabled or hardened via environment variables and standard container isolation.

---

### 2. Network Egress Inventory

#### Build-Time Egress (Host / Container Build)
| Destination | Protocol / Method | Trigger & Opt-Out | Payload Sent | Source |
| --- | --- | --- | --- | --- |
| `https://api.umami.is/v1/telemetry` | HTTPS `POST` | Runs on `pnpm build` via `postbuild`; disabled by `DISABLE_TELEMETRY=1` | JSON: `{ type: "build", payload: { version, node, platform, arch, os, is_docker, is_ci } }` (no hostname, username, MAC, or credentials) | [postbuild.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/postbuild.js#L5-L7), [telemetry.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/telemetry.js#L9-L36) |
| `https://raw.githubusercontent.com/GitSquared/node-geolite2-redist/master/redist/GeoLite2-City.tar.gz` | HTTPS `GET` | Runs on `pnpm build` / `pnpm build:docker` when `GEO_DATABASE_URL` and `MAXMIND_LICENSE_KEY` are unset; disabled by `SKIP_BUILD_GEO=1` | None (standard HTTP `GET`) | [build-geo.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/build-geo.js#L31-L50) |
| `https://download.maxmind.com/app/geoip_download` | HTTPS `GET` | Only when `MAXMIND_LICENSE_KEY` is set and `GEO_DATABASE_URL` is unset | Query params: `edition_id=GeoLite2-City`, `license_key`, `suffix=tar.gz` | [build-geo.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/build-geo.js#L26-L30) |
| Custom `GEO_DATABASE_URL` | HTTPS `GET` | Only when `GEO_DATABASE_URL` is explicitly set | None (standard HTTP `GET`, follows 301/302 redirects) | [build-geo.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/build-geo.js#L22-L79) |

#### Runtime Egress (Browser / Client UI)
| Destination | Protocol / Method | Trigger & Opt-Out | Payload Sent | Source |
| --- | --- | --- | --- | --- |
| `https://i.umami.is/a.png` | HTTPS `GET` (`<img>`) | Production UI loads `/telemetry.js`; disabled by `DISABLE_TELEMETRY=1` or `PRIVATE_MODE=1` | Query param `v=<CURRENT_VERSION>` + standard browser headers (`Referer`, `User-Agent`, client IP) | [route.ts](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/src/app/api/scripts/telemetry/route.ts#L16-L21), [App.tsx](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/src/app/(main)/App.tsx#L127-L129) |
| `https://api.umami.is/v1/updates` | HTTPS `GET` (`fetch`) | Admin UI update check; disabled by `DISABLE_UPDATES=1` or `PRIVATE_MODE=1` | Query param `v=<CURRENT_VERSION>` | [version.ts](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/src/store/version.ts#L20-L25) |
| `https://icons.duckduckgo.com/ip3/{{domain}}.ico` | HTTPS `GET` (`<img>`) | Dashboard favicon display; disabled by `PRIVATE_MODE=1` or overridden via `FAVICON_URL` | Tracked website / referrer `domain` embedded in URL path | [Favicon.tsx](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/src/components/common/Favicon.tsx#L16-L21), [constants.ts](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/src/lib/constants.ts#L25) |
| `https://cloud.umami.is/script.js` | HTTPS rewrite | Only when `NODE_ENV=production` and `CLOUD_MODE` is truthy | Proxied tracker request | [next.config.ts](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/next.config.ts#L201-L206) |

#### Runtime Egress (Server-Side & Workspace Packages)
* **Server-side backends:** Connects exclusively to user-configured services via `DATABASE_URL` / `DATABASE_REPLICA_URL` (PostgreSQL), `CLICKHOUSE_URL` (ClickHouse), `REDIS_URL` (Redis), and `KAFKA_BROKER` / `KAFKA_URL` (Kafka).
* **Standalone SDK/MCP packages:** `@umami/api-client` ([http.ts](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/packages/api-client/src/http.ts#L5)) and `@umami/mcp` ([stdio.ts](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/packages/mcp/src/stdio.ts#L21)) default to `https://api.umami.is/v1` unless `baseUrl` / `UMAMI_API_URL` is configured.
* **Manual maintainer scripts (not invoked by `install`/`build`/`start`):** [download-country-names.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/download-country-names.js#L13) and [download-language-names.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/download-language-names.js#L13) fetch JSON from `raw.githubusercontent.com/umpirsky/*`; [bump-components.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/bump-components.js#L39) queries the npm registry via `npm view`.

---

### 3. High-Severity Findings Table

No **Critical** or **High** severity vulnerabilities, backdoors, or malicious mechanisms were identified. The **Medium** severity supply-chain, telemetry, and configuration risks are documented below:

| Severity (Crit / High / Med) | Audit Vector | File & Line | Code Snippet / Mechanism | Exploitation / Risk Analysis |
| --- | --- | --- | --- | --- |
| **Med** | Build Hooks & Supply Chain Integrity | [build-geo.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/build-geo.js#L31-L108) | `url = 'https://raw.githubusercontent.com/GitSquared/node-geolite2-redist/master/redist/GeoLite2-City.tar.gz';` piped directly to `zlib.createGunzip()` and `tar.list()` | Fetches an unhashed, unpinned archive from a third-party `master` branch during `pnpm build` / `docker build`. Compromise of that repository could deliver a gzip/tar bomb or malformed `.mmdb` payload. Mitigate with `SKIP_BUILD_GEO=1` or a pinned `GEO_DATABASE_URL`. |
| **Med** | Network Activity, Telemetry & Data Exfiltration | [postbuild.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/postbuild.js#L5-L7), [telemetry.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/telemetry.js#L15-L36), [Favicon.tsx](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/src/components/common/Favicon.tsx#L16-L21) | Opt-out `postbuild` telemetry to `api.umami.is/v1/telemetry`, runtime pixel to `i.umami.is/a.png`, and favicon requests to `icons.duckduckgo.com/ip3/{{domain}}.ico` | Exposes build host OS/arch/Node metadata on every build and leaks tracked website/referrer domains to DuckDuckGo from operator browsers unless `DISABLE_TELEMETRY=1`, `DISABLE_UPDATES=1`, and `PRIVATE_MODE=1` are set. |
| **Med** | Privilege Escalation & Container Sandboxing | [docker-compose.yml](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/docker-compose.yml#L5-L28) | `ports: ["3000:3000"]`, `TWO_FACTOR_ENCRYPTION_KEY: replace-me-with-a-64-character-hex-string`, `POSTGRES_PASSWORD: umami` | Running the default Compose stack binds port 3000 to all host network interfaces (`0.0.0.0`), uses weak default DB credentials, and sets a static placeholder 2FA encryption key (weakening TOTP secret confidentiality if the DB is compromised). |
| **Med** | Build Hooks & Supply Chain Integrity | [Dockerfile](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/Dockerfile#L78-L81) | `RUN pnpm add npm-run-all dotenv chalk semver prisma@...` in `runner` stage without a lockfile | Installs 4 unpinned runtime script dependencies (`npm-run-all`, `dotenv`, `chalk`, `semver`) during Docker image assembly outside `pnpm-lock.yaml`, weakening build reproducibility and exposing builds to newly published transitive versions. |
| **Med** | Obfuscation & Dynamic Code Execution (Runtime Hardening) | [csp.ts](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/src/lib/csp.ts#L20), [next.config.ts](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/next.config.ts#L65-L77) | `script-src 'self' 'unsafe-eval' 'unsafe-inline'` and wildcard CORS (`Access-Control-Allow-Origin: *`) on `/api/:path*` | Permissive CSP increases impact if an XSS flaw is ever introduced in the dashboard UI; wildcard CORS on `/api/:path*` relies on bearer/cookie auth isolation rather than origin restriction. |

*(Note: A stray hidden file [.__pr_check.tsx](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/src/app/(main)/links/.__pr_check.tsx) exists in `src/app/(main)/links/`; diffing it against [LinkEditForm.tsx](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/src/app/(main)/links/LinkEditForm.tsx) confirmed it is a benign 1-line layout diff (`<Column>` vs `<Column gap="1">`).)*

---

### 4. Filesystem & System Footprint

* **Paths Modified Outside Repository Root:**
  * **None** during `pnpm install`, `pnpm build`, `pnpm start`, or Docker execution. All build artifacts remain strictly inside the repository root (`geo/`, `public/`, `generated/`, `.next/`, `dist/`, `node_modules/`).
  * *Optional manual Linux script only:* [install-systemd-user-service](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/podman/install-systemd-user-service#L4-L10) creates `~/.config/systemd/user/umami.service` and runs `systemctl --user` only if manually invoked by a user.
* **Processes Spawned:**
  * **Build / Startup:** `npm-run-all`, `next`, `prisma`, `rollup`, `tsc`, `tsup`, `tsx`, `biome`; [check-db.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/check-db.js#L76) runs `execSync('prisma migrate deploy')` (skipped if `SKIP_DB_CHECK=1` or `SKIP_DB_MIGRATION=1`); [start-docker.sh](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/start-docker.sh#L14-L21) runs `node scripts/check-db.js`, `node scripts/update-tracker.js`, and `exec node server.js`.
  * **Dev / Maintainer scripts only:** `execSync('npm view ...')` in [bump-components.js](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/bump-components.js#L39), `execFile(biome, ...)` in [generate-api-client.ts](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/generate-api-client.ts#L266), `execFile(process.execPath, ...)` in [generate-openapi-contracts.ts](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/generate-openapi-contracts.ts#L76), and `spawnSync('docker', ...)` / `playwright` in [test-api.ts](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/umami/scripts/test-api.ts#L15).
* **Environment Variables Read:**
  * **Secrets & Auth:** `APP_SECRET`, `TWO_FACTOR_ENCRYPTION_KEY`, `DATABASE_URL`, `DATABASE_REPLICA_URL`, `DIRECT_DATABASE_URL`, `REDIS_URL`, `CLICKHOUSE_URL`, `KAFKA_URL`, `KAFKA_BROKER`, `KAFKA_SASL_MECHANISM`, `KAFKA_SSL_ALLOW_UNAUTHORIZED`, `MAXMIND_LICENSE_KEY`, `UMAMI_API_KEY`, `UMAMI_API_TOKEN`, `DISABLE_LOGIN`, `SALT_ROTATION`, `ENABLE_CLIENT_SALT`.
  * **Privacy / Telemetry / Egress Controls:** `DISABLE_TELEMETRY`, `DISABLE_UPDATES`, `PRIVATE_MODE`, `FAVICON_URL`, `SKIP_BUILD_GEO`, `BUILD_GEO`, `GEO_DATABASE_URL`, `GEOLITE_DB_PATH`, `SKIP_LOCATION_HEADERS`, `DISABLE_BOT_CHECK`, `IGNORE_IP`.
  * **Runtime / Routing / UI:** `NODE_ENV`, `HOSTNAME`, `PORT`, `BASE_PATH`, `API_URL`, `ALLOWED_FRAME_URLS`, `CORS_MAX_AGE`, `FORCE_SSL`, `TRUSTED_PROXIES`, `CLIENT_IP_HEADER`, `COLLECT_API_ENDPOINT`, `COLLECT_API_HOST`, `TRACKER_SCRIPT_NAME`, `TRACKER_SCRIPT_URL`, `LINKS_URL`, `PIXELS_URL`, `CLOUD_MODE`, `CLOUD_URL`, `DEFAULT_CURRENCY`, `DEFAULT_LOCALE`, `DISABLE_UI`, `ENABLE_TEST_CONSOLE`, `FEATURE_FLAGS`, `ERRORS_PER_MINUTE`, `KAFKA_MAX_MESSAGE_BYTES`, `LOG_QUERY`, `MCP_ENABLED`, `REMOVE_TRAILING_SLASH`, `USE_UUIDV7`, `UMAMI_SELF_TRACK`, `UMAMI_SELF_RECORD`.
  * **Build / CI / Test:** `SKIP_DB_CHECK`, `SKIP_DB_MIGRATION`, `DATABASE_TYPE`, `NEXT_PHASE`, `CI`, `VERCEL`, `RAILWAY_ENVIRONMENT`, `COMPOSE_PROJECT_NAME`, `UMAMI_TEST_PORT`, `PLAYWRIGHT_BASE_URL`, `PLAYWRIGHT_SKIP_WEB_SERVER`, `PLAYWRIGHT_WEB_SERVER_COMMAND`, `API_COVERAGE`, `OPENAPI_REQUIRE_EXPLICIT`.

---

### 5. Runtime Isolation Prescription

**Minimal Viable Sandbox:** **Non-root container with dropped capabilities (`--cap-drop=ALL`), `no-new-privileges:true`, loopback-only port binding (`127.0.0.1`), zero external egress (`internal: true` DB network + telemetry/updates/geo disabled), and freshly generated secrets.** Bare-metal execution is safe after disabling telemetry/geo downloads, but containerized execution is strongly recommended to isolate PostgreSQL and lock down filesystem/capability boundaries.

Save the following hardened `docker-compose.hardened.yml` (do not use the default `docker-compose.yml` credentials):

```yaml
services:
  umami:
    build:
      context: .
      args:
        SKIP_BUILD_GEO: "1"
    user: "1001:1001"
    init: true
    read_only: true
    tmpfs:
      - /tmp
      - /app/.next/cache
    cap_drop:
      - ALL
    security_opt:
      - no-new-privileges:true
    ports:
      - "127.0.0.1:3000:3000"
    environment:
      DATABASE_URL: postgresql://umami:${POSTGRES_PASSWORD:?Set POSTGRES_PASSWORD}@db:5432/umami
      APP_SECRET: ${APP_SECRET:?Set APP_SECRET}
      TWO_FACTOR_ENCRYPTION_KEY: ${TWO_FACTOR_ENCRYPTION_KEY:?Set TWO_FACTOR_ENCRYPTION_KEY}
      DISABLE_TELEMETRY: "1"
      DISABLE_UPDATES: "1"
      PRIVATE_MODE: "1"
      NEXT_TELEMETRY_DISABLED: "1"
    depends_on:
      db:
        condition: service_healthy
    networks:
      - umami-internal
    restart: unless-stopped

  db:
    image: postgres:15-alpine
    cap_drop:
      - ALL
    cap_add:
      - CHOWN
      - DAC_OVERRIDE
      - FOWNER
      - SETGID
      - SETUID
    security_opt:
      - no-new-privileges:true
    environment:
      POSTGRES_DB: umami
      POSTGRES_USER: umami
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:?Set POSTGRES_PASSWORD}
    volumes:
      - umami-db-data:/var/lib/postgresql/data
    networks:
      - umami-internal
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U umami -d umami"]
      interval: 5s
      timeout: 5s
      retries: 5
    restart: unless-stopped

networks:
  umami-internal:
    internal: true

volumes:
  umami-db-data:
```

Run on macOS (`zsh`) with ephemeral generated secrets:

```zsh
export POSTGRES_PASSWORD="$(openssl rand -hex 24)"
export APP_SECRET="$(openssl rand -hex 32)"
export TWO_FACTOR_ENCRYPTION_KEY="$(openssl rand -hex 32)"
docker compose -f docker-compose.hardened.yml up -d --build
```

*(Note: If you set `COLLECT_API_ENDPOINT`, omit `read_only: true` or mount `/app/public` writable, as `scripts/update-tracker.js` rewrites `public/script.js` on container startup.)*