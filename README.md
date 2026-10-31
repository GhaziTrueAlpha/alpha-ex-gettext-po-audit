# Gettext PO Audit

> Translation catalogs ship with fuzzy entries, missing plural forms, broken interpolations, and duplicate msgids hidden among hundreds of strings. This Mix-free-dependency Elixir escript parses Gettext .po files, checks them against configurable plural rules, and fails CI with actionable file-and-line diagnostics.

**Stack:** Elixir

**Status:** v0.20.0 development checkpoint (2026-10-31)

## Recent checkpoints
- v0.15.0 (2023-08-08): Add text and JSON reporters with CI exit codes
- v0.16.0 (2023-08-10): expand Detect duplicate msgids within identical msgctxt scopes implementation notes in DEVLOG
- v0.17.0 (2025-07-10): Detect duplicate msgids within identical msgctxt scopes
- v0.18.0 (2026-09-05): Add ExUnit coverage for PO parsing and audit findings
- v0.19.0 (2026-10-23): Read nplurals from Plural-Forms and enforce the configured count
- v0.20.0 (2026-10-31): refine Reject unknown escapes and malformed directives with line diagnostics implementation notes in DEVLOG

## Next milestone
- v0.21.0: Reject unknown escapes and malformed directives with line diagnostics
