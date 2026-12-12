# Variants are drafted in Claude Code, outside the app

A Variant can be drafted from a job posting, but the app holds no AI code. The project skill `/draft-variant` (`.claude/skills/draft-variant/SKILL.md`) runs in Claude Code on the Owner's Claude subscription: it reads the posting and the live Base CV, shows which requirements the CV covers and where the gaps are, and writes a Draft, a Variant as JSON. The Owner pastes the Draft into the Admin area, which only imports it and validates it like any Variant. The format is in `docs/design.md`, "Per-company variants".

## Considered Options

- **A button in the Admin area that calls the Claude API:** drafting from anywhere the Admin area opens, but it needs an API key stored in the app and billed per use, about $0.10–0.15 a draft against the $100-a-year budget, plus prompt, request and error-handling code to maintain and test.
- **The skill in Claude Code:** chosen. It needs no key, costs nothing beyond the subscription the Owner already has, and leaves no AI code in the app. The CV it reads is public anyway, so nothing private has to reach the app's server or leave it.

## Consequences

- What is sent: the public Base CV and the job posting, to Anthropic under the Owner's Claude account. Nothing from the database, no Visits and no Variant tokens.
- Drafting only works at the Owner's PC, in a checkout of this repository with Claude Code.
- The skill reads names from the live site's markup with its script `base_cv.py`: the JSON-LD `knowsAbout` list, and the `h3` headings in the sections labelled `experience` and `projects`. A change to that markup must update the script, or its Drafts name items the import rejects.
- A job posting is untrusted text, so the skill treats it as data and pre-approves only its exact commands (the two `curl`s of the site, its script, the clipboard pipe). Anything else it tries, including fetching a link, asks the Owner first.
- The way out: an in-app button can later produce the same Draft format and reuse the same import.
