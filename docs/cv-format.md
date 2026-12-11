# CV format: web page and PDF

How the Base CV is structured and how it looks on the web and in the PDF. Each rule is either backed by a source (numbered, listed at the end) or marked **(our choice)** where no source settled it.

Research done on 2026-12-05 and refreshed the same day to swap old sources for recent ones where possible. The source list at the end shows each source's date. I read only primary or accountable sources: Google Search Central, MDN, the Open Graph spec, the Puppeteer docs, the ATS vendors' own help centres (Greenhouse, Workable), university career services, the German Federal Employment Agency, the EU's Europass, and a Polish legal-trade article by a named legal adviser (radca prawny). Résumé-builder blogs and "ATS checker" vendors were left out because they sell the fix for the problem they describe.

## 1. Who reads it, and how

| Reader | Reads | What they need |
|---|---|---|
| Recruiter, first pass | Web page or PDF, for a few seconds | Name, current title and company, dates, a clear reason to keep reading |
| ATS parser | The PDF the recruiter uploads | Plain text in reading order that it can split into fields |
| Hiring engineer | Web page, then GitHub and projects | Depth: what you built, how, and with what result |
| Search engines and link previews | Web page | Title, description, structured data, Open Graph tags |

- **Humans still read, with an ATS alongside.** A survey of 1,000 US hiring managers in early 2026 [20]:
  - 71% of their companies use an ATS.
  - 49% "still personally review resumes and use the ATS to flag, rank, or organize them".
  - 37% let the ATS screen out applications on criteria they set.
  - 19% use AI to screen applications out before a human sees them.
- **What gets a CV rejected** (same survey [20]):
  - missing required skills or poor fit with the job description: 42%
  - missing relevant keywords: 28%
  - a CV that is "too long or dense": 20%
- **What hiring managers expect** (same survey [20]):
  - 85% expect a skills section.
  - 43% "won't read resumes longer than two pages".
  - "Text-based PDFs with no images or complex formatting" are named most often as working best with an ATS (53%, vs .docx 43%).
- **Gaming the screen backfires.** Employers report candidates "hiding text in resumes aimed at AI reviewers" (28% of those who saw screening tricks), and most have added human interviews in response [21]. Rule: **no hidden or white-on-white text, ever**. The PDF contains only what a reader sees.
- **The first scan is short.** I found no new independent eye-tracking study. The most cited one is still the Ladders study from 2018 (via HR Dive): an average first screen of 7.4 s. Layouts that did well were "simple layouts, with clear sections and heading titles". Layouts that did badly had "multiple columns and long sentences" [9]. It is old, from a vendor, and used a small sample, so I use it only for the layout pattern, which matches the parser rules below anyway. The newer figures I found (11 s, 30–60 s) come from résumé-product vendors with no published method, so I don't use them.
- An ATS first reduces the file to text and then sorts that text into fields. Layout that breaks the reading order breaks the parse [1][2].
- The often-quoted claim that "75% of CVs are rejected by an ATS before a human sees them" has no primary source that I could find.

## 2. Structure (shared by the web page and the PDF)

There is one source of content and one HTML document. The print stylesheet turns it into the PDF. Sections, in this order:

