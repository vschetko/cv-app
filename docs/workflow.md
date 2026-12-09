# Development workflow

How changes get from an issue to production. The reasoning for the release model is in [ADR 0003](adr/0003-releases-move-a-protected-production-branch.md).

```
feature PR ──Deploy staging (optional)──▶ staging.shchetkov.dev  (private, one slot)
     │
     └──squash──▶ main  (protected, CI required, release candidate)
                         │
                 Deploy workflow (started by hand)
                         │  on success: tag vX.Y.Z, GitHub Release
                         ▼
                     production  (what is live; only the Deploy workflow moves it)
```

## Issues and branches

- Work starts from a GitHub issue.
- One short-lived branch per issue, off `main`, named `<issue#>-<slug>`, for example `12-variant-visit-tracking`.
- Merged into `main` by pull request with **squash merging only**; the branch is deleted automatically after merging.

## Pull requests

- **Title:** a plain imperative sentence, such as "Add Variant visit tracking". It becomes the squash commit title.
- **Description:** why the change is made, ending with `Closes #n`.
- **Definition of done** (also the checklist in the pull request template):
  1. The required checks pass.
  2. Specs cover new or changed behaviour.
  3. A changelog line is added under `Unreleased`, or none is needed (refactor, dependencies, CI, docs).
  4. [`docs/GLOSSARY.md`](GLOSSARY.md) or an ADR is updated if a domain term or a lasting decision changed.
  5. The description links the issue with `Closes #n`.

## Rules on `main`

A GitHub ruleset enforces:

- changes only through a pull request, with 0 required approvals (GitHub does not let you approve your own pull request);
- the required checks must pass;
- linear history, no force-pushes, no deleting the branch;
- no bypass for anyone, admins included.

## CI checks

| Check | What it runs | Required? |
|---|---|---|
| `test` | RSpec, including system specs | yes |
| `lint` | RuboCop | yes |
| `brakeman` | Brakeman static analysis, including known CVEs in the Ruby and Rails versions | yes |
| `bundler_audit` | gems against published advisories | no |
| `scan_js` | importmap audit | no |

Required checks fail because of the pull request's own code, or because of a critical CVE in Ruby or Rails, which should stop merges until it is upgraded. The optional checks can turn red on any pull request when a new advisory is published; Dependabot security updates fix those.

A newer push to the same branch cancels the CI run in progress, and every job has a 10-minute limit.

## Dependencies

Dependabot checks gems and GitHub Actions weekly. Minor and patch updates are grouped into one pull request per ecosystem; each major version update gets its own pull request. Dependabot pull requests follow the same rules as any other. To bring one up to date with `main`, comment `@dependabot rebase` rather than pushing to its branch.

## Changelog

[`CHANGELOG.md`](../CHANGELOG.md) follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). It records what a visitor or the Owner would notice, plus notable operations changes such as backups or deploy changes. Dependency updates, refactors, CI and docs-only changes get no entry. Each pull request adds its line under `## [Unreleased]`.

## Releases

Every deploy is a release.

1. Open a release pull request: branch `release-X.Y.Z`, title `Release X.Y.Z`. It renames `## [Unreleased]` to `## [X.Y.Z] - YYYY-MM-DD`, adds a new empty `Unreleased` section above it, and repeats that version's changelog section in its description.
2. Merge it once CI passes.
3. Run the Deploy workflow.

Versions are `0.MINOR.PATCH`: raise MINOR when the release adds or changes something, PATCH when it only fixes. `1.0.0` comes when version 1 of the [design](design.md) is complete.

## Deploy

The Deploy workflow ([`.github/workflows/deploy.yml`](../.github/workflows/deploy.yml)) is started by hand (`workflow_dispatch`). Runs queue: only one runs at a time, and a run in progress is never cancelled. GitHub keeps only one waiting run, so a third click replaces the waiting one. With no input it deploys the latest commit on `main`, and only if:

