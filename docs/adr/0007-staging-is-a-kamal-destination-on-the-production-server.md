# Staging is a Kamal destination on the production server

Staging, the private copy of the site at `staging.shchetkov.dev`, is a second Kamal destination (`config/deploy.staging.yml`, `-d staging`) on the same VPS, behind the same kamal-proxy and Cloudflare Tunnel as production. It runs `RAILS_ENV=production`, so it runs the same code paths; only `APP_HOST` and `SENTRY_ENVIRONMENT` differ. `config/deploy.yml` stays production with no destination. Staging is its own Kamal service, `cv_app_staging`, with its own image and volume and a 512 MB memory cap. Cloudflare Access (one-time PIN to the owner's email) keeps it private, and every response carries `X-Robots-Tag: noindex` in case Access is ever misconfigured. A hand-started `Deploy staging` workflow, run from `main`, deploys any branch that passed CI. There is one staging slot.

## Considered Options

- **A second VPS:** full isolation, but it doubles the cost, and the server is far from full (about 3 GB of 4 GB was free).
- **A separate `staging` Rails environment:** clearer in logs, but staging would run code paths production doesn't, which is what staging is meant to catch.
- **Production as a destination too** (`deploy.production.yml` with `require_destination: true`): it would keep the `cloudflared` accessory out of staging's config entirely, but it renames the live containers and kamal-proxy service, which needs a manual fix on the server, and it breaks rolling back to v0.1.0–v0.2.1, whose configs have no destination.
- **Sharing production's service name:** simpler config, but Kamal's post-deploy prune deletes every image of the service that no container uses, while its deploy lock is per destination. A staging deploy finishing during a production deploy could delete production's freshly pulled image before it starts, and staging deploys would use up the 5 old containers Kamal keeps for production.
- **A preview site per branch:** more than one owner needs, and each needs memory on a server with no swap.

## Consequences

- Staging's secrets (the root SSH key and the master key) open the production server too. Limiting the `staging` Environment to `main` keeps the setup tidy but is not a security boundary.
- `cloudflared` is inherited from `deploy.yml` but never started for staging: `kamal deploy` never boots accessories, and `.kamal/secrets.staging` has no `TUNNEL_TOKEN`. `kamal setup -d staging` must never be run.
- kamal-proxy is shared, so `kamal proxy` commands with `-d staging` act on production's proxy too.
- Staging pulls images through its own local registry port (`localhost:5556`): Kamal tunnels the port to the server for each pull, and two deploys on the same port at the same time would fail.
- A runaway staging container is stopped by its own memory limit before the kernel has to kill a process, which could be production's.
- The workflow runs from `main`, so branches created before staging existed can't be deployed until they are rebased.
- A branch needs a pull request (a draft is fine) to be deployed, because CI only runs on pull requests and `main`.
- Staging's database starts empty and can be thrown away. Migrations from an unmerged branch stay on it until it is reset; a way to reset it comes with the first migration.
- Specs check that the two Kamal configs stay apart (`spec/config/kamal_spec.rb`) and what the production config does for each host (`spec/config/production_config_spec.rb`).
