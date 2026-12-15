# Changelog

What a visitor or the Owner would notice, plus notable operations changes.
Dependency updates, refactors, CI and docs-only changes are not listed.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
versions are `0.MINOR.PATCH` (see [`docs/workflow.md`](docs/workflow.md#releases)).

## [Unreleased]

### Fixed

- The Admin area fits a narrow window and stays centred; a Variant's page no longer scrolls sideways.

## [0.7.0] - 2026-12-12

### Added

- The Owner can add a Variant from a Draft pasted from Claude Code.

## [0.6.1] - 2026-12-11

### Fixed

- A Variant's Polish CV now names the company and the job title applied for in its consent line; the Owner adds the job title to the Variant.

## [0.6.0] - 2026-12-11

### Added

- The Owner gives each company a Variant with its own private link: its own summary, a "Why <company>" section, and its own email and phone number.
- Each Variant has its own CV PDF with its changes, behind the Download PDF link on its page; on deploy, the Variants' CV PDFs are rendered two minutes after the Base CV's.
- A Variant highlights or hides Experiences, Skills and Projects: highlighted Skills and Projects move to the top with a light amber mark, and hidden ones leave the page.
- The Owner sees how often each Variant's page and CV PDF were opened, and when, without visitors' IP addresses or cookies.

### Changed

- Error pages match the site and speak the page's language.

## [0.5.0] - 2026-12-10

### Added

- The Owner edits the Profile in the Admin area.
- The Owner edits Experience in the Admin area.
- The Owner edits Education in the Admin area.
- The Owner edits Skills in the Admin area.
- The Owner edits Languages in the Admin area.
- The Owner edits Projects in the Admin area; the whole CV is now edited there.
- Availability shows whether the Owner is open to work, open to offers or employed.
- Every change to the CV is kept as a Revision, and the Owner can restore any of them.

### Changed

- The CV PDF is updated within seconds of a change to the CV.
- The CV and its PDF leave out a section with nothing in it, and its link.

### Fixed

- On phones and tablets, the Download PDF button, the day/night switch and the links no longer stay highlighted after a tap, and a section title's "../" stays shown while the page scrolls.

## [0.4.0] - 2026-12-10

### Added

- The Owner can sign in to the Admin area at `/admin`.
- The database is backed up continuously to Cloudflare R2, with 7 days of history.

### Security

- Pages are sent with an enforced Content Security Policy, a `Permissions-Policy` and `X-Frame-Options: DENY`; paths such as `/.env` now answer 404 instead of the CV, and the unused Active Storage, Action Mailer and Action Cable parts are no longer loaded.

## [0.3.0] - 2026-12-08

### Added

- The footer repeats both switches in words ("English version | Light theme") above the copyright line.
- A private staging site: the owner can deploy any branch to `staging.shchetkov.dev` and try it on the real server before a release.
- Server errors are reported to Sentry (EU region) with the release version, without visitors' IP addresses or cookies.
- The CV can be downloaded as a PDF in English (`/cv.pdf`) or Polish (`/pl/cv.pdf`) from a "Download PDF" button beside the contact links, ready to forward or upload to an applicant tracking system.

### Changed

- The CV, on the page and in the PDF, shows the AirHelp job as ended in December 2026.
- The language switch is "EN | PL", with the page's language marked, instead of a flag.
- The language and day/night switches sit together in the top right corner on every screen. The day/night switch shows only the theme it switches to, and screen readers hear which theme is on.
- Changing the theme fades the colours in place instead of spreading the new theme from the switch, so the text no longer looks blurry or shifts for a moment.
- The printed CV has a new look: Inter in sharp, fixed-weight fonts, a navy accent and clearer headings. Each skill group is on one line, the email address is labelled and bullets are text, so applicant tracking systems read it in order.
- The shchetkov.dev project description no longer mentions AI tools.
- Skill groups, jobs and projects no longer show a path ("../skl/") under the pointer or after a tap; section titles keep their "../".

### Fixed

- A job's dates sit centred on its title's line instead of slightly above it.

## [0.2.1] - 2026-12-06

### Fixed

- Opera for Android and other browsers the old browser check didn't recognise get the CV instead of a "406 Not Acceptable" error.

## [0.2.0] - 2026-12-06

### Added

- The site shows the CV: in English at `/` and in Polish at `/pl`, replacing the coming-soon page. `/en` redirects to `/`.
- The CV page has a dark design: the profile stays in a sidebar while the CV scrolls, and skills appear as chips. The browser tab shows a "VS" icon instead of the Rails placeholder.
- Search engines and link previews get a title, description, Open Graph tags, `hreflang` links and structured data (`ProfilePage`) for each language.
- Printing the page gives a clean A4 CV of at most 2 pages.
- The CV lists selected projects and links to GitHub.
- Switching language keeps the reader at the section they were reading.
- The CV page has a light theme as well as the dark one: it follows the system setting, and a day/night switch in the bottom right corner changes it and remembers the choice.

## [0.1.0] - 2026-12-05

### Added

- Rails 8.1 application skeleton with an `/up` health check.
- A "coming soon" page at the site root, marked `noindex` so search engines leave it out.
- In production the app answers only for `shchetkov.dev` and tells browsers to use HTTPS only (HSTS).
- The site is served through a Cloudflare Tunnel: the server has no open web ports and its IP address is not in DNS.
- Deploys run from the GitHub Actions Deploy workflow, which tags each release, moves the `production` branch and publishes a GitHub Release.

### Security

- Run on Ruby 3.4.13, which fixes a critical remote code execution vulnerability in earlier 3.4 releases.