1. the required checks passed on that commit (it waits up to 10 minutes for them to finish). If CI on that commit was cancelled because a newer commit landed on `main`, the run is refused; start a new one, which deploys the newer commit;
2. the top version in `CHANGELOG.md` has no tag yet (a failed earlier attempt at the same version is allowed);
3. `Unreleased` is empty, so nothing merged after the release pull request ships under the wrong version.

It runs `kamal deploy --version vX.Y.Z`, so the image and Sentry's release carry the version. Only if that succeeds does it tag the commit `vX.Y.Z` and move `production` forward to it (fast-forward only) in one atomic push, then create a GitHub Release with that version's changelog section as notes. The first successful run creates `production`. So `git log production..main` always shows what the next deploy would ship. If only the Release step fails, create the Release by hand from the tag.

Secrets come from a GitHub Environment named `production`, which only accepts runs started from `main`, so an old copy of the workflow stored in a tag can never deploy. It has no approval gate.

| Name | Kind | What it is |
|---|---|---|
| `DEPLOY_HOST` | secret | The server's address |
| `RAILS_MASTER_KEY` | secret | `config/master.key` |
| `TUNNEL_TOKEN` | secret | The Cloudflare Tunnel token ([ADR 0005](adr/0005-web-traffic-only-through-a-cloudflare-tunnel.md)) |
| `LITESTREAM_R2_ENDPOINT` | secret | `https://<account ID>.eu.r2.cloudflarestorage.com`, the EU endpoint of the `cv-app-backups` bucket |
| `LITESTREAM_ACCESS_KEY_ID`, `LITESTREAM_SECRET_ACCESS_KEY` | secret | The R2 token with Read & Write on `cv-app-backups` only, for the Litestream accessory |
| `LITESTREAM_HEARTBEAT_URL` | secret | The Sentry Cron monitor's check-in URL |
| `SSH_PRIVATE_KEY` | secret | The workflow's own server key; its public half is in `root`'s `authorized_keys` on the server |
| `DEPLOY_KEY` | secret | The private half of the repository's only write deploy key, which pushes tags and `production` |
| `SSH_KNOWN_HOSTS` | variable | The server's host key line; a host key that doesn't match it fails the deploy |

`SSH_PRIVATE_KEY` and `DEPLOY_KEY` are two separate, newly generated key pairs, used only by the workflow; no personal key is stored on GitHub. The workflow uses no third-party actions, and pins `actions/checkout` and `ruby/setup-ruby` to full commit SHAs.

ufw allows at most 6 new SSH connections in 30 seconds from one address. If a deploy fails with "connection refused" on port 22, raise the limit or find out why Kamal opens so many connections.

## Rollback

- **Normal:** run Deploy from `main` with `ref` set to an earlier version tag. It rebuilds and deploys that tag, moves `production` back to it (the only force push, with `--force-with-lease`) and creates no new tag. The next run with no input is refused while the top changelog version is tagged, so the fix goes forward through `main` as a new patch release.
- **Emergency, when GitHub is unavailable:** `bin/kamal rollback <commit>` from the owner's machine. Kamal names versions by full commit SHA, not by tag (`git rev-parse vX.Y.Z^{commit}`), and keeps the last 5 on the server by default. `production` then still points at the newer version: run Deploy with `ref` set to the version rolled back to (it redeploys that version and moves `production` back), or ship the fix as a new release, which moves `production` forward.

A rollback runs the tag's own `config/deploy.yml` and `.kamal/secrets`. Once new secrets or accessories are added, the Environment must still provide everything older versions expect.

A failed Kamal health check already keeps the previous version running, and `production` does not move.

## Staging

Staging ([ADR 0007](adr/0007-staging-is-a-kamal-destination-on-the-production-server.md)) is a private copy of the site at <https://staging.shchetkov.dev>, on the same server as production. Use it to click through a change on the real infrastructure before it is merged and released:

