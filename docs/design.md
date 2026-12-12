# CV app: design

This design came out of a structured design interview. Lasting decisions, from the interview and since, are recorded as ADRs in `docs/adr/`, and the domain terms are defined in `docs/GLOSSARY.md`. It is the input for the spec and the implementation tickets.

## Purpose

A personal website that works as a business card. It shows a live CV, has a Variant for each company the owner applies to, and will get a small blog later. It must be able to grow into a hub for microservices built later.

- **Audience:** recruiters and hiring managers first, fellow developers second.
- **Budget:** at most $100 a year in total.
- **Learning goals:** Rails 7 and 8 features now; TypeScript later, in a separate microservice.

## Stack

- Rails 8, Hotwire (Turbo and Stimulus), importmap, Propshaft
- Plain modern CSS (nesting, custom properties, container queries); no Tailwind, no Node build
- SQLite in production, with Solid Queue and Solid Cache (see ADR 0004)
- Only the Rails frameworks the app uses are loaded: Active Record, Active Job, Action Controller and Action View. Active Storage, Action Text, Action Mailbox, Action Mailer and Action Cable are left out (since 0.4.0, #57), so their routes and JavaScript don't exist. Nothing needs a socket: Turbo works without Action Cable, and admin pages answer with Turbo Streams in their responses, not live pushes
- Tests: RSpec (rspec-rails), factory_bot_rails and Capybara system specs. System specs use rack_test by default and headless Chrome only for JavaScript features such as the countdown and drag-to-reorder. Minitest is removed. VCR or WebMock is added when the GitHub job spec needs it; shoulda-matchers is added only when a spec needs it.

## Hosting and operations

- **One small VPS** (2 vCPU, 4 GB RAM, 80 GB disk, about €60 a year) in the EU, deployed with Kamal 2
  - Chosen on price and availability: the usual budget providers had their cheapest plans sold out or unorderable, and the next tier up was far over budget
  - Kamal and Litestream make the server disposable, so moving to another host is cheap: point `DEPLOY_HOST` at it, restore the database from R2, run `kamal setup` (see "Backups and restore" in `docs/workflow.md`)
- Domain: **shchetkov.dev**, with DNS on Cloudflare's free plan
- Web traffic reaches the server only through a **Cloudflare Tunnel** (see ADR 0005)
  - A `cloudflared` Kamal accessory, pinned to an exact version, connects out to Cloudflare (`kamal deploy` doesn't restart accessories: after bumping the version, run `bin/kamal accessory reboot cloudflared`); kamal-proxy publishes no ports (`publish: false`) and does no TLS (`ssl: false`)
  - The tunnel's routes live in Cloudflare's dashboard (https://dash.cloudflare.com/?to=/:account/tunnels): `shchetkov.dev` and `staging.shchetkov.dev`, both → `http://kamal-proxy:80`, which routes by hostname. Both are CNAMEs to the tunnel, so the server's IP is not in DNS
  - The only open port on the server is SSH (ufw: `22/tcp` LIMIT, everything else denied)
- TLS: Cloudflare serves HTTPS to visitors, with "Always Use HTTPS" on; the tunnel encrypts the hop to the server, so no origin certificate is needed
  - A Cloudflare redirect rule sends `www.shchetkov.dev` to `https://shchetkov.dev`
  - Rails sets `config.assume_ssl = true` and `config.force_ssl = true`
  - `.dev` is HSTS-preloaded, so HTTPS is mandatory everywhere
- **Litestream** replicates the primary database (`storage/production.sqlite3`) continuously to the Cloudflare R2 bucket `cv-app-backups` (free tier, EU jurisdiction), within about a second of each change
  - A Kamal accessory (`litestream/litestream`, pinned like `cloudflared`), so exactly one process replicates even while a deploy runs two app containers; it runs as the app's user, `1000:1000`
  - Cache and queue databases are not replicated; a restore loses only queued jobs
  - A snapshot a day, kept 7 days. Compaction and L0 retention checks run every 5 minutes, not at Litestream's defaults, to stay well inside R2's free million class A operations a month
  - A heartbeat pings a Sentry Cron monitor every 5 minutes while the database syncs; it alerts after 3 missed pings
  - Two R2 tokens, both for `cv-app-backups` only: Read & Write for the accessory, read-only (kept in 1Password) for restores. The app itself holds no R2 token for backups
  - Staging never replicates. Restores, the drill (copy production into staging) and moving servers are in `docs/workflow.md`
- Active Storage stores images (photo, project screenshots) directly in R2; libvips makes the image variants. Both were removed in 0.4.0 because nothing used them, and come back with build step 10 (Active Storage on R2). Until the Profile model exists, the photo is a static asset in the repo
- The admin area can export everything as one YAML file, as a backup a person can read
- **Content Security Policy**, enforced in every environment, so violations show up in development and test too (`config/initializers/content_security_policy.rb`):
  - `default-src`, `script-src`, `style-src`, `font-src`, `base-uri` and `form-action` are `'self'`; `img-src` adds `data:`; `object-src` and `frame-ancestors` are `'none'`
  - Inline `<script>` and `<style>` elements need the nonce, which `SecureRandom` makes fresh for each request. It doesn't come from the session id, so public pages never create a session. `csp_meta_tag` passes it to Turbo's progress bar, and importmap adds it to its own tags
  - The one inline exception is `style-src-attr 'unsafe-inline'`, for the `--i`/`--r` style attributes of the section-title animation. It allows `style` attributes only, never `<style>` elements. Browsers without `style-src-attr` (Safari before 15.4) block those attributes, so they show the section titles without the animation; that is accepted
  - Not report-only: reports would go to a third party, and the site sends visitors' data to none
  - Cloudflare's JavaScript detections inject an inline `<script>`. If Cloudflare doesn't add our nonce to it, the Owner turns JavaScript detections off; the policy is not loosened for it. Staging gets no such script (checked 2026-12-08), so it can't show whether the nonce is reused. Cloudflare's documentation says JavaScript detections read the nonce from the CSP response header and add it to the injected script, and the script it loads comes from `/cdn-cgi/challenge-platform/`, which `'self'` allows. Confirmed on production after the 0.4.0 release (2026-12-10): the injected script carries the response's nonce and passes it on to the script it loads, `challenge-platform` answers 200 after a redirect within `shchetkov.dev`, and the browser console shows no CSP errors, so JavaScript detections stay on
- Other headers: `Permissions-Policy` turns off camera, microphone, geolocation, payment and USB, and `X-Frame-Options: DENY` matches `frame-ancestors 'none'`. Rails' static error pages in `public/` don't get them (#61)
- A free external uptime check on `/up` sends an email on failure
- Errors are reported to **Sentry** (free plan, EU region), from the server side only (`sentry-ruby` and `sentry-rails`): no browser SDK, so the site loads no third-party scripts. `send_default_pii` stays off and IP address storage is disabled in the Sentry project. The DSN lives in Rails credentials; only `RAILS_ENV=production` reads it, so development and test send nothing. Errors carry the release (`vX.Y.Z`, which the Deploy workflow passes to `kamal deploy --version`; the commit SHA on Staging) and the environment from `SENTRY_ENVIRONMENT`. Only errors are sent: performance tracing and release-health session tracking are off. Header, cookie and parameter values whose names look secret (`auth`, `token`, `secret`, `session`, `password`, `key`, `csrf`, …) are replaced by the SDK, and Sentry's server-side Data Scrubber stays on. No list can scrub free text, so exception messages must never contain secrets
- GitHub Actions CI: `test` (RSpec), `lint` (RuboCop) and `brakeman` are required; `bundler_audit` and `scan_js` are optional (see `docs/workflow.md`)
- The first deploy is a manual `bin/kamal setup` from the owner's machine. After that, every deploy is a release: a hand-started Deploy workflow deploys `main`, tags the version and moves the `production` branch (see ADR 0003 and `docs/workflow.md`)
- **Staging** at `staging.shchetkov.dev` is a second Kamal destination on the same server, kept private by Cloudflare Access: a hand-started Deploy staging workflow deploys any branch there before it is released (see ADR 0007 and `docs/workflow.md`)
- Secrets live in Rails credentials and are pulled into `.kamal/secrets` from the environment (GitHub Actions) or, on the owner's machine, from files in `~/.secrets/cv-app/` and the git-ignored `config/master.key`, with originals in 1Password; never stored in git

## Content model

All content is edited in the admin area and stored in the database, so updates go live without a deploy.

The views read the Base CV through one plain Ruby object, `BaseCv`, which reads every section from the database. The Owner edits the **Profile** at `/admin/profile`, **Skills** at `/admin/skills`, **Experience** at `/admin/experiences`, **Education** at `/admin/education`, **Languages** at `/admin/languages` and **Projects** at `/admin/projects`, and restores earlier **Revisions** at `/admin/revisions`. `BaseCv#sections` is the one list of sections, in CV order, that have content: the page's navigation and its section headings both come from it. The Polish consent line at the end of the Polish CV PDF is legal boilerplate, not CV content: it lives in `config/locales/pl.yml` (`cv.recruitment_consent`) and isn't editable. A Variant's names its company and job title instead (`cv.variant_recruitment_consent`).

- **Import on deploy**: `bin/rails cv:import` copies each section from the seed `db/seeds/cv.yml` into its table once: it records each imported section in `base_cv_imported_sections`, and skips a section that is recorded or whose table already has rows. Running it again changes nothing, never overwrites the Owner's edits, and doesn't bring back rows the Owner deleted. The Experiences are imported before the Profile, so a Profile that is Employed in the file finds its current Role. `bin/docker-entrypoint` runs it right after `db:prepare`, so a new database (production, Staging after `staging:reset`, a fresh development setup through `db/seeds.rb`) never shows an empty CV. The imported rows keep the seed's `updated` date as their change time. Only the import reads the seed: it is the starting content for empty databases (the deploy import, `staging:reset`, the specs and the Docker PDF stage). It stays in the repository, because the CV is public anyway, but is never updated from the database, so after the Owner's first edits it is only a starting point.
- **The "Updated" date** (footer, sitemap `lastmod`, JSON-LD `dateModified`) is the time of the latest Revision. Without any Revision it falls back to the latest change of the section models in `BaseCv::SECTION_MODELS`, and with no content at all to the day the CV was first published (`BaseCv::CREATED_ON`, also JSON-LD `dateCreated`). Child records touch their parent, and deleting a whole row touches the Profile, so that fallback moves forward too.
- **Revisions** (ADR 0009): every admin save that changes the Base CV records a `Revision` in the same transaction, through `Revision.record { … }`. A save that fails or changes nothing records none. A Revision holds a JSON snapshot of every section (`BaseCv::Snapshot`): every column of every row, with its id, apart from timestamps and the link to its parent. It also holds a short summary of what changed since the previous one (`BaseCv::Snapshot::Diff`). When there is no Revision yet, the import records the first one, dated with the latest content change: the seed's `updated` on a fresh database. `/admin/revisions` lists them newest first; each one shows how it differs from the CV now, field by field, and can be restored after a confirmation. A restore puts back every row as it was, with the same ids, deletes rows that didn't exist then, and records a new Revision pointing at the one restored, so it can be undone too. All Revisions are kept. The snapshot carries a format number: when a migration changes a Base CV table, add an upgrade to `BaseCv::Snapshot::UPGRADES` so older Revisions still restore. `spec/fixtures/files/revisions/snapshot_format_1.json` checks that. Variants have no Revisions.
- **Profile**: one record, never more (a unique guard column with a check constraint). First and last name, email, Availability, and headline, location, work setup, summary and meta description as `_en`/`_pl` columns; English and the email are required, Polish is optional.
- **Availability**: `open_to_work`, `open_to_offers` or `employed`, with fixed wording in the locale files (`cv.availability.*`). Open to work has a green mark on the page and is text only in the PDF; Open to offers is plain; Employed shows "title @ company" from the current Role, can only be chosen while a current Role exists, and shows the Open to offers wording if that Role later ends.
- **Link**: belongs to the Profile, ordered by hand (`position`); a label, an http(s) URL, display text and an icon from a fixed set (LinkedIn, GitHub or none).
- **Experience**: one employer: the company name (not translated) and a location (`_en`/`_pl`, English required). Experiences are listed by their newest Role's start, newest first. An Experience without Roles is allowed while the Owner fills it in: it is hidden on the CV and marked in the Admin area.
- **Role**: belongs to an Experience; a title (not translated: job titles stay English on both CVs), a start month and an end month, none while current. Months are stored as the first day of the month and entered as "YYYY-MM" in a month field. Roles are listed newest first; the end can't be before the start (validation and a check constraint). At most one Role per Experience is current; if several Experiences have one, the one that started last is the current Role, which "Employed" Availability and the JSON-LD (`jobTitle`, `worksFor`) show.
- **Bullet**: belongs to an Experience, ordered by hand (`position`); one record holds the English and the Polish text together, so a Polish bullet can't go missing or drift out of order. Polish is optional and falls back to English. `cv:import` pairs `bullets_en` and `bullets_pl` by position and stops, importing nothing, with an error naming the company when their counts differ.
- **Education**: degree and school as `_en`/`_pl` columns (English required), and a start and end year, both required, the end not before the start. Listed newest first by end year, so there is no hand ordering. The Admin page edits the whole section in one form with one Save: `SectionForm` takes a section's rows and permitted fields, adds, changes and removes rows, and saves them all in one transaction or none.
- **Skill group**: a name as `_en`/`_pl` columns (English required), ordered by hand (`position`), with at least one Skill. **Skill**: belongs to a skill group, ordered by hand (`position`); one chip, a name as `_en`/`_pl` columns (English required). Bracketed details stay part of the name ("Go (Gin, gRPC)"). A Skill can't move to another group: the Owner removes it and adds it there. `BaseCv` gives each group's Skills as values with an id, a name and whether a Variant highlights them; the page, the PDF and the JSON-LD `knowsAbout` read their names. `cv:import` splits each group's `items_en` and `items_pl` at the commas outside brackets, pairs them by position and stops, importing nothing, with an error naming the group when their counts differ; a Polish name the same as the English one is imported as blank, so a later English edit shows in both languages. The Admin page `/admin/skills` edits every group and its Skills in one form, through `SectionForm` with the Skills as nested attributes, with a `nested-rows` controller for the groups and one inside each group for its Skills.
- **Language**: a name as `_en`/`_pl` columns (English required), a level and a position (ordered by hand). The level is one of `a1 a2 b1 b2 c1 c2 native` (validation and a check constraint); the database and the seed hold the code, and the wording comes from the locale files (`cv.language_level.*`: "C1", "native" / "ojczysty"). `cv:import` stops, importing nothing, with an error naming the Language when a level in the seed is outside the list. The Admin page edits the whole section through `SectionForm`, with `order_by: :position` so a form returned with errors keeps the Owner's order.
- **Project**: a name, an optional context (such as "Internal tool at AirHelp") and a description as `_en`/`_pl` columns (English name and description required), an optional http(s) URL (the same check as a Link's) and a position (ordered by hand). Shown on the CV page only: the CV PDF leaves Projects out. **Stack item**: belongs to a Project, ordered by hand (`position`); one plain name, not translated and not linked to Skills. A Project may have no stack. `cv:import` splits each Project's `stack` line at the commas outside brackets, as for Skills. The Admin page `/admin/projects` edits every Project and its stack in one form, as `/admin/skills` does.
- **Admin pages**: one form and one Save per page. `/admin/experiences` lists the Experiences, adds one (company and location) and deletes one after a confirmation; each Experience has its own page for its company, location, Roles and bullets. Rows are added, removed and moved in the browser by the shared `nested-rows` Stimulus controller.
- Models still to come: `CurrentFocus`
- Each list model has an explicit ordering; description fields hold Markdown
- Translations (see ADR 0002): explicit `*_en` and `*_pl` columns, read through a small hand-written concern, so `record.title` returns the current locale's value. A missing PL value falls back to EN.
- `CurrentFocus`: text in EN and PL and an `eta_at` timestamp

## Per-company variants

Settled in the 0.6.0 planning (2026-12-11, issues #91–#95).

- A **Variant** (`variants`) has:
  - a company name, unique ignoring case: at most one Variant per company
  - a token (`has_secure_token`)
  - a default locale, `en` or `pl`
  - a summary override, in EN and PL (at most 1,000 characters each); blank means the Base CV's summary
  - an optional "Why <company>" note, in EN and PL (at most 500 characters each)
  - optional contact overrides: an email, which replaces the Profile's, and a phone number, which is added
  - an optional job title applied for (at most 150 characters, not translated), which the Polish consent line names together with the company
  - Translated fields follow ADR 0002: a blank Polish field shows the English one
- The Base CV remains the single source of truth; a Variant stores only what differs, and has no Revisions (ADR 0009)
- **The link**: `?for=<company>-<token>`, such as `/?for=acme-corp-6HrsH8…`. The company part is only for reading: the lookup uses the token alone, so renaming the company keeps the link working. The Admin area gives the link in the Variant's default locale (`/` or `/pl`) and can regenerate the token, which ends the old link
  - An unknown or invalid token quietly shows the Base CV, with no error
  - Every link on a Variant page that leads to the CV keeps `for` (the language switches, the CV PDF download); the page's canonical address, Open Graph URL and JSON-LD don't carry it, and neither does the print-only "Website:" line
  - The `for` parameter is filtered out of the logs like a password
  - Variant pages are `noindex` (meta tag and `X-Robots-Tag`), sent with `Cache-Control: private, no-store`, without `rel=canonical` or hreflang alternates (those describe the public Base CV), with Turbo's link prefetch off, and set no cookie
  - The outbound links leak no token: the default `Referrer-Policy: strict-origin-when-cross-origin` sends only the origin
- **How a Variant changes the page** (`VariantCv`, a plain Ruby object that wraps `BaseCv`; the views read either through `@cv`):
  - the summary override replaces the summary
  - "Why <company>" is a section right after Summary, in the navigation and in the CV PDF, shown only when the note is present
  - the email override replaces the Profile's email; the phone appears as a `tel:` link with an icon on screen and as "Phone:" text in the CV PDF
  - "Updated" is the later of the Base CV's date and the Variant's last change
  - Availability and the JSON-LD `jobTitle` and `worksFor` always come from the Base CV
- **Highlight and Hide** (`variant_choices`) apply to Experiences, Skills and Projects; shown is the default and stores nothing
  - Hidden items leave the page, the CV PDF and the JSON-LD `knowsAbout`. A skill group with no Skills left, and a section with nothing left, disappear with their navigation link
  - Highlighted Skills and Projects move to the top of their skill group or section. Highlighted Experiences keep their date order, because a CV reads reverse chronologically (`docs/cv-format.md`, section 2). Several highlighted items keep the Base CV's order among themselves
  - The mark is a light amber accent on screen; in the CV PDF, highlighted Skills are bold and nothing else is marked
  - A choice points at its Base CV row by type and id, with no foreign key: a Revision restore re-creates rows with the same ids, so a choice survives a delete and restore. A choice whose row is gone is ignored
  - The Admin area sets them on the Variant's page, in the same form: each Experience, Skill and Project as Shown, Highlight or Hide
- **Each Variant has its own CV PDF**, rendered by the same job as the Base CV's (ADR 0010) into `storage/cv/variants/<id>/{en,pl}.pdf`, at `/cv.pdf?for=…` and `/pl/cv.pdf?for=…`. It is sent with the same file name as the Base CV's, `noindex` and `private, no-store`, so every download reaches the server and is counted. Every new Revision and every change to a Variant, a new token included, re-renders all of them. A Variant page that fails to render keeps its previous file and doesn't stop the others; deleting a Variant removes its files at once. On boot only the Base CV's PDF is rendered before the app starts, so the deploy time doesn't grow with the number of Variants; the full render is queued for two minutes later, after the old container has stopped
- **Preview**: the Variant's Admin page opens its link and its CV PDF in a new tab; the signed-in Owner's visits aren't counted
- **Visits** (`variant_visits`): one row per `GET` of a Variant page or its CV PDF that answered 200: the time, the locale, and whether it was the CV PDF
  - No IP addresses, user agents or cookies are stored, so no consent banner is needed
  - Not counted: the signed-in Owner, the PDF renderer's own requests, `HEAD` requests, prefetches and link-preview bots (matched by user agent, which is not stored)
  - The Variants list shows each one's page views, CV PDF downloads and last Visit; the Variant's page also lists its latest Visits. They are kept until the Variant is deleted
- **From a Draft** (0.7.0, #107): the Admin area adds a Variant from a Draft pasted into "From a draft" on the Variants list (`VariantDraft`). An import always creates a new Variant; an existing Variant is edited by hand. The link works at once, as for a hand-made Variant
  - **The Draft format**: one JSON object. Every key is optional except `company`:
    ```json
    {
      "company": "Acme Corp",
      "job_title": "Senior Ruby on Rails Engineer",
      "default_locale": "en",
      "summary_en": "…", "summary_pl": "…",
      "why_en": "…", "why_pl": "…",
      "choices": {
        "Experience": { "AirHelp": "highlight" },
        "Skill": { "Ruby on Rails": "highlight", "PHP": "hide" },
        "Project": { "shipIT": "hide" }
      }
    }
    ```
  - `default_locale` is `en` or `pl`, and `en` when left out. The contact overrides (email, phone) aren't part of a Draft
  - Items are named, not numbered: an Experience by its `company`, a Skill by its `name_en`, a Project by its `name_en`. Names are matched after collapsing spaces (as the page shows them) and ignoring case. A name shared by several rows (the same Skill in two groups, two stints at one company) applies the choice to every row with that name
  - Choice values are `highlight` or `hide`; items the Draft doesn't name stay shown
  - The limits are the Variant's own validations: summary 1,000 characters, Why note 500, job title 150, and a company that already has a Variant, compared ignoring case, is refused with "Company has already been taken". The pasted text may be at most 20,000 characters
  - **Errors**: the Draft is checked in order, its types first, then its names, then the Variant, and nothing is saved unless all pass. Each of these is an error that names the offending key, name or value:
    - text that isn't valid JSON, with a fixed message ("The draft isn't valid JSON"), never the parser's own. A key repeated inside one object counts as invalid JSON: the `json` gem (3.x) refuses it
    - a value that isn't a JSON object
    - a value of the wrong type: a string key (`company`, `job_title`, `default_locale`, the summaries and Why notes) that isn't a string, `null` included; `choices` or a type under it that isn't an object; a choice that isn't a string
    - an unknown top-level key
    - an item type other than `Experience`, `Skill` or `Project` (`VariantChoice::ITEM_TYPES`; JSON keys are never turned into class names)
    - an unknown item name
    - two names in one type that match the same item, such as `"PHP"` and `"php "`
    - a choice value other than `highlight` or `hide`
  - Nothing in a Draft is dropped silently
- **Drafting** (ADR 0011): the Owner runs `/draft-variant` with a job posting in Claude Code. The skill (`.claude/skills/draft-variant/SKILL.md`) reads the posting and the live Base CV, lists which requirements the CV covers, partly covers or misses, and writes a Draft in the Draft format of this section, which it prints and copies to the clipboard. It only selects what the Base CV has and never invents facts. Neither the posting nor the analysis is stored. The Owner pastes the Draft at `/admin/variants` and reviews the new Variant before sending its link

## Public pages

- `/` serves English and `/pl` serves Polish; `/en` redirects (301) to `/`. There is no automatic redirect by browser language. A plain-link language switch and `<link hreflang>` tags (`en` → `/`, `pl` → `/pl`, `x-default` → `/`) connect them.
- A Variant opens in its default locale
- Interface strings live in `config/locales/{en,pl}.yml`
- The Base CV is public and indexed, with a proper `<title>` and meta description per language, Open Graph tags, and JSON-LD `ProfilePage` markup with the owner as `Person`
- The CV's structure, the page layout and the PDF rules are in `docs/cv-format.md`. Section order: Profile header, Summary, Skills, Experience, Education, Languages, Projects
- The photo appears in the page header, the Open Graph image and the JSON-LD, never in the CV PDF
- The **CV PDF** is pre-rendered by headless Chrome from the page and its print stylesheet (ADR 0006), one per language, behind a "Download PDF" link. It is re-rendered on the server (ADR 0010):
  - `CvPdfJob` renders both into `storage/cv/` on the app's volume. It starts the app on a local port and drives `chromium-headless-shell`, installed in the production image, with Ferrum, always with `--no-sandbox`; it only ever loads the app's own pages. The files are written to a temporary directory and renamed into place, so a download never gets a half-written file. During a deploy, a render that finishes after a newer release has rendered throws its files away
  - Every new Revision (a save that changes the CV, or a restore) calls `CvPdf.refresh_later`; the first Revision, recorded by the import on boot, doesn't, since the boot render covers it. One render runs at a time, and a waiting job skips if a successful render started after it was enqueued, so quick saves collapse into one or two renders
  - On boot, the entrypoint's `cv:pdf:refresh` renders synchronously unless the stored files come from the same release (`KAMAL_VERSION`) and no render failed since; a failure goes to Sentry and the app boots anyway. Kamal gives a new container 60 seconds (`deploy_timeout`) to pass its health check, for this render
  - A failed render keeps the previous files, goes to Sentry after the last of 4 attempts, and shows on the Admin area's Profile page with the CV PDF's state ("Up to date", "Rendering…" or "Failed"). A render or a requested render that hasn't finished within 15 minutes (the process was killed, or the job was lost) counts as failed, and the next render removes its temporary directory once no page has been written to it for 15 minutes
  - The files aren't backed up: a render can always recreate them. Until a language's PDF exists, the CV page shows no download button for it and its URL answers 404; locally, run `bin/rails cv:pdf` first
  - `/cv.pdf` and `/pl/cv.pdf`, sent with a `<First>-<Last>-CV[-PL].pdf` file name and `X-Robots-Tag: noindex`, so search results point to the page, and cached for 5 minutes. The CV page links them as `/cv.pdf?r=<digest>`, so a new render gets a URL no cache holds
  - A4, at most 2 pages, with the most important content on page 1; one column; name and contact details in the body, not in page headers or footers
  - The Polish CV PDF ends with a short consent clause for processing personal data in the current recruitment (RODO)
  - Live Widgets are left out
  - A Variant gets its own CV PDF with its changes
- Contact is by links only: email as a lightly obfuscated `mailto:` (assembled by a Stimulus controller, so the CV PDF still contains the plain address), LinkedIn and GitHub. There is no contact form and no phone number; a Variant may add one through its contact overrides.

## Live widgets

- **Current Focus line:** "Currently working on: … ETA: 14 days, 6 hours". A Stimulus controller updates the countdown live, to the hour or the minute. At zero it shows "shipping any moment now".
- **GitHub activity:**
  - A Solid Queue recurring job (`config/recurring.yml`) runs every 6 hours
  - It calls the GitHub API with a read-only token and writes the latest 3–5 public events or recently pushed repos to Solid Cache
  - Pages read only from the cache, so if GitHub is down the last good data is shown

## Admin area

- Two locks, both needed (ADR 0008):
  - **Cloudflare Access** in front of `shchetkov.dev/admin` and everything under it: a one-time code sent to the Owner's email, asked once every 24 hours. It stands in for a second factor. The server is reachable only through the tunnel (ADR 0005), so nothing gets around it
  - **The app's own login**, from the Rails 8 `bin/rails generate authentication` generator, under `/admin` (the form is at `/admin/session/new`)
- Fail-closed: the generator's `Authentication` concern sits in `ApplicationController`, so every page needs a signed-in Owner unless its controller calls `allow_unauthenticated_access`. The public pages (`CvController`, `CvPdfsController`, `SitemapsController`) do; a new public page that forgets it shows the login redirect, and a new admin page can never be public by mistake
- One account, the Owner's (model `User`), created from the console; its password is at least 15 characters. There is no sign-up route, and the code doesn't block a second account: accounts are only ever made from the console
- Login is rate-limited to 10 attempts per 3 minutes per IP (`request.remote_ip`); past it, even the right password gets "Try again later." With Access in front, this only matters if Access fails
- Sessions are stored in the database and identified by a signed HttpOnly cookie (`session_id`, SameSite=Lax), so they can be revoked; no JWT, which suits API clients rather than a server-rendered admin on its own domain. A session lasts until sign-out. The cookie's path is `/`, so the public pages will be able to recognise the Owner and leave their visits out of Variant stats
- No password-reset emails: the app sends no mail, and the Owner's password is reset from the console (`docs/workflow.md`)
- Its own plain layout (`layouts/admin`): the CV's colours and fonts, dark, English only, no sidebar, `noindex`, no inline scripts
- When Access's 24 hours run out with an admin page open, Turbo can't follow the redirect to Cloudflare's login (another domain) and a form or Turbo Frame would seem to do nothing. A Stimulus controller in the admin layout (`fetch-error-reload`) reloads the page on `turbo:fetch-request-error`, which passes through Cloudflare's code page and back. Unsaved form input is lost
- Hand-built with Turbo Frames, Turbo Streams and Stimulus; no admin gem
- Drag-to-reorder for ordered lists
- EN and PL fields side by side in forms

## Deferred (not in version 1)

- Blog: a `Post` model with a Markdown body in EN and PL
- Services board, once the first microservice ships: a `Service` model (name, URL, description in EN and PL, health URL) shown on its own page, separate from the CV. A Service is not a Project; it appears on the CV only if it is also written up as a Project.
- TOTP two-factor authentication in the app; Cloudflare Access stands in for it for now (ADR 0008)

## Microservices: hub architecture (see ADR 0001)

- Each service has its own repo and its own Kamal deploy to the **same VPS**
- Each service is one more public hostname on the same Cloudflare Tunnel, pointing at kamal-proxy, which routes requests to `<service>.shchetkov.dev` by hostname (ADR 0005)
- Services may use any language or stack; TypeScript is planned first
- The CV app only links to services and, later, shows their health on the services board; it doesn't host or embed them

## Build order

`rails new`, the switch to RSpec and CI are done. Agreed on 2026-12-05 and revised the same day, so the live domain shows a CV soon:

1. **Walking skeleton** (done, release 0.1.0): the first Kamal deploy, serving a "coming soon" page at `/` through the Cloudflare Tunnel, with no web ports open on the server
2. **Deploy workflow** (done, issue #10), so every later step ships as a release
3. **Release 0.2.0: the Base CV goes live** (issue #34): the CV page in EN and PL, with content from the YAML file, SEO tags and the print stylesheet; it replaces "coming soon". It ships on its own because it is what visitors see; the rest of the original 0.2.0 plan moved to 0.3.0 (issue #38)
4. **Release 0.3.0**:
   - a private staging site that deploys any branch (#37)
   - Sentry (#33)
   - the pre-rendered CV PDF as a download (#35)
   - the README brought up to date (#48)
5. **Release 0.4.0: ready for real content**:
   - hardening: only the frameworks the app uses, a Content Security Policy and stricter headers (#57)
   - admin login with the Rails 8 generator, behind Cloudflare Access (#58)
   - Litestream to R2, before any content is entered in production (#59)
6. **Release 0.5.0: the Base CV is edited in the Admin area.** One issue per section, in this order: Profile, Experience, Skills, Education, Languages, Projects. Each adds its models, its admin page and its part of the import from the YAML file; the last one moves the file to `db/seeds/cv.yml`, the seed for empty databases. Then Revisions, snapshots of the whole Base CV that the Owner can restore (ADR 0009), and the CV PDF re-rendered on the server when content changes (ADR 0010)
7. **Release 0.6.0: Variants** (#92 the Variant and its link, then in parallel #93 Highlight and Hide, #94 each Variant's CV PDF, #95 Visits), and error pages in the site's own style (#61)
8. Current Focus line with the countdown
9. GitHub widget (recurring job and cache)
10. Active Storage on R2 (the photo moves there with Profile) and uptime monitoring
