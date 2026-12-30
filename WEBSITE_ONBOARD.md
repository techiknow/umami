# Website Onboarding & Management (`analytics.techiknow.com`)

Operational guide for adding, integrating, verifying, and managing websites in the self-hosted Umami instance at `https://analytics.techiknow.com`.

## 1. Instance Details & First-Time Admin Setup

| Item | Value |
| --- | --- |
| Dashboard URL | `https://analytics.techiknow.com` |
| Tracker Script URL | `https://analytics.techiknow.com/script.js` |
| Collection Endpoint | `https://analytics.techiknow.com/api/send` |
| Initial Admin Login | `admin` / `umami` *(change immediately)* |

**First-time hardening checklist:**
1. Sign in and immediately change the password (**Settings → Profile → Password**).
2. Enable 2FA under **Settings → Profile** (supported via `TWO_FACTOR_ENCRYPTION_KEY` in `.env`).

---

## 2. Onboarding a New Website

### Step 1: Register the Website in Umami
1. Open **Settings → Websites → Add website**.
2. Enter:
   - **Name:** human-readable project/site name (e.g., `techiknow.com`).
   - **Domain:** primary production hostname without protocol (e.g., `techiknow.com`).
3. Click **Save**, then click **Edit** on the new website and copy its **Website ID** (UUID).

### Step 2: Configure Environment Variables & Tracker Injection

Follow the workspace convention: **never hardcode website IDs or tracker URLs in source files**, and only render the `<script>` tag when both the script URL and website ID are non-empty (so local dev and offline builds stay clean).

#### SvelteKit (runtime `.env` via `$env/dynamic/public`)

Add to `.env` (and document commented defaults in `.env.example`):

```env
PUBLIC_UMAMI_SCRIPT_URL=https://analytics.techiknow.com/script.js
PUBLIC_UMAMI_WEBSITE_ID=<website-uuid>
PUBLIC_UMAMI_DOMAINS=example.com,www.example.com
```

In `src/routes/+layout.svelte`:

```svelte
<script lang="ts">
  import { env } from '$env/dynamic/public';
</script>

<svelte:head>
  {#if env.PUBLIC_UMAMI_SCRIPT_URL && env.PUBLIC_UMAMI_WEBSITE_ID}
    <script
      defer
      src={env.PUBLIC_UMAMI_SCRIPT_URL}
      data-website-id={env.PUBLIC_UMAMI_WEBSITE_ID}
      data-domains={env.PUBLIC_UMAMI_DOMAINS || undefined}
    ></script>
  {/if}
</svelte:head>
```

#### Next.js (`app/layout.tsx`)

Add to `.env` (use `NEXT_PUBLIC_UMAMI_*` for build-time injection, or `UMAMI_*` read in a Server Component for runtime changes without rebuilding):

```env
NEXT_PUBLIC_UMAMI_SCRIPT_URL=https://analytics.techiknow.com/script.js
NEXT_PUBLIC_UMAMI_WEBSITE_ID=<website-uuid>
NEXT_PUBLIC_UMAMI_DOMAINS=example.com,www.example.com
```

In `src/app/layout.tsx`:

```tsx
import Script from 'next/script';

const umamiScriptUrl = process.env.NEXT_PUBLIC_UMAMI_SCRIPT_URL;
const umamiWebsiteId = process.env.NEXT_PUBLIC_UMAMI_WEBSITE_ID;
const umamiDomains = process.env.NEXT_PUBLIC_UMAMI_DOMAINS;

// Inside <body> or <head>:
{umamiScriptUrl && umamiWebsiteId && (
  <Script
    defer
    src={umamiScriptUrl}
    data-website-id={umamiWebsiteId}
    {...(umamiDomains ? { 'data-domains': umamiDomains } : {})}
    strategy="afterInteractive"
  />
)}
```

#### Static HTML / Generic Sites

Add inside `<head>`:

```html
<script
  defer
  src="https://analytics.techiknow.com/script.js"
  data-website-id="<website-uuid>"
  data-domains="example.com,www.example.com"
></script>
```

### Step 3: Content-Security-Policy (CSP)

