# Gettext PO Audit

> Translation catalogs ship with fuzzy entries, missing plural forms, broken interpolations, and duplicate msgids hidden among hundreds of strings. This Mix-free-dependency Elixir escript parses Gettext .po files, checks them against configurable plural rules, and fails CI with actionable file-and-line diagnostics.

**Stack:** Elixir

**Status:** v0.8.0 development checkpoint (2021-02-06)

## Recent checkpoints
- v0.3.0 (2020-01-30): clarify Parse singular PO entries and quoted msgstr values implementation notes in DEVLOG
- v0.4.0 (2020-07-13): Parse singular PO entries and quoted msgstr values
- v0.5.0 (2020-07-16): capture Decode PO escapes and append quoted continuation lines implementation notes in DEVLOG
- v0.6.0 (2021-01-25): Decode PO escapes and append quoted continuation lines
- v0.7.0 (2021-01-29): prepare Support plural forms, msgctxt scopes, flags, and references implementation notes in DEVLOG
- v0.8.0 (2021-02-06): polish Support plural forms, msgctxt scopes, flags, and references implementation notes in DEVLOG

## Next milestone
- v0.9.0: Support plural forms, msgctxt scopes, flags, and references
