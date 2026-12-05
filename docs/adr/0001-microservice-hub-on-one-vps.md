# Microservices live beside the CV app, not inside it

The site should grow into a hub for small services built later, in any language (TypeScript first), on a budget of at most $100 a year. Each Service gets its own repo and its own Kamal deploy to the same VPS as the CV app, and kamal-proxy routes to it by hostname (`<service>.shchetkov.dev`); since ADR 0005, each Service is one more public hostname on the same Cloudflare Tunnel. The CV app only links to Services and shows their health on a services board that is a separate page from the CV; it never hosts or embeds them, and a Service appears on the CV only if it is also written up as a Project.

## Considered Options

- **Services inside the Rails app** (engines or namespaces): rejected because it ties every service to Ruby and to the CV app's deploys, which defeats the learning goal.
- **A VPS or managed platform per service**: rejected on cost; one small VPS fits the budget.
- **Services as a kind of Project on the CV**: rejected to keep the CV about described work, not running infrastructure.

## Consequences

All services share one machine's CPU, memory and failure fate; a heavy service can slow the CV, and moving one out later means changing its DNS and Kamal config, not its code.
