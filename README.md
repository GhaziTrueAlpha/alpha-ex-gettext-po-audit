# Gettext PO Audit

> Translation catalogs ship with fuzzy entries, missing plural forms, broken interpolations, and duplicate msgids hidden among hundreds of strings. This Mix-free-dependency Elixir escript parses Gettext .po files, checks them against configurable plural rules, and fails CI with actionable file-and-line diagnostics.

**Stack:** Elixir

**Status:** v0.14.0 development checkpoint (2023-07-03)

## Recent checkpoints
- v0.9.0 (2021-08-20): Support plural forms, msgctxt scopes, flags, and references
- v0.10.0 (2022-01-18): Audit missing translations, fuzzy flags, and plural completeness
- v0.11.0 (2022-01-24): review Compare interpolation placeholders across source and translations implementation notes in DEVLOG
- v0.12.0 (2022-02-08): summarize Compare interpolation placeholders across source and translations implementation notes in DEVLOG
- v0.13.0 (2023-06-23): Compare interpolation placeholders across source and translations
- v0.14.0 (2023-07-03): expand Add text and JSON reporters with CI exit codes implementation notes in DEVLOG

## Next milestone
- v0.15.0: Add text and JSON reporters with CI exit codes