If the target site sends a `Content-Security-Policy` header, allow the Umami origin in both `script-src` and `connect-src`:

```text
script-src 'self' https://analytics.techiknow.com;
connect-src 'self' https://analytics.techiknow.com;
```

---

## 3. Verification Checklist

1. **Local dev no-op:** With Umami env vars unset locally, view page source and confirm no `analytics.techiknow.com` script tag is rendered.
2. **Production script load:** Open the production site with DevTools → **Network** (disable ad-blocker temporarily) and confirm:
   - `GET https://analytics.techiknow.com/script.js` → `200 OK`
   - `POST https://analytics.techiknow.com/api/send` → `200 OK`
3. **Realtime check:** Open the website in Umami → **Realtime** and confirm your pageview appears within a few seconds.
4. **Domain guard:** Confirm `data-domains` matches the exact production hostname(s) so staging/localhost visits are not recorded.

---

## 4. Custom Events & Optional Tracker Attributes

### Declarative Event Tracking
Attach `data-umami-event` (and optional `data-umami-event-*` properties) to any interactive element:

```html
<button
  data-umami-event="signup-click"
  data-umami-event-plan="pro"
>
  Sign Up
</button>
```

### Programmatic Event Tracking
Guard against the script not being loaded (local dev or ad-blockers):

```ts
window.umami?.track('checkout-started', { plan: 'pro' });
```

### Useful `<script>` Attributes

| Attribute | Purpose |
| --- | --- |
| `data-domains="a.com,b.com"` | Restrict tracking to specific hostnames (prevents localhost/preview noise). |
| `data-exclude-search="true"` | Strip query strings from tracked URLs. |
| `data-exclude-hash="true"` | Strip `#fragment` from tracked URLs. |
| `data-do-not-track="true"` | Respect the browser's Do Not Track setting. |
| `data-auto-track="false"` | Disable automatic pageviews when tracking manually via `umami.track()`. |

---

## 5. Ongoing Management & Operations

### Website Administration (Umami UI)
- **Rename / Update Domain:** **Settings → Websites → Edit** (changing the display domain does not change the Website ID).
- **Public Share Link:** **Settings → Websites → Edit → Share URL** — toggle on to generate a read-only public dashboard link; toggle off or regenerate to revoke access.
- **Users & Teams:** Manage accounts under **Settings → Users** and scoped multi-site access under **Settings → Teams**.
- **Reset vs. Delete Data:** Under **Settings → Websites → Edit → Data**:
  - **Reset** clears all collected events/sessions while keeping the Website ID and integration intact.
  - **Delete** permanently removes the website and invalidates its Website ID.

### Backups
All analytics data lives in the shared `postgres` container (`services_net`), database `umami`. On-demand logical backup:

```zsh
docker exec postgres sh -c 'pg_dump -U "$POSTGRES_USER" -Fc umami' > "umami-$(date +%Y%m%d).dump"
```

### Troubleshooting

| Symptom | Likely Cause | Fix |
| --- | --- | --- |
| `script.js` blocked in DevTools (`ERR_BLOCKED_BY_CLIENT`) | Browser ad-blocker blocking `/script.js` or `analytics.*` | Test in an incognito window without blockers; optionally set `TRACKER_SCRIPT_NAME` / `COLLECT_API_ENDPOINT` in Umami's `.env` and rebuild/restart. |
| `Refused to load script` / `Refused to connect` in Console | Target site's CSP blocks `analytics.techiknow.com` | Add `https://analytics.techiknow.com` to `script-src` and `connect-src`. |
| `script.js` loads (`200`) but no `POST /api/send` | `data-domains` does not match `window.location.hostname` | Update `data-domains` to include the exact hostname (e.g., both `example.com` and `www.example.com`). |
| `POST /api/send` returns `400` or `404` | Invalid or deleted `data-website-id` | Copy the current Website ID from **Settings → Websites → Edit**. |
| `502 Bad Gateway` on `analytics.techiknow.com` | NPM upstream port mismatch or `umami` container unhealthy | Verify `docker ps` health and confirm NPM forwards to `http://umami:<PORT>` (default `3000`) over `proxy_net`. |
