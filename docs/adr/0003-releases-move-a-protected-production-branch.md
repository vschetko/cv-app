# Releases move a protected `production` branch through the Deploy workflow

Pull requests are squash-merged into `main`, which is the release candidate: tested by CI but not deployed. A Deploy workflow, started by hand, deploys a commit from `main` and, only if the deploy succeeds, tags it `vX.Y.Z`, moves a `production` branch forward to it and creates a GitHub Release. `production` is locked for everyone except the workflow, so it always holds the code that is live, and merging broken code into `main` never touches it. Every deploy is a release; rolling back means deploying an earlier tag, which moves `production` back.

The changelog is written by hand: each pull request adds its line under `Unreleased`, and a release pull request (`Release X.Y.Z`) turns that section into a dated version before Deploy runs. The workflow refuses to deploy while `Unreleased` has entries or when the version is already tagged.

## Considered Options

- **git-flow** (`develop` and release branches): extra branches with no benefit for one developer and one environment.
- **A release-candidate branch deleted after each deploy**: pull requests must target the default branch, GitHub will not delete the default branch, and deleting a base branch closes the pull requests open against it. A permanent candidate branch is `main` under another name.
- **Tags only, no `production` branch**: tags record each release, but the branch is the clearest single answer to "what is live?" and makes `git log production..main` show exactly what the next deploy ships.
- **The workflow commits the changelog edit itself**: one-click releases, but it needs a bypass on `main`, and the tagged commit would differ from the deployed one.
- **The workflow never touches the changelog** (version as input, notes only in GitHub Releases): `CHANGELOG.md` would stop recording releases.
- **Writing the whole changelog section at release time**: no per-PR edits, but entries are written from memory instead of while the change is fresh.
- **release-please**: automates the release pull request, but needs Conventional Commits and produces generated-looking entries.

## Consequences

Every deploy costs an extra release pull request and CI run. The date in a changelog heading is the merge date of the release pull request and can differ from the deploy date by a day. If a deploy fails after the release pull request is merged, `main` holds a version heading with no tag until the next Deploy run ships it under the same number. On a personal repository a ruleset cannot exempt GitHub Actions, so `production` is exempt for deploy keys instead, and the repository must only ever have one write deploy key: the Deploy workflow's.
