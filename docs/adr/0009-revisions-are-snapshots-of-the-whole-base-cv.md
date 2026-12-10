# Revisions are snapshots of the whole Base CV

Every time the Owner saves a change to the Base CV, the app records a Revision: a snapshot of all Base CV content, not only the changed record. Restoring a Revision brings the whole CV back to that moment and is itself recorded as a new Revision, so a restore can be undone too. The CV reads as one document, so rolling back one edit must never produce a combination of sections that never existed together. The snapshots live in one table written by the app's own code, with no versioning gem. All Revisions are kept.

## Considered Options

- **Per-record history** (`paper_trail` or an audit table per model): finer undo, one record at a time. But restoring an old Profile after Experience has changed builds a CV nobody ever saw, and the restore would need a gem and a hook on every model.
- **No history, Litestream only:** restores the whole database to a point in the last 7 days, but only by the restore drill, a server-side operation. That's too heavy to undo a typo, and it would also roll back unrelated data such as Variants and visit stats.

## Consequences

- Each Base CV section that moves into the database must be added to the snapshot and to the restore, or a restore silently skips it. A spec checks a save and restore round trip across every section.
- A snapshot written by an older schema must still restore after a migration: the restore code maps old snapshots forward, or a migration rewrites the stored snapshots.
- Variants have no Revisions. A restore changes the Base CV under every Variant, which is consistent with Variants being described as changes to it.
