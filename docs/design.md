# CV app: design

This design came out of a structured design interview. Two decisions from it are recorded as ADRs in `docs/adr/`, and the domain terms are defined in `docs/GLOSSARY.md`. It is the input for the spec and the implementation tickets.

## Purpose

A personal website that works as a business card. It shows a live CV, has a Variant for each company the owner applies to, and will get a small blog later. It must be able to grow into a hub for microservices built later.

- **Audience:** recruiters and hiring managers first, fellow developers second.
- **Budget:** at most $100 a year in total.
- **Learning goals:** Rails 7 and 8 features now; TypeScript later, in a separate microservice.

## Stack

- Rails 8, Hotwire (Turbo and Stimulus), importmap, Propshaft
- Plain modern CSS (nesting, custom properties, container queries); no Tailwind, no Node build
- SQLite in production, with Solid Queue and Solid Cache
- Tests: RSpec (rspec-rails), factory_bot_rails and Capybara system specs. System specs use rack_test by default and headless Chrome only for JavaScript features such as the countdown and drag-to-reorder. Minitest is removed. VCR or WebMock is added when the GitHub job spec needs it; shoulda-matchers is added only when a spec needs it.

## Hosting and operations

- **One small VPS** (2 vCPU, 4 GB RAM, 80 GB disk, about €60 a year) in the EU, deployed with Kamal 2
  - Chosen on price and availability: the usual budget providers had their cheapest plans sold out or unorderable, and the next tier up was far over budget
  - Kamal and Litestream make the server disposable, so moving to another host is cheap: change the host in `deploy.yml`, run `litestream restore` and `kamal setup`, then update DNS
- Domain: **shchetkov.dev**, with DNS on Cloudflare's free plan
- TLS: the Cloudflare proxy is on, with SSL mode **Full (strict)**
  - kamal-proxy serves a wildcard **Cloudflare Origin Certificate** through Kamal's custom-certificate setting instead of Let's Encrypt, and future services reuse it
  - The certificate files are read from outside the repo
  - Rails sets `config.assume_ssl = true` and `config.force_ssl = true`
  - `.dev` is HSTS-preloaded, so HTTPS is mandatory everywhere
- The origin accepts HTTP(S) only from Cloudflare's IP ranges. Because Docker bypasses ufw for published ports, this is enforced in the `DOCKER-USER` iptables chain.
- Litestream replicates the SQLite database continuously to Cloudflare R2 (free tier). It runs as a Kamal accessory.
- Active Storage stores images (photo, project screenshots) directly in R2; libvips makes the image variants
- The admin area can export everything as one YAML file, as a backup a person can read
- A free external uptime check on `/up` sends an email on failure
- GitHub Actions runs the `ci.yml` that Rails 8 generates (Brakeman, RuboCop, `bundle exec rspec`)
- Deploys are manual (`kamal deploy`) at first; automatic deploys when `main` is green come later
- Secrets live in Rails credentials and are pulled into `.kamal/secrets` from the environment or a password manager, never stored in git

## Content model

All content is edited in the admin area and stored in the database, so updates go live without a deploy.

- Models: `Profile` (name, headline, summary and Availability, an "open to work" flag), `Experience`, `Education`, `Skill`, `Project`, `Link`, `CurrentFocus`
- Each list model has an explicit ordering; description fields hold Markdown
- Translations (see ADR 0002): explicit `*_en` and `*_pl` columns, read through a small hand-written concern, so `record.title` returns the current locale's value. A missing PL value falls back to EN.
- `CurrentFocus`: text in EN and PL and an `eta_at` timestamp

## Per-company variants

- A `Variant` has:
  - a company name and a token
  - a default locale
  - a summary override, in EN and PL
  - an optional "Why <company>" note, in EN and PL
  - optional contact overrides (email or phone)
- It links to the experiences, skills and projects it highlights or hides
  - Everything not hidden is shown, including items added to the Base CV later
  - Highlighted items move to the top of their section, in the Variant's own order, with a light visual mark; the rest keep the Base CV order
- The Base CV remains the single source of truth; a Variant stores only what differs
- URL: `?for=acme-k7f3q9`. The token is readable but unguessable: the company name followed by a value from `has_secure_token`. It can be regenerated from the admin area.
- An unknown or invalid token quietly shows the Base CV, with no error
- Variant pages are marked `noindex`
- The admin area has "preview as this company", on screen and in print
- Visits are tracked per Variant: time, locale, and whether the print view was used
  - No IP addresses or cookies are stored, so no consent banner is needed
  - Visits by the logged-in admin are not counted
  - The numbers appear on each Variant's admin page

## Public pages

- `/` and `/en` serve English; `/pl` serves Polish. There is a language switch and `<link hreflang>` tags.
- A Variant opens in its default locale
- Interface strings live in `config/locales/{en,pl}.yml`
- The Base CV is public and indexed, with a proper `<title>`, Open Graph tags and JSON-LD `Person` markup
- Print CSS gives a clean one-page PDF through the browser's "Save as PDF", plus a "Download PDF" link
  - Live Widgets are hidden in print
  - A Variant prints with its own changes
- Contact is by links only: email as a lightly obfuscated `mailto:`, LinkedIn and GitHub. There is no contact form.

## Live widgets

- **Current Focus line:** "Currently working on: … ETA: 14 days, 6 hours". A Stimulus controller updates the countdown live, to the hour or the minute. At zero it shows "shipping any moment now".
- **GitHub activity:**
  - A Solid Queue recurring job (`config/recurring.yml`) runs every 6 hours
  - It calls the GitHub API with a read-only token and writes the latest 3–5 public events or recently pushed repos to Solid Cache
  - Pages read only from the cache, so if GitHub is down the last good data is shown

## Admin area

- Built with the Rails 8 `bin/rails generate authentication` generator, under `/admin`
- A single user, created from the console or seeds; there is no sign-up route, and login has a `rate_limit`
- Hand-built with Turbo Frames, Turbo Streams and Stimulus; no admin gem
- Drag-to-reorder for ordered lists
- EN and PL fields side by side in forms

## Deferred (not in version 1)

- Blog: a `Post` model with a Markdown body in EN and PL
- Services board, once the first microservice ships: a `Service` model (name, URL, description in EN and PL, health URL) shown on its own page, separate from the CV. A Service is not a Project; it appears on the CV only if it is also written up as a Project.
- TOTP two-factor authentication for the admin area

## Microservices: hub architecture (see ADR 0001)

- Each service has its own repo and its own Kamal deploy to the **same VPS**
- kamal-proxy routes requests to `<service>.shchetkov.dev` by hostname
- Services may use any language or stack; TypeScript is planned first
- The CV app only links to services and, later, shows their health on the services board; it doesn't host or embed them

## Build order

1. Run `rails new`, switch to RSpec, and do the first Kamal deploy with the domain and TLS
2. Content models and the translation concern
3. Admin authentication and the admin screens, with drag-to-reorder
4. Public CV pages, locales, SEO tags and print CSS
5. Variants: model, token URL, merge logic, preview and visit stats
6. Current Focus line with the countdown
7. GitHub widget (recurring job and cache)
8. Litestream, R2 storage and uptime monitoring
