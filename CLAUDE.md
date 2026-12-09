## Agent skills

### Issue tracker

Issues are tracked in GitHub Issues on `vschetko/cv-app`, via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Uses the five default labels as GitHub labels (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `docs/GLOSSARY.md` and `docs/adr/`. See `docs/agents/domain.md`.

## Workflow

Follow `docs/workflow.md`. In short:

- Start from a GitHub issue; branch off `main` as `<issue#>-<slug>`; open a pull request and let it be squash-merged. Never push to `main` or `production`.
- Pull request title: a plain imperative sentence. Description: why, ending with `Closes #n`. Fill in `.github/pull_request_template.md`.
- Definition of done, before asking to merge:
  1. Required checks pass: `test`, `lint`, `brakeman`.
  2. Specs cover new or changed behaviour.
  3. A line is added under `## [Unreleased]` in `CHANGELOG.md` for anything a visitor or the Owner would notice, or a notable operations change. No entry for dependency updates, refactors, CI or docs-only changes.
  4. `docs/GLOSSARY.md` or an ADR is updated if a domain term or a lasting decision changed.
  5. The description links the issue.
