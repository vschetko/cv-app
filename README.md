# cv-app

A personal website that works as a business card: a live CV in English and Polish, with a tailored **Variant** for each company I apply to, reached through a private link. It is built to grow into a hub for small services deployed beside it.

Live at **[shchetkov.dev](https://shchetkov.dev)** (work in progress).

## Design and decisions

Read these first: they explain what is being built and why.

- [`docs/design.md`](docs/design.md): purpose, stack, hosting, content model, Variants, public pages, admin area and build order
- [`docs/GLOSSARY.md`](docs/GLOSSARY.md): the domain language (Base CV, Variant, Highlight, Hide, Live Widget, …)
- [`docs/adr/`](docs/adr/): architecture decision records
  - [0001](docs/adr/0001-microservice-hub-on-one-vps.md): microservices live beside the CV app on one VPS, not inside it
  - [0002](docs/adr/0002-translations-as-explicit-columns.md): translations are explicit `_en` and `_pl` columns
  - [0003](docs/adr/0003-releases-move-a-protected-production-branch.md): releases move a protected `production` branch through the Deploy workflow
- [`CHANGELOG.md`](CHANGELOG.md): what changed, release by release

## How it is built

The work is AI-assisted with [Claude Code](https://claude.com/claude-code). The design was settled in a structured design interview, then recorded as the design doc, the glossary and the ADRs above. Implementation is tracked as GitHub Issues.

- [`docs/workflow.md`](docs/workflow.md): branches, pull requests, required checks, changelog, releases, deploy and rollback
- [`CLAUDE.md`](CLAUDE.md) and [`docs/agents/`](docs/agents/): the conventions the agent follows (workflow, issue tracker, triage labels, how to use the domain docs)

## Stack

- Ruby 3.4, Rails 8.1, Hotwire (Turbo, Stimulus), importmap, Propshaft
- Plain modern CSS; no Node build
- SQLite with Solid Queue, Solid Cache and Solid Cable; Litestream backups to Cloudflare R2
- Deployed with Kamal 2 to a single VPS behind Cloudflare

## Running locally

Requirements: Ruby 3.4.13 (see `.ruby-version`), SQLite 3.

```sh
bin/setup       # install gems, prepare the database, start the server
bin/dev         # start the server later
```

Tests and checks:

```sh
bundle exec rspec   # specs (system specs tagged js: true run in headless Chrome)
bin/rubocop         # style
bin/brakeman        # security scan
bin/ci              # everything CI runs, locally
bin/rails cv:pdf    # render the CV PDFs into generated/cv (needs Chrome; set BROWSER_PATH if it isn't found)
```

## Deployment

```sh
cp .env.example .env   # once: fill in DEPLOY_HOST (git-ignored)
bin/kamal deploy
```

Secrets are pulled from the environment or a password manager through `.kamal/secrets`; none are stored in git.

## License

The code is [MIT](LICENSE). The CV content is not covered: it lives in the database, not in this repository.
