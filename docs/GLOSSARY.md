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

**Profile**:
The owner's header details within the CV: name, headline, summary, location, email and Availability.
_Avoid_: About, bio, CV (for the whole thing)

**Live Widget**:
Live content shown on the site next to the CV but not part of it, such as Current Focus and recent GitHub activity. It never appears in the CV PDF.
_Avoid_: Page extra, CV section

**Variant**:
A tailored version of the CV for one company, reached through that company's private link. There is at most one per company; applying to the same company again means editing it.
_Avoid_: Application, per-company link, version

**Project**:
A piece of work the owner describes on the CV, with screenshots and links. It is part of the Base CV.
_Avoid_: Portfolio item, app

**Service**:
A separately deployed application the owner runs, listed on the services board with its live health. It is not part of the CV; a Service appears on the CV only if the owner also writes it up as a Project.
_Avoid_: Project, app

**Highlight**:
A Variant's choice to bring an experience, skill or project forward: it moves to the top of its section, in the Variant's chosen order, and carries a light visual mark.
_Avoid_: Feature, pin, star

**Hide**:
A Variant's choice to leave an experience, skill or project out. Anything a Variant does not hide is shown, including items added to the Base CV after the Variant was made.
_Avoid_: Exclude, filter out

**Current Focus**:
What the owner is building right now and when they expect to ship it.
_Avoid_: Status, currently working on

**Availability**:
Whether the owner is open to new work. It is separate from Current Focus: either can be set without the other.
_Avoid_: Status, open to work flag

**CV PDF**:
The downloadable PDF of the Base CV or of a Variant, made from the same page a visitor sees.
_Avoid_: Résumé, printout, download, printed CV

**Staging**:
The private copy of the site where the owner tries out a branch on the real server before releasing it. Visitors never see it, and its data can be thrown away.
_Avoid_: Preview, test site, dev, STA
