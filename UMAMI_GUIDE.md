# Umami Setup & Management Guide (`analytics.techiknow.com`)

Day-to-day operational guide for configuring and managing **Dashboard, Teams, Boards, Websites, Links, Pixels, Share Links, Admin/Security, and API Keys** on `https://analytics.techiknow.com`.

- For server deployment and Docker/NPM setup, see [DEPLOY.md](./DEPLOY.md).
- For tracker script snippets, `.env` contracts, and CSP setup when onboarding a new website, see [WEBSITE_ONBOARD.md](./WEBSITE_ONBOARD.md).

---

## 1. Dashboard (`/dashboard`)

The Dashboard is your top-level overview across all websites in your current scope (personal or selected team).

- **Switch Scope:** Use the workspace/team switcher in the navigation bar to toggle between your personal account and any team.
- **Customize Layout:** Click **Edit** (`/dashboard/edit`) to choose which websites appear, toggle charts, and reorder cards. Click **Save** when finished.
- **Date Range & Filtering:** Change the global date range selector at the top to update all summary cards simultaneously.

---

## 2. Teams (`/teams`, `/settings/teams`)

Teams group websites, boards, links, and pixels under shared ownership so multiple users can collaborate without sharing credentials.

### Create a Team
1. Go to **Settings → Teams → Create team** (`/settings/teams`).
2. Enter a team name and save. Umami generates a unique **Access Code**.

### Invite & Manage Members
1. Open **Settings → Teams → Edit** on the team.
2. Share the **Access Code** with teammates — they join via **Settings → Teams → Join team**.
3. Rotate the **Access Code** anytime if it was shared broadly.
4. Assign member roles under the **Members** tab:

| Role | Capabilities |
| --- | --- |
| `owner` | Full control, including deleting the team and managing all roles. |
| `manager` | Manage team members, websites, boards, links, and pixels. |
| `member` | Create and view team resources; limited administrative controls. |
| `view-only` | Read-only access to team analytics and resources. |

### Transfer Websites to a Team
Open the website's **Settings → General → Transfer** (or **Settings → Websites → Edit**) to move a personal website into a team (or back to a user). The Website ID stays unchanged.

---

## 3. Boards (`/boards`)

Boards are custom multi-widget analytics views that combine metrics from one or more websites onto a single layout (ideal for executive overviews, campaign monitoring, or TV/status displays).

### Create & Design a Board
1. Open **Boards → Create board** (`/boards/create`), give it a name and description, and save.
2. Open the board and click **Design** (`/boards/<boardId>/design`) to add, resize, and arrange widgets (stats, charts, breakdowns, events, etc.) from any website in scope.
3. Click **Edit** (`/boards/<boardId>/edit`) to update metadata or **Clone** to duplicate an existing board as a template.

### Share a Board
Open the board's settings/share menu to create a public read-only link (`/share/<slug>`). Revoke or regenerate the share link anytime.

---

## 4. Websites (`/websites`)

Websites are the core JS-tracked properties. See [WEBSITE_ONBOARD.md](./WEBSITE_ONBOARD.md) for snippet and `.env` integration.

### Lifecycle Management
- **Add:** **Settings → Websites → Add website** (set Name + Domain, then copy the Website ID).
- **Edit:** Update Name or Domain without changing the Website ID.
- **Transfer:** Move ownership between your personal account and a Team.
- **Reset vs. Delete:**
  - **Reset** wipes historical events/sessions while preserving the Website ID and active integration.
  - **Delete** permanently removes the website and invalidates its Website ID.

### Analytics & Built-In Tools (Per Website)
Each website view (`/websites/<websiteId>`) includes:

