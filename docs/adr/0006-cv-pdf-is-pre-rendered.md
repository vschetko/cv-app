# The CV PDF is pre-rendered, not made on request or by the visitor's browser

Superseded in part by ADR 0010: the CV PDF is now re-rendered on the server, so production carries Chromium.

The CV PDF is rendered ahead of time by headless Chrome from the CV page and its print stylesheet, then served as a stored file behind a plain download link. While the CV content lives in the repository, the PDF is rendered in a Docker build stage and copied into the final image, so it always matches the deployed page and production carries no Chromium. Once content is edited in the admin area, a background job re-renders it when the content changes.

## Considered Options

- **The visitor's browser prints it** (`window.print()`, which the design first planned): no infrastructure, but the recruiter goes through a print dialog, and the output depends on their browser's margins and header and footer settings. A recruiter should get a file in one click that is the same every time.
- **Render on each request** with Chromium on the server: always current, but every download costs a browser start and a few hundred MB of memory, for content that changes rarely.

## Consequences

Image builds are slower and the build stage needs Chromium. The print stylesheet and the rendering code are kept when rendering moves into the job.