1. **Header (Profile)**: name, headline (target role, e.g. "Senior Ruby on Rails Engineer"), city and country, Availability, email, links (GitHub, LinkedIn, the site). The site's address is in the PDF only, in the current language: on the web page the reader is already there. The Profile is stored in the database and edited in the Admin area (see `docs/design.md`, "Content model"). Availability is one of three fixed phrases: "Open to work" / "Szukam pracy" with a green mark on the page (text only in the PDF), "Open to offers" / "Rozważam nowe oferty", or the current job as "title @ company".
2. **Summary**: 2–4 sentences: who you are, your years of experience and main stack, and what you're looking for. Europass recommends an "About Me" that says "why you are the best person for the job" [8].
3. **Skills**: plain text, grouped, e.g. `Languages | Frameworks | Data | Infrastructure | Tools` [4]. Write terms out in full with the acronym alongside them, as a posting would ("Continuous Integration (CI)") [4]. No skill bars or percentages **(our choice)**: they carry no information and can't be parsed. Kept compact (3–5 grouped lines) so it fits on page 1 with the current roles: 85% of hiring managers expect a skills section [20], and ATS searches often filter by skills first.
4. **Experience**: reverse chronological [4][8]. Per role:
   - Job title spelled out in full ("Senior Software Engineer", not "Sr. SWE") [1]
   - Company name, city or "Remote"
   - Dates as `Mon YYYY – Mon YYYY` / `– Present`, in the same format everywhere [4][5]
   - 3–6 bullets for recent roles, each **action verb + task + result**, quantified where honest [4]. Don't start every bullet with the same verb [4].
   - Older roles get fewer bullets, down to one. Europass: "Do not include a full detailed history. Focus on facts and main points that match the job" [8].
5. **Education**: degree, school, start and end year, newest first by end year. It goes after Experience because experienced engineers lead with work **(our choice)**. The university guides that put Education first are written for students [4].
6. **Languages**: name and level, e.g. "English: C1, Polish: native", in the Owner's order. The level is A1–C2 (CEFR) or native **(our choice)**. It's relevant to EU hiring.
7. **Projects**: name, one line on what it is, stack, link. Career services treat projects as expected on a software CV [4]. Last, after Languages, and **web page only**: the CV PDF leaves Projects out to stay within 2 pages; the experience bullets and the GitHub link carry the evidence there **(our choice)**.

Left out on purpose:
- **Photo in the PDF**: Greenhouse lists photos and graphics as a cause of failed parses [1]. In Germany a photo "is not required, but can be advantageous" [7], and Europass suggests one [8]. Decision: no photo in the CV PDF. The web page shows one in the header, in the Open Graph image and in the JSON-LD `image`.
- **Phone number**: left out of both the page and the PDF; email and links are enough. A Variant can add one through its contact overrides.
- **Date of birth, marital status, full address**: not required in Germany [7]. They only add privacy risk on a public page **(our choice)**.
- **References / "available on request"** **(our choice)**.
- **Polish GDPR (RODO) consent clause**: as a rule it isn't needed, because an employer processes candidate data under art. 22¹ of the Labour Code. The author, a radca prawny, calls the practice of forcing such clauses "błędna" (mistaken) [10]. That source is from 2020. The Polish data-protection authority's own guidance (uodo.gov.pl) couldn't be fetched (TLS error), so this is **not confirmed against a current official source**. Many Polish recruiters still ask for the clause [10]. Decision: the **Polish CV PDF** ends with a short consent line for the current recruitment only, in small type, because it costs one line and its absence can get a CV filtered out. The English PDF has none. A Variant's Polish CV PDF names who processes the data and for which recruitment: the company and, when the Owner gives it, the job title ("przez Acme Corp w celu przeprowadzenia procesu rekrutacji na stanowisko …") **(our choice)**.

**Variant hook:** the advice to "align the CV with the language of the job posting" [4] is what Variants are for: Highlight, Hide and order per company. The Base CV stays general.

## 3. The web page

