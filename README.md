# cv-app

A personal website that works as a business card: a live CV in English and Polish. The goal is for it to grow into two more things: a tailored **Variant** of the CV for each company I apply to, reached through a private link, and a hub for small services that will be deployed beside it.

Live at **[shchetkov.dev](https://shchetkov.dev)** (work in progress).

## What the site does today

- The CV page in English (`/`) and Polish (`/pl`), with a print stylesheet for a clean A4 copy
- A CV PDF download in both languages (`/cv.pdf` and `/pl/cv.pdf`)
- A light and a dark theme

Variants and the services are not built yet. The Owner edits the whole Base CV in the Admin area and can restore any earlier Revision; [`docs/design.md`](docs/design.md) has the build order.

## Design and decisions

Read these first: they explain what is being built and why.

- [`docs/design.md`](docs/design.md): purpose, stack, hosting, content model, Variants, public pages, admin area and build order
- [`docs/GLOSSARY.md`](docs/GLOSSARY.md): the domain language (Base CV, Variant, Highlight, Hide, Live Widget, …)
- [`docs/cv-format.md`](docs/cv-format.md): how the CV is structured and how it looks on the web and in the PDF, with sources
- [`docs/adr/`](docs/adr/): architecture decision records
  - [0001](docs/adr/0001-microservice-hub-on-one-vps.md): microservices live beside the CV app on one VPS, not inside it
  - [0002](docs/adr/0002-translations-as-explicit-columns.md): translations are explicit `_en` and `_pl` columns
  - [0003](docs/adr/0003-releases-move-a-protected-production-branch.md): releases move a protected `production` branch through the Deploy workflow
  - [0004](docs/adr/0004-sqlite-in-production.md): SQLite is the production database
  - [0005](docs/adr/0005-web-traffic-only-through-a-cloudflare-tunnel.md): web traffic reaches the server only through a Cloudflare Tunnel
  - [0006](docs/adr/0006-cv-pdf-is-pre-rendered.md): the CV PDF is pre-rendered, not made on request or by the visitor's browser
  - [0007](docs/adr/0007-staging-is-a-kamal-destination-on-the-production-server.md): staging is a Kamal destination on the production server
  - [0008](docs/adr/0008-admin-area-behind-cloudflare-access.md): the Admin area is behind Cloudflare Access as well as its own login
  - [0010](docs/adr/0010-cv-pdf-is-re-rendered-on-the-server.md): the CV PDF is re-rendered on the server by a job
- [`CHANGELOG.md`](CHANGELOG.md): what changed, release by release

## How it is built

The work is AI-assisted with [Claude Code](https://claude.com/claude-code). The design was settled in a structured design interview, then recorded as the design doc, the glossary and the ADRs above. Implementation is tracked as GitHub Issues.

- [`docs/workflow.md`](docs/workflow.md): branches, pull requests, required checks, changelog, releases, deploy, staging, rollback, backups and restore
- [`CLAUDE.md`](CLAUDE.md) and [`docs/agents/`](docs/agents/): the conventions the agent follows (workflow, issue tracker, triage labels, how to use the domain docs)

## Stack

- Ruby 3.4, Rails 8.1, Hotwire (Turbo, Stimulus), importmap, Propshaft
- Plain modern CSS; no Node build
- SQLite with Solid Queue and Solid Cache ([ADR 0004](docs/adr/0004-sqlite-in-production.md)); Litestream backs the database up continuously to Cloudflare R2
- The CV PDF is pre-rendered ([ADR 0006](docs/adr/0006-cv-pdf-is-pre-rendered.md)) by headless Chrome through Ferrum, on the server by a job after each change to the CV and on boot of a new release ([ADR 0010](docs/adr/0010-cv-pdf-is-re-rendered-on-the-server.md))
- Server errors are reported to Sentry; the server side only, with no JavaScript SDK
- Deployed with Kamal 2 to a single VPS; visitors reach it only through a Cloudflare Tunnel ([ADR 0005](docs/adr/0005-web-traffic-only-through-a-cloudflare-tunnel.md))

## Running locally

Requirements: Ruby 3.4.13 (see `.ruby-version`), SQLite 3, and Chrome for the browser and PDF specs and for `bin/rails cv:pdf`.

```sh
bin/setup       # install gems, prepare the database, start the server
bin/dev         # start the server later
```

Tests and checks:

```sh
bundle exec rspec   # specs
bin/rubocop         # style
bin/brakeman        # security scan
bin/ci              # everything CI runs, locally
bin/rails cv:pdf    # render the CV PDFs into storage/cv
```

Two kinds of spec need Chrome:

- The browser specs (tagged `js: true`) run in headless Chrome through Selenium. Selenium finds Chrome by itself, or downloads one; set `SE_BROWSER_PATH` to use a particular executable.
- The PDF spec (`spec/pdf`) and `bin/rails cv:pdf` render with Ferrum. If Ferrum doesn't find Chrome, set `BROWSER_PATH` to its executable.

## Deployment

Production is deployed only through the **Deploy** workflow, which tags the version, moves the `production` branch and creates the GitHub Release ([ADR 0003](docs/adr/0003-releases-move-a-protected-production-branch.md)). A branch can be tried first on the private staging site through the **Deploy staging** workflow ([ADR 0007](docs/adr/0007-staging-is-a-kamal-destination-on-the-production-server.md)). [`docs/workflow.md`](docs/workflow.md) has the details.

`bin/kamal` commands run from the owner's machine, such as logs, the console or the emergency rollback, need the server's address:

```sh
cp .env.example .env   # once: fill in DEPLOY_HOST (git-ignored)
bin/kamal logs         # production; add -d staging for staging
```

Kamal reads its secrets through `.kamal/secrets` (`.kamal/secrets.staging` with `-d staging`), from the environment or local files, and the app's own secrets are in Rails credentials; none are stored in git in plain text.

## License

The code is [MIT](LICENSE). These files are not covered by it; they are © Valerii Shchetko, all rights reserved:

- the CV text in [`db/seeds/cv.yml`](db/seeds/cv.yml) and in the database it is imported into, and the CV PDFs made from it
- the photo [`app/assets/images/profile.jpg`](app/assets/images/profile.jpg) and the social image [`app/assets/images/og-image.jpg`](app/assets/images/og-image.jpg)
- the "VS" icons [`public/icon.svg`](public/icon.svg), [`public/icon.png`](public/icon.png) and [`public/apple-touch-icon.png`](public/apple-touch-icon.png)

Third-party assets keep their own licences:

- Bootstrap Icons: MIT, [`app/views/cv/icons/LICENSE-bootstrap-icons.txt`](app/views/cv/icons/LICENSE-bootstrap-icons.txt)
- Inter: SIL Open Font License 1.1, [`app/assets/fonts/Inter-OFL.txt`](app/assets/fonts/Inter-OFL.txt)
- Geist and Geist Mono: SIL Open Font License 1.1, [`app/assets/fonts/OFL.txt`](app/assets/fonts/OFL.txt)
