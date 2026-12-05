# Development workflow

How changes get from an issue to production. The reasoning for the release model is in [ADR 0003](adr/0003-releases-move-a-protected-production-branch.md).

```
feature PR ──squash──▶ main  (protected, CI required, release candidate)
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

[`CHANGELOG.md`](../CHANGELOG.md) follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). It records what a visitor or the admin would notice, plus notable operations changes such as backups or deploy changes. Dependency updates, refactors, CI and docs-only changes get no entry. Each pull request adds its line under `## [Unreleased]`.

## Releases

Every deploy is a release.

1. Open a release pull request: branch `release-X.Y.Z`, title `Release X.Y.Z`. It renames `## [Unreleased]` to `## [X.Y.Z] - YYYY-MM-DD`, adds a new empty `Unreleased` section above it, and repeats that version's changelog section in its description.
2. Merge it once CI passes.
3. Run the Deploy workflow.

Versions are `0.MINOR.PATCH`: raise MINOR when the release adds or changes something, PATCH when it only fixes. `1.0.0` comes when version 1 of the [design](design.md) is complete.

## Deploy

The Deploy workflow is started by hand (`workflow_dispatch`); only one runs at a time. With no input it deploys the latest commit on `main`, and only if:

1. the required checks passed on that commit;
2. the top version in `CHANGELOG.md` has no tag yet (a failed earlier attempt at the same version is allowed);
3. `Unreleased` is empty, so nothing merged after the release pull request ships under the wrong version.

It runs `kamal deploy`. Only if that succeeds does it tag the commit `vX.Y.Z`, move `production` forward to it (fast-forward only) and create a GitHub Release with that version's changelog section as notes. So `git log production..main` always shows what the next deploy would ship.

Secrets come from a GitHub Environment named `production`, which only accepts runs started from `main`, so an old copy of the workflow stored in a tag can never deploy. The workflow uses its own SSH key; no personal key is stored on GitHub.

## Rollback

- **Normal:** run Deploy from `main` with `ref` set to an earlier version tag. It rebuilds and deploys that tag, moves `production` back to it and creates no new tag. The fix then goes forward through `main` as a patch release.
- **Emergency, when GitHub is unavailable:** `bin/kamal rollback` from a local machine. `production` then needs moving back by the next Deploy run.

A failed Kamal health check already keeps the previous version running, and `production` does not move.

## The `production` branch

A ruleset blocks pull requests, pushes, force-pushes and deletion on `production` for everyone. On a personal repository a ruleset cannot exempt GitHub Actions, so it exempts **deploy keys** instead. The repository must therefore only ever have **one** write deploy key: the Deploy workflow's.