### Layout
- **One column** for the CV content, at most ~70 characters per line **(our choice)**. Multi-column layouts did badly in the eye-tracking study [9]. On wide screens a sticky sidebar holds the Profile header and the section navigation, and later may hold Live Widgets (Current Focus, GitHub). It never holds other CV sections.
- On a laptop screen, the header, the summary and the start of Skills are visible without scrolling, and Experience starts within one scroll (the 7-second scan). Showing Experience on the first screen would leave Skills about 190px for 42 skills, so Skills is kept compact instead: each group's name beside its chips, with tight gaps (measured 2026-12-06: 632 → 486px) **(our choice)**.
- Title, company and dates are bold and aligned the same way in every role, so the eye can scan down one edge (the F-pattern [9]).
- Mobile first. On a phone the dates move under the title.
- A **Download PDF** link in the header, under the contact links: a plain `<a href="…pdf" download>` to the page's own language (`/cv.pdf` or `/pl/cv.pdf`), hidden in print.
- Plain CSS; a dark and a light (soft blue-gray) theme. The page follows the system setting (dark when it has none) until the visitor flips the day/night switch, a pill pinned to the top right corner under the language switch's ("EN | PL") on every screen, which shows only the theme it switches to (the sun in the dark theme, the moon in the light one; the colours fade to the new theme's in 0.3s, unless the visitor asks for reduced motion. The fade runs on the live page, not a View Transition, whose page snapshots look blurry and can shift on high-density screens); the choice is remembered in `localStorage`, and a small inline script in `<head>` applies it before the first paint. Without JavaScript the page stays dark and the switch is hidden. Every text colour is at least 4.5:1 on its background in both themes (WCAG AA; a spec checks it). Print is always on white, in black and one navy accent (see the PDF rules). The dark theme has two accents: amber for the headline, links and hover, and a terminal-style green for availability, the `../` paths, the active item's bullets and pressed chips. Two accents with overlapping meanings go against the usual one-accent advice; the terminal look is kept on purpose. The Geist and Geist Mono fonts are self-hosted so no visitor data goes to a font service **(our choice)**. Print uses Inter, also self-hosted; the browser fetches it only when printing.
- Skills and languages show as chips on screen, which grow slightly under the pointer (not for visitors who ask for reduced motion), and print as plain text: each skill group on one line, its name in bold with a colon, then its skills separated by commas, so a parser reads the name and its skills together; languages separated by middle dots. A press, or Enter or Space, marks a chip green. In the HTML a chip is plain text; JavaScript makes it a toggle button, because reader modes and many AI and link-summary tools drop `<button>` elements, and with them the skills **(our choice)**.
- Contact links show as icons on screen (an envelope and LinkedIn's logo, grayed out until hovered), named in text for screen readers. In print the text replaces the icons, as the PDF rules below require. Two more texts are print-only: the site's address in the contact line, and the RODO line on the Polish PDF.
- The language switch shows the languages as codes, "EN | PL": the page's own marked in green, the other a plain link to its URL (`/` or `/pl`). In the browser this link, and the footer's language link, carry the section being read as its fragment (`/pl#experience`), since the section ids are the same in both languages, so the reader stays where they were. The footer repeats both switches in words above the copyright line: the other language's version, named in that language, and the theme a press switches to, named in the page's language.

### Markup
- `<header>` (Profile), `<main>`, a `<section>` per CV section with an `<h2>`, an `<article>` per role. Bullets in `<ul>`, dates in `<time datetime="2021-03">`. Exactly one `<h1>`: your name [11].
- Links are real `<a>` elements whose visible text is readable (e.g. `github.com/…`), so they still make sense when printed.

### Search engines and link previews
- `<title>`: `Name – Senior Ruby on Rails Engineer`. Google says to avoid vague titles like "Profile" for a person's page [11].
- `<meta name="description">`: written by hand, different for EN and PL, not a list of keywords [12].
- **JSON-LD `ProfilePage`** with `mainEntity` → `Person` [13]. The page qualifies as a page "whose primary focus is a single person affiliated with the site" [13].
  - required: `name`
  - recommended: `description` (the headline), `sameAs` (GitHub, LinkedIn), `image` (only if there's a real photo: "don't include a default image … or placeholder" [13]), and `dateCreated`/`dateModified` on `ProfilePage`
  - Validate with the Rich Results Test [13]. Google doesn't promise to show it [13].
- **hreflang**: `/` (en) and `/pl` each list **both** versions **and themselves**, with full URLs, plus `x-default` → `/`. Pages that don't point at each other have their tags ignored [14].
- **Open Graph**: `og:title`, `og:type`, `og:image`, `og:url` are required [15]. `og:type=profile` adds `profile:first_name` and `profile:last_name` [15]. `og:locale` is `en_US` / `pl_PL`. `og:image` is a 1200×630 card with name and headline **(our choice)**.
- Variant pages (`?for=…`) are `noindex` (already decided in the design).
- Google indexes PDFs [16]. The CV PDF is sent with `X-Robots-Tag: noindex`, so search results point to the page, which is richer and always current.
- Languages: `/` is English and `/pl` Polish; `/en` redirects (301) to `/`. hreflang: `en` → `/`, `pl` → `/pl`, `x-default` → `/`. No automatic redirect by browser language: Googlebot sends no language preference, and recruiters share links.

## 4. The PDF

### Content and layout rules (for parsers and people)
- **Text, not an image**: the PDF is rendered from HTML, so the text is real and selectable [1][3].
- **Name and contact details in the body**, not in a page header, footer or text box. Greenhouse names "name and contact information in the header, footer, or text box" as a parse failure [1]. So no `@page` margin boxes and no Chrome header/footer templates (`displayHeaderFooter: false` [17]).
- **One column**, no layout tables, no icons in place of words [1][3][4]. Every contact detail is labelled in text: "Email:", "LinkedIn:", "GitHub:", "Website:".
- **Nothing side by side that reads as two columns.** A skill group's name printed beside its skills came out of the text extraction interleaved with them (checked 2026-12-08), so in print the name and its skills share one line.
- **Bullets are text.** Chrome draws a default list marker as a shape, which leaves no bullet in the extracted text; the print stylesheet uses a `•` character as the marker, so parsers can split achievements.
- Standard section headings: "Experience", "Education", "Skills" [3].
- No letter-spacing tricks: Greenhouse lists "spaces between the letters" as a failure, and Workable's ATS guide warns against changing character spacing [1][3]. So no `letter-spacing` on the name.
- One font family [3]: body **10–12 pt**, margins at least **0.5 in / 12.7 mm** [4]. Our values: A4, 15 mm margins, Inter, 10.75 pt body, 24 pt name, 11.5 pt section headings, 12 pt company names.
- **Inter, in fixed weights (400, 600, 700), never a variable font.** Chrome embeds a variable font, such as the site's Geist, in a PDF as Type 3 glyphs: shapes with no hinting, which PDF viewers render blurry and some parsers read badly. Static files embed as ordinary fonts (Type 0) and halve the file size. Checked 2026-12-08 by rendering the CV in Geist, Inter, IBM Plex Sans, Noto Sans, Source Serif 4, Source Sans 3 and Lato: Source Sans 3 and Lato were dropped because their narrow word spaces made text extraction join the words; Inter was chosen for reading at body size on screen, where recruiters mostly read it **(our choice)**.
- **Length**: at most 2 pages. 43% of hiring managers won't read past two pages [20]. University guides say one page for students and early-career roles [4]. The German agency accepts "no more than two to three pages" [7]. Our choice: 2 pages at most, with page 1 standing alone.
- A role may break across pages between bullets, but never right after a heading, a company or a job title (`break-after: avoid`), and no paragraph or bullet leaves a single line alone at the top or bottom of a page (`orphans` and `widows`) [19]. We chose this over `break-inside: avoid` on each `<article>`: a long role moved whole to page 2 left a large gap at the bottom of page 1, and could push the CV to 3 pages.
- A job's bullets follow its latest title; earlier titles at the same company come after them, since parsers credit the text after a title to that title.
- **Size under 2.5 MB**. Greenhouse can't parse anything larger [1]. Without photos, a text PDF is well under 200 KB.
- Links are clickable, and the URL text is visible as well, for people who print it.
- Hidden in print: the Download button, nav, language switcher, Live Widgets (they "never appear in a printed CV", see the glossary), and the Variant highlight marks except as bold.
- Black text on white, with one navy accent (`#1e3a5f`) for the name, section headings, company names, skill group names and bullets, and a navy rule under the header. Text colour doesn't affect parsing, and navy prints as near-black on a black-and-white printer **(our choice)**. Backgrounds aren't needed (`printBackground` stays false [17]).

### File and metadata
- **URLs and file names**: `/cv.pdf` and `/pl/cv.pdf`, served as `Firstname-Lastname-CV.pdf` and `…-CV-PL.pdf`. Workable: "Put your name in the filename of your CV" [3].
- The PDF title comes from the page `<title>`.
- Rendering: pre-rendered (ADR 0006) by headless Chrome, driven by Ferrum, with `preferCSSPageSize: true` (so `@page { size: A4 }` applies), `tagged: true` (an accessible, tagged PDF; experimental, on by default in Puppeteer), `outline: true` (bookmarks) [17]. Ferrum passes its options straight to Chrome's `Page.printToPDF`, so these are `prefer_css_page_size`, `generate_tagged_pdf` and `generate_document_outline` (checked against Ferrum 1.0 on 2026-12-08). The renderer's local server hands each request to the app as `https://` plus `APP_HOST` (`shchetkov.dev` when unset), so the address in the PDF is the site's, wherever it is rendered, and Staging's PDF has Staging's address.

### Format: PDF or DOCX?
Greenhouse accepts `.doc .docx .pdf .rtf .txt` [2]. Hiring managers name text-based PDFs as the format that works best with an ATS more often than .docx (53% vs 43%) [20]. Workable (2023) prefers `.doc/.docx` but accepts a PDF "exported from your word processor", not scanned [3]. UF says ".docx or .pdf", with PDF preserving the formatting [4]. A text-based PDF that follows the rules above is accepted everywhere we checked. **No DOCX for now (our choice).**

### Automated check (a spec)
UF's ".txt test": the CV should still read correctly with all formatting removed [4]. `spec/pdf/cv_pdf_spec.rb` renders both PDFs in CI through the same job as production, reads them with `pdf-reader` and checks that:
- the name is on the first line
- the section headings come out in source order
- each contact detail is labelled, and the address is the site's
- each skill group is one line, starting with its name
- the fonts are Inter, embedded as Type 0, never Type 3
- job bullets start with a `•`
- there are at most 2 pages
- the file is smaller than 2.5 MB
- there is no text a visitor can't see: every word in the PDF is in text that is visible on the printed page (not hidden, not 1 px, not white)
- the file is a tagged PDF with its language and an outline
- the Polish PDF ends with the RODO line, and the English one doesn't have it

## 5. One source, two outputs

| | Web | PDF |
|---|---|---|
| Content | Base CV or Variant | Same |
| Live Widgets | Shown | Hidden |
| Photo | In the header | None |
| Projects | Shown | Left out (length) |
| Download button, nav, language switch | Shown | Hidden |
| Links | Icons (email, LinkedIn), named in text for screen readers | Clickable, URL text visible |
| Columns | One for the CV; a sidebar with the profile and section navigation | One |
| Page size | Fluid | A4, 15 mm margins |
| Typography | Screen sizes (rem) | pt sizes from `@media print` |

## 6. Decisions taken (2026-12-05)

1. **Photo**: on the web page, in the Open Graph image and in the JSON-LD; never in the CV PDF.
2. **Phone number**: nowhere by default; a Variant may add one.
3. **CV PDF indexing**: `noindex`.
4. **RODO clause**: on the Polish CV PDF only.
5. **Paper size**: A4 only.

## Sources

Trust notes: a vendor help centre is authoritative about its own product only. University guides are aimed at students. Vendor surveys [20][21] are opt-in panels, not probability samples, and both vendors sell hiring or résumé products. I use them for direction, not for exact figures.

Freshness (as of 2026-12-05):
- **2026:** [1][2][4][7][20][21]. Google [11]–[16], MDN [19] and Puppeteer [17] are documentation kept continuously up to date.
- **Older, still used:**
  - [3] Workable (2023): describes how parsing works, which hasn't changed.
  - [9] Ladders (2018): used only for the layout pattern, which [1] confirms.
  - [10] Infor (2020): the only legal source I could read on the RODO clause.
  - [18] Orosz (c. 2020): no longer relied on for any rule.
- **Undated:** [5][6][8].

1. Greenhouse Support, "Unsuccessful resume parse", updated 2026-11-30. https://support.greenhouse.io/hc/en-us/articles/200989175-Unsuccessful-resume-parse
2. Greenhouse Support, "Supported formats for resumes, cover letters and other candidate uploads", updated 2026-08-19. https://support.greenhouse.io/hc/en-us/articles/360052218132-Supported-file-types-for-resumes-and-cover-letters
3. Workable, "What is resume parsing and how an ATS reads a resume", 2023-09. https://resources.workable.com/stories-and-insights/how-ATS-reads-resumes
4. University of Florida Career Connections Center, "Technical Resume Guide" (© 2026). https://careerhub.ufl.edu/resources/technical-resume-guide/
5. Pitzer College Career Services, "Resume Introduction and Format" (search snippet only). https://www.pitzer.edu/offices/career-services/resumecv-writing-guide/resume-introduction-and-format
6. Dartmouth Engineering Career Services, "Resumes" (search snippet only). https://engineering.dartmouth.edu/career-services/students/resumes
7. Bundesagentur für Arbeit (ZAV), "Formalities related to job applications in Germany", issue 06/2026. https://www.arbeitsagentur.de/vor-ort/zav/working-and-living-in-germany/iss-en/issue-06-2026/formalities
8. Europass (European Union), "Create your Europass CV". https://europass.europa.eu/en/create-europass-cv
9. HR Dive, "Eye-tracking study shows recruiters look at resumes for 7 seconds", 2018-11-08 (reports TheLadders 2018 study; the original PDF is no longer online). https://www.hrdive.com/news/eye-tracking-study-shows-recruiters-look-at-resumes-for-7-seconds/541582/
10. Infor.pl Kadry, P. B. Ludwiczak (radca prawny), "Czy jest potrzebna zgoda na przetwarzanie danych osobowych w CV", 2020-11-12. https://kadry.infor.pl/kadry/hrm/rekrutacja/4724041,Czy-jest-potrzebna-zgoda-na-przetwarzanie-danych-osobowych-w-CV.html
11. Google Search Central, "Influencing your title links". https://developers.google.com/search/docs/appearance/title-link
12. Google Search Central, "Control your snippets in search results". https://developers.google.com/search/docs/appearance/snippet
13. Google Search Central, "Profile page (ProfilePage) structured data". https://developers.google.com/search/docs/appearance/structured-data/profile-page
14. Google Search Central, "Tell Google about localized versions of your page". https://developers.google.com/search/docs/specialty/international/localized-versions
15. The Open Graph protocol. https://ogp.me/
16. Google Search Central, "File types indexable by Google". https://developers.google.com/search/docs/crawling-indexing/indexable-file-types
17. Puppeteer, `PDFOptions` (v26). https://pptr.dev/api/puppeteer.pdfoptions
18. G. Orosz, *The Tech Resume Inside Out* (book page; content c. 2020). https://thetechresume.com/
19. MDN, "Printing", `@page`, `break-inside`. https://developer.mozilla.org/en-US/docs/Web/CSS/Guides/Media_queries/Printing
20. Resume Genius, "2026 Hiring Insights Report: ATS, AI, and Employer Expectations", published 2026-01-29, updated 2026-03-24. Pollfish survey of 1,000 US hiring managers. https://resumegenius.com/blog/job-hunting/hiring-insights-report
21. Greenhouse press release on its "2026 Future of Hiring Employer Report", 2026-11-19. Survey of 1,347 hiring managers and recruiters in the US, UK, DE, AU and IE, fielded 2026-09-24 to 10-12. https://www.greenhouse.com/newsroom/nine-in-ten-employers-believe-theyve-turned-away-real-candidates-as-ai-floods-job-applications
