# SQLite is the production database

The CV app stores everything in SQLite files on a persistent Docker volume: the content database, plus separate databases for Solid Cache and Solid Queue (Solid Cable was dropped in 0.4.0 with Action Cable, #57). One admin writes and everyone else reads, and the data stays in the megabytes, so an in-process database is fast enough, and nothing about this workload needs a database server. Litestream copies every change to Cloudflare R2 within about a second, which is both the backup and the way to move to a new server: `litestream restore`, `kamal setup`, update DNS. Running Rails 8's Solid stack on SQLite, with no Redis and no Postgres, is also one of the things this project is meant to teach.

## Considered Options

- **PostgreSQL as a Kamal accessory**: richer types (`jsonb`, arrays) and the database most employers use, but it adds a server to secure, password-protect and upgrade between major versions, and backups as good as Litestream's need WAL-G or pgBackRest. It solves no problem this app has. Reconsidered and rejected again on 2026-12-05, before any models existed.
- **A managed Postgres service**: no upgrades to run, but it costs more than the $100-a-year budget allows and adds network latency to every query.

## Consequences

The app can run on only one server, which a personal CV site never outgrows. Changing a column means Rails rebuilds the table, and SQLite checks types less strictly than Postgres, so model validations carry more of the load. Future Services (ADR 0001) choose their own databases; if they need Postgres, it runs for them and the CV app does not have to use it. Revisit this decision if the app ever needs more than one server or many writers at once.
