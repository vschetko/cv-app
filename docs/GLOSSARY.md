# CV App

A personal website that serves a live CV, with a tailored version for each company the owner applies to.

## Language

**Owner**:
The one person the site belongs to, who edits the CV and the Variants. The site has no other accounts.
_Avoid_: admin, user (for the person)

**Admin area**:
The private part of the site where the Owner edits content. Visitors never see it.
_Avoid_: dashboard, backend, CMS

**Base CV**:
The full CV everyone sees when no Variant applies. It is the single source of truth: every Variant is described as changes to it.
_Avoid_: Master CV, default CV, main CV

**Revision**:
A saved state of the whole Base CV, recorded every time the Owner changes it. The Owner can restore any Revision, and restoring one records a new Revision. Variants have no Revisions.
_Avoid_: Version, history, snapshot

**Profile**:
The Owner's header details within the CV: name, headline, summary, location, work setup (remote, hybrid or relocation), email, Availability and links to their profiles elsewhere.
_Avoid_: About, bio, CV (for the whole thing)

**Live Widget**:
Live content shown on the site next to the CV but not part of it, such as Current Focus and recent GitHub activity. It never appears in the CV PDF.
_Avoid_: Page extra, CV section

**Variant**:
A tailored version of the CV for one company, reached through that company's private link. There is at most one per company; applying to the same company again means editing it.
_Avoid_: Application, per-company link, version

**Draft**:
A Variant written as JSON outside the app, by the /draft-variant skill in Claude Code, for the Owner to add and review.
_Avoid_: Suggestion, proposal

**Experience**:
One employer on the CV: the company, where the work was done, the Roles held there and the achievements written as bullets. Experiences are listed newest first.
_Avoid_: Job, position, employment

**Role**:
A job title the Owner held at one employer over a period, from a start month to an end month, or to the present while it is current. One Experience can have several Roles, such as a promotion. The title is not translated: job titles stay English on both CVs.
_Avoid_: Position, title (for the whole period)

**Education**:
One degree on the CV: the degree, the school, and the years it started and ended. Education is listed newest first, by end year.
_Avoid_: Degree (for the whole entry), school, qualification

**Language**:
A language the Owner speaks, on the CV: its name, such as "English" / "angielski", and a level from a fixed list: A1, A2, B1, B2, C1, C2 or native. The Owner orders Languages by hand.
_Avoid_: Language skill, proficiency
Not the site's English and Polish versions: call those **locales** (EN, PL). Code written before this term still says "language" for a locale (`CvHelper::LANGUAGE_NAMES`, `cv.language`, the language switch).

**Skill**:
One named technology or practice on the CV, such as "Go (Gin, gRPC)", listed within a skill group such as "Data". A Variant can Highlight or Hide a single Skill.
_Avoid_: Tag, technology, chip

**Skill group**:
A named list of Skills on the CV, such as "Data". The Owner orders the groups and the Skills within each group by hand. A group has at least one Skill; a Skill belongs to one group.
_Avoid_: Category, skill line, row

**Project**:
A piece of work the Owner describes on the CV, with a context, a link and a stack, and later screenshots. It is part of the Base CV, shown on the CV page but not in the CV PDF. The Owner orders the Projects and each stack by hand.
_Avoid_: Portfolio item, app

**Stack item**:
One technology a Project is built with, such as "Go", listed in the Project's stack. A plain name, not translated and not linked to a Skill.
_Avoid_: Skill, tag, chip

**Service**:
A separately deployed application the owner runs, listed on the services board with its live health. It is not part of the CV; a Service appears on the CV only if the owner also writes it up as a Project.
_Avoid_: Project, app

**shipIT**:
A small browser game the owner builds, linked from the site's "not found" page. It is a Service, not part of the CV.
_Avoid_: easter egg, 404 game

**Highlight**:
A Variant's choice to bring an experience, skill or project forward: it carries a light visual mark, and a skill or project moves to the top of its group or section. A highlighted experience keeps its place in date order. Several highlighted items keep the Base CV's order among themselves.
_Avoid_: Feature, pin, star

**Hide**:
A Variant's choice to leave an experience, skill or project out. Anything a Variant does not hide is shown, including items added to the Base CV after the Variant was made.
_Avoid_: Exclude, filter out

**Visit**:
One opening of a Variant's page or its CV PDF by someone other than the Owner, counted so the Owner sees whether a company looked. It records only the time, the locale and whether it was the CV PDF: never who visited.
_Avoid_: View, hit, click

**Current Focus**:
What the owner is building right now and when they expect to ship it.
_Avoid_: Status, currently working on

**Availability**:
Where the Owner stands on new work: open to work, open to offers, or employed, which shows their current job title and company. It is separate from Current Focus: either can be set without the other.
_Avoid_: Status, open to work flag

**CV PDF**:
The downloadable PDF of the Base CV or of a Variant, made from the same page a visitor sees.
_Avoid_: Résumé, printout, download, printed CV

**Staging**:
The private copy of the site where the owner tries out a branch on the real server before releasing it. Visitors never see it, and its data can be thrown away.
_Avoid_: Preview, test site, dev, STA