1. Open a pull request for the branch (a draft is fine): CI only runs on pull requests and `main`, and staging only takes a commit that passed it. Pull request CI tests the branch merged with `main`, while staging deploys the branch itself, so rebase a branch that is far behind. A pull request with merge conflicts gets no CI, and the run is refused after waiting 10 minutes.
2. Run the **Deploy staging** workflow ([`.github/workflows/deploy-staging.yml`](../.github/workflows/deploy-staging.yml)) from `main`, with the branch name as its input. It deploys the branch's latest commit once `test`, `lint` and `brakeman` passed on it, and never tags, releases or moves `production`.
3. Open the site and log in through Cloudflare Access with the one-time PIN sent to the Owner's email. Every staging response carries `X-Robots-Tag: noindex`.
4. Merge the pull request, then release as usual.

There is one staging slot: each run replaces whatever branch was there. Runs queue in their own concurrency group, apart from Deploy, and GitHub keeps only one waiting run, so a third click replaces the waiting one. A staging and a production deploy can run at the same time: staging pulls through its own registry port. Branches created before staging existed have no `config/deploy.staging.yml` and are refused: rebase them on `main`. Staging's database starts empty and can be thrown away; migrations from an unmerged branch stay on it until it is [reset](#resetting-staging).

Secrets come from a GitHub Environment named `staging`, which, like `production`, only accepts runs started from `main`. It has `DEPLOY_HOST`, `RAILS_MASTER_KEY`, `SSH_PRIVATE_KEY` and the `SSH_KNOWN_HOSTS` variable, with the same values as `production`, but no `TUNNEL_TOKEN`, no `LITESTREAM_*` secrets and no `DEPLOY_KEY`. Those secrets open the production server too, so the branch rule is a convenience, not a security boundary.

From the owner's machine, `bin/kamal <command> -d staging` works on staging (for example `bin/kamal logs -d staging`). Never run `bin/kamal setup -d staging`, and never `bin/kamal proxy …` (reboot, stop, boot) with `-d staging`: kamal-proxy is shared, so they act on production's proxy too.

### Resetting staging

To empty staging's database, for example after trying a branch with migrations that won't be merged:

```sh
bin/kamal app exec -d staging --interactive --reuse "bin/rails staging:reset"
```

It reloads the primary, queue and cache schemas, then asks for the Owner's email address and password, so staging is usable again in one command. It refuses to run unless `APP_HOST` is `staging.shchetkov.dev`, so a command that forgets `-d staging` can't wipe production. To copy production's data into staging instead, see [Backups and restore](#backups-and-restore).

## The Owner's account

The Admin area (`/admin`) has one account, the Owner's, made from the Rails console; there is no sign-up page and no password-reset email. Signing in takes two steps: Cloudflare Access's one-time code, sent to the Owner's email, then the app's own email and password ([ADR 0008](adr/0008-admin-area-behind-cloudflare-access.md)).

Create it once per site, after the release that adds the Admin area, from `bin/kamal console` (production) or `bin/kamal console -d staging`:

```ruby
User.create!(email_address: "…", password: IO.console.getpass("Password: "))
```

To reset the password, in the same console:

```ruby
User.sole.update!(password: IO.console.getpass("Password: "))
```

`getpass` keeps the password off the screen and out of the console history. The password must be at least 15 characters. Updating the password doesn't end existing sessions; to sign out everywhere, also run `User.sole.sessions.destroy_all`.

## Backups and restore

Litestream ([ADR 0004](adr/0004-sqlite-in-production.md)) runs as a Kamal accessory next to the app and copies every change to `storage/production.sqlite3` to the R2 bucket `cv-app-backups` within about a second. Its settings are in [`config/litestream.yml`](../config/litestream.yml). It keeps a snapshot a day for 7 days: recent hours can be restored to any moment, older history in coarser steps. The cache and queue databases are not backed up, so a restore loses only queued jobs, which can be run again. Staging never runs Litestream: `.kamal/secrets.staging` has none of its secrets.

`kamal deploy` never starts or restarts accessories:

- Start it once on a new server, or after it is added: `bin/kamal accessory boot litestream`.
- After changing its version or `config/litestream.yml`: `bin/kamal accessory reboot litestream`.
- A rollback to a version from before Litestream leaves the accessory running, which is harmless.

