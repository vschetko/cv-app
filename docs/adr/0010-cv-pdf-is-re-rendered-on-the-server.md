# The CV PDF is re-rendered on the server by a job

Once the Base CV lives in the database, the CV PDF can no longer be rendered in the Docker build, which has no production data. A background job on the server renders it instead, with `chromium-headless-shell` installed in the production image and driven by Ferrum, from the app's own pages and print stylesheet, as before. This replaces ADR 0006's "production carries no Chromium"; the rest of ADR 0006 (pre-rendered, served as a stored file) still holds.

Measured on 2026-12-10: the compressed image grows from 162 to 385 MB, both PDFs render in about 2 seconds, and a render needs about 150 MB more memory while it runs. The server had 2.7 GB available at the time.

## Considered Options

- **Full `chromium` package:** 54 MB larger compressed and about 100 MB more memory per render, for nothing a PDF needs. Its output differs from headless-shell's only in where some lines wrap.
- **A headless Chrome container next to the app:** keeps the app image slim, but it is one more container to run, update and limit, holding memory while idle.
- **GitHub Actions renders the live page:** no Chrome on the server, but it needs a GitHub token in the app plus an upload path back, the PDF lags behind a save, and private Variant pages and Staging behind Access are hard to reach.
- **Cloudflare Browser Rendering:** no Chrome on the server, but a new paid-tier dependency, and production would render with a different engine from the one the tests use. Not researched further.

## Consequences

- Chromium has no usable sandbox as the app's non-root user under Docker's default security settings, so it runs with `--no-sandbox`. To keep that safe, it only ever loads the app's own pages over the local connection the renderer opens, never a URL from content or from a request.
- Staging's memory cap goes from 512m to 768m: a running Staging app uses about 325 MB, and a render would leave almost no headroom on a server without swap.
- Every release builds a new copy of the Chromium layer, because CI builds without a layer cache, so the images Kamal keeps take about 14 GB of disk instead of 6 GB.
- Chromium's security updates reach the server only with a new image, so releases also carry its patches.