| Section | Purpose |
| --- | --- |
| **Overview & Compare** | Pageviews, visits, bounce rate, visit duration, referrers, geo, devices, and period-over-period comparison (`/compare`). |
| **Realtime** | Live active visitors, current pages, and incoming events (`/realtime`). |
| **Events & Event Data** | Custom `umami.track(...)` / `data-umami-event` counts and custom property breakdowns (`/events`, `/event-data`). |
| **Sessions & Session Data** | Individual visitor journeys and custom session attributes (`/sessions`, `/session-data`). |
| **Reports** | Funnels, Retention, Journeys, Attribution, Goals, Revenue, UTM, Breakdown, Performance (Web Vitals), and Heatmaps. |
| **Segments & Cohorts** | Saved reusable filter rules (`/segments`) and time-based user retention groups (`/cohorts`). |
| **Annotations** | Timestamped notes on charts (e.g., deploys, marketing launches, outages) (`/annotations`). |
| **Session Replays** | Enable the recorder in website settings to capture and inspect DOM session replays (`/replays`). |
| **Errors** | Track client-side JavaScript errors per website (`/errors`). |
| **Test Console** | Open `/console/<websiteId>` to fire test pageviews/events and verify tracking end-to-end. |
| **Integrations** | Optional Google Ads (`/google-ads`) and Search Console (`/search-console`) views when configured. |

---

## 5. Links (`/links`)

Links are tracked redirect URLs hosted on your Umami domain — useful for social bios, newsletters, QR codes, and external campaigns where you don't control the destination site.

### Create & Use a Tracked Link
1. Go to **Links → Add link** (`/links`).
2. Set:
   - **Name:** internal label (e.g., `GitHub Bio`).
   - **URL:** destination URL (`https://...`).
   - **Slug:** custom or auto-generated path segment.
3. Share the generated URL:
   ```text
   https://analytics.techiknow.com/q/<slug>
   ```
4. View click counts, referrers, countries, devices, and time-series charts under **Links → `<Link>`**.
5. Edit the destination URL anytime via **Edit** (`/links/<linkId>/edit`) without changing the shared `/q/<slug>` link.

---

## 6. Pixels (`/pixels`)

Pixels are 1×1 transparent tracking endpoints for environments where JavaScript cannot run (HTML emails, newsletters, Markdown READMEs, PDFs, third-party listings).

### Create & Embed a Tracking Pixel
1. Go to **Pixels → Add pixel** (`/pixels`).
2. Set a **Name** and **Slug**, then save.
3. Embed the pixel URL as an image:
   ```html
   <img src="https://analytics.techiknow.com/p/<slug>" alt="" width="1" height="1" />
   ```
   Or in Markdown:
   ```markdown
   ![](https://analytics.techiknow.com/p/<slug>)
   ```
4. Monitor opens/impressions, geo, and client metadata under **Pixels → `<Pixel>`**.

*(Note: Some email clients proxy or block remote images, so pixel counts represent a lower bound.)*

---

## 7. Share Links, Admin, Security & API Keys

### Public Share Links (`/share/<slug>`)
Websites, Boards, Links, and Pixels all support read-only public **Share Links**:
- Enable under each resource's **Edit / Share** settings to generate `https://analytics.techiknow.com/share/<slug>`.
- Disable or delete the share entry to immediately revoke public access.

### Admin Controls (`/admin`)
Available to users with the `admin` role:
- **Users (`/admin/users`):** Create accounts, reset passwords, assign roles (`admin`, `user`, `view-only`), or remove users.
- **Teams (`/admin/teams`) & Websites (`/admin/websites`):** Global visibility and management across all tenants.
- **Security (`/admin/security`):** Enforce **Global 2FA** so all users are required to configure TOTP two-factor authentication.

### Personal Settings & API Keys (`/settings`)
- **Profile (`/settings/profile`):** Update display name and password.
- **Security (`/settings/security`):** Configure TOTP 2FA and store backup codes safely.
- **Preferences (`/settings/preferences`):** Set default timezone, date range, language, and theme.
- **API Keys (`/settings/api-keys`):** Generate personal API keys for programmatic access to `/api/*` endpoints or the Umami MCP endpoint (`/mcp`). Revoke unused keys immediately.