While the database syncs, Litestream sends a check-in to a Sentry Cron monitor every 5 minutes. The monitor alerts after 3 missed check-ins in a row, so a stopped accessory or failing uploads show up within about 15 minutes.

### Restoring

Every restore runs in a throwaway Litestream container on the server, as the app's user (`1000:1000`), with the **read-only** R2 token from 1Password, so a restore can never damage the backups. Open a shell on the server, read the token in without echoing it, and keep the shell open for the steps below:

```sh
bin/kamal server exec --interactive bash
read -rsp 'R2 endpoint: ' R2_ENDPOINT; echo
read -rsp 'Read-only key ID: ' LITESTREAM_ACCESS_KEY_ID; echo
read -rsp 'Read-only secret: ' LITESTREAM_SECRET_ACCESS_KEY; echo
export LITESTREAM_ACCESS_KEY_ID LITESTREAM_SECRET_ACCESS_KEY
```

The restore itself, into the volume `VOLUME`:

```sh
docker run --rm --user 1000:1000 --env LITESTREAM_ACCESS_KEY_ID --env LITESTREAM_SECRET_ACCESS_KEY \
  --volume VOLUME:/rails/storage litestream/litestream:0.5.19 \
  restore -o /rails/storage/production.sqlite3 -force \
  "s3://cv-app-backups/production.sqlite3?endpoint=$R2_ENDPOINT&region=auto"
```

Add `-timestamp 2026-12-08T14:00:00Z` (UTC) after `restore` to restore an earlier moment instead of the latest. `-force` replaces the database and its `-wal` and `-shm` files. Keep the image version the same as in `config/deploy.yml`.

**Copy production into staging.** This is also the drill: run it after changing anything about backups.

1. `bin/kamal app stop -d staging`
2. In the server shell, restore with `VOLUME` set to `cv_app_staging_storage`.
3. `bin/kamal app start -d staging`, then end the sessions copied from production, so no staging cookie can match one: `bin/kamal app exec -d staging --reuse "bin/rails runner 'Session.delete_all'"`.
4. Sign in to staging with production's account.

**Undo a bad edit in production.** The site is down for a few minutes.

1. Find the moment just before the edit, in UTC.
2. `bin/kamal app stop` and `bin/kamal accessory stop litestream`
3. In the server shell, restore with `VOLUME` set to `cv_app_storage` and `-timestamp`. Then clear Litestream's local state, so it starts again from the restored database:

   ```sh
   docker run --rm --user 1000:1000 --volume cv_app_storage:/rails/storage litestream/litestream:0.5.19 \
     reset /rails/storage/production.sqlite3
   ```

4. `bin/kamal accessory start litestream` and `bin/kamal app start`

**Move to a new server.** The site is down from step 1 until step 5 finishes.

1. While `DEPLOY_HOST` still points at the old server: `bin/kamal app stop` and `bin/kamal accessory stop litestream`, so nothing writes to the database or the bucket any more.
2. Prepare the new server, then point `DEPLOY_HOST` (in `.env` and in both Environments) and `SSH_KNOWN_HOSTS` at it. `bin/kamal server bootstrap` installs Docker.
3. In a server shell on the new server, create the volume and give it to the app's user, then restore with `VOLUME` set to `cv_app_storage`:

   ```sh
   docker volume create cv_app_storage
   docker run --rm --volume cv_app_storage:/rails/storage --entrypoint chown litestream/litestream:0.5.19 1000:1000 /rails/storage
   ```

4. `bin/kamal setup` boots the app and every accessory, Litestream included.
5. Stop `cloudflared` on the old server: `ssh root@OLD_HOST docker stop cv_app-cloudflared`. DNS stays as it is: the new server's `cloudflared` joins the same tunnel with the same token.

## The `production` branch

A ruleset blocks pull requests, pushes, force-pushes and deletion on `production` for everyone. On a personal repository a ruleset cannot exempt GitHub Actions, so it exempts **deploy keys** instead. The repository must therefore only ever have **one** write deploy key: the Deploy workflow's.

A second ruleset protects version tags (`refs/tags/v*`) the same way: only the deploy key can create, update or delete them.
