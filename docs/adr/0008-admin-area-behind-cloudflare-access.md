# The Admin area is behind Cloudflare Access as well as its own login

The Admin area (`/admin` and everything under it) has two locks. Cloudflare Access sits in front of it with the same email one-time code as Staging, asked once every 24 hours. Behind it, the app has its own login from the Rails 8 authentication generator: the Owner's email address and a password of at least 15 characters, with a session that lasts until sign-out. Access stands in for the TOTP second factor that the design defers. The server is reachable only through the Cloudflare Tunnel (ADR 0005), so a request can't reach `/admin` without passing Access.

## Considered Options

- **Password only:** the generator alone. One leaked or guessed password opens the Admin area, with only the login rate limit in the way.
- **TOTP in the app:** a real second factor, but more code (enrolment, recovery codes) and more to get wrong, for one account. Deferred, not ruled out.
- **Access alone, with no app login:** the least code, but one misconfigured Access policy would leave the Admin area open to anyone, and the app couldn't tell the Owner from a visitor, which Variant visit stats need.
- **Checking Access's JWT in the app** (`Cf-Access-Jwt-Assertion`): proves a request came through Access, which matters only when the origin can be reached some other way. Here only the tunnel reaches the server.

## Consequences

- Signing in needs the Owner's email inbox as well as the password, so losing access to the inbox locks the Owner out until Access's policy is changed in the Cloudflare dashboard.
- When Access's 24 hours run out with an admin page open, Turbo can't follow the redirect to Cloudflare's login, which is on another domain. A Stimulus controller in the admin layout reloads the page on `turbo:fetch-request-error`, so the browser passes through Cloudflare's code page and back, but unsaved form input is lost.
- The login rate limit (10 attempts per 3 minutes per IP) only matters if Access fails or is misconfigured. It keys on `request.remote_ip`, which must be the visitor's address behind Cloudflare, the tunnel and kamal-proxy.
- The Access application covers only `/admin` and the paths under it: the public CV stays open. The app's login cookie still has the path `/`, so public pages can recognise the Owner later.
- Access is configured in the Cloudflare dashboard, not in this repository; a check after each release that changes it (`curl -I https://shchetkov.dev/admin` gets Cloudflare's login, not the app) is the only test.
