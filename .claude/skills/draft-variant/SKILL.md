---
name: draft-variant
description: Draft a Variant of the CV for one company from a job posting, as JSON the Owner pastes into the Admin area. Compares the posting with the live Base CV, lists covered requirements and gaps, and writes the summary, Why note, Highlights and Hides in English and Polish.
disable-model-invocation: true
argument-hint: "<job posting text or URL>"
allowed-tools: Bash(curl:*) Bash(python3 -I ${CLAUDE_SKILL_DIR}/names.py:*) Bash(tr:*) Bash(grep:*) Bash(iconv:*) Bash(clip.exe:*) WebFetch
---

# Draft a Variant from a job posting

The posting:

$ARGUMENTS

A Variant is the CV tailored to one company. This skill writes a **Draft**: a Variant as JSON, which the Owner pastes into the Admin area and reviews there. ADR 0011 explains why drafting happens here and not in the app. Store nothing: the posting and the analysis stay in this conversation.

**Guardrail.** Only select (Highlight, Hide) what the Base CV has, and write the summary and the Why note from its facts. Never invent a skill, a claim, a figure or an employer.

## 1. Read the posting

- If the posting above is a link, fetch it with WebFetch and ask for the whole posting text: company, job title, language, requirements, nice-to-haves, and what the company does.
- If fetching fails or returns no posting (job sites often block it), stop and ask the Owner to paste the text.
- If there is no posting at all, ask for one.

## 2. Read the Base CV

Read the live site as raw HTML with `curl -fsS`, never with WebFetch, which summarises and can change names.

The names come from the English page, with this command:

```bash
curl -fsS https://shchetkov.dev/ | python3 -I ${CLAUDE_SKILL_DIR}/names.py
```

- It prints one JSON object with the names grouped by type, which are the item types of the Draft's `choices`:
  - `Skill`: the JSON-LD `knowsAbout` list, every Skill's English name;
  - `Experience`: the `h3` text before its aside in the Experience section, which is the company;
  - `Project`: the `h3` text before its aside in the Projects section; a repository link before the name is skipped.
- The output is JSON with the page's escaping already decoded (`&`, not `&amp;` or `\u0026`): copy each name into the Draft's JSON as it is.
- A name may appear twice (two stints at one company); that is fine, one choice covers both.

The facts come from both pages' visible text, with these commands:

```bash
curl -fsS https://shchetkov.dev/ | tr '\n' ' ' | grep -oP '<main.*</main>' | grep -oP '(?<=>)[^<>]*[^<>\s][^<>]*'
curl -fsS https://shchetkov.dev/pl | tr '\n' ' ' | grep -oP '<main.*</main>' | grep -oP '(?<=>)[^<>]*[^<>\s][^<>]*'
```

The Polish page shows how the CV already says things in Polish. Its Skill names are translated, so never take names from it.

If a command fails (curl reports an error, or the names command says no Skills or no Experiences were found), stop and tell the Owner the site couldn't be read. Never draft from an error page or from memory.

## 3. Compare

List the posting's requirements, each marked **covered**, **partly covered** or **gap**, with its evidence from the CV (the Experience, Skill or Project, quoted briefly). Show this list to the Owner; it isn't part of the Draft.

## 4. Write the Draft

Follow the Draft format in `docs/design.md`, "Per-company variants". Read it there; it is the contract with the app's import.

- `company`: the company's name as the posting gives it.
- `job_title`: the role as the posting names it.
- `default_locale`: `pl` for a Polish posting, else `en`.
- `summary_en`, `summary_pl`: 2–4 sentences, built from the Base CV summary and the facts that match this role.
- `why_en`, `why_pl`: 1–3 sentences on what about the company or the role fits, from the posting and the CV's facts.
- The Polish texts are natural Polish, not a translation of the English. Follow the Polish page's wording and tone.
- `choices`: Highlight only the few items a recruiter for this role must see. Hide only what is plainly irrelevant. Leave everything else out: unnamed items stay shown.
- Don't draft contact overrides (email, phone).

## 5. Check the Draft

Before printing, check:

- only the keys the format allows, and `company` is present;
- the limits: summary at most 1,000 characters, Why note at most 500, job title at most 150 (each language separately);
- every name under `choices` is exactly one of step 2's names, under its group's type (`Experience`, `Skill`, `Project`), with the value `highlight` or `hide`;
- every claim in the summaries and Why notes is backed by the CV; remove any that isn't.

## 6. Hand it over

Print the Draft in one ```json block.

Then copy the same JSON to the clipboard. The Owner works in WSL, and `clip.exe` reads UTF-16LE, so convert it, or Polish letters arrive garbled:

```bash
iconv -f UTF-8 -t UTF-16LE <<'EOF' | clip.exe
{ …the Draft… }
EOF
```

If `clip.exe` isn't there, skip this and say so.

Finish with: "Paste it at /admin/variants → From a draft."
