# Translations are explicit `_en` and `_pl` columns

Translated content (titles, descriptions, summaries) is stored as one column per language, such as `title_en` and `title_pl`, read through a small hand-written concern that picks the current locale and falls back to English when the Polish value is blank. The site has exactly two fixed languages, so this avoids a translation gem and keeps the data plain and easy to export, and the admin forms show both languages side by side with ordinary fields.

## Considered Options

- **Mobility or Globalize** (a gem with translation tables): more flexible, but extra dependency and indirection for two languages that will not change.
- **A JSON column per field** (`{"en": ..., "pl": ...}`): one column instead of two, but harder to validate, query and build forms for.

## Consequences

Adding a third language means a migration across every translated table and an update to the concern and forms. Revisit this decision if a third language is ever planned.
