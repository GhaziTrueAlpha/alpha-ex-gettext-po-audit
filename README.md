# Gettext PO Audit

Translation catalogs ship with fuzzy entries, missing plural forms, broken interpolations, and duplicate msgids hidden among hundreds of strings. This Mix-free-dependency Elixir escript parses Gettext .po files, checks them against configurable plural rules, and fails CI with actionable file-and-line diagnostics.

**Stack:** Elixir  
**Edition:** Public  
**Maintainer:** Alpha Insiders

## Features
- Parses msgctxt, msgid, msgid_plural, msgstr[N], comments, flags, references, continuations, and escapes
- Reads nplurals from Plural-Forms and audits missing translations, fuzzy flags, and plural completeness
- Compares %{name} and printf placeholders across singular and each plural translation
- Detects scoped duplicate msgids and emits text or JSON reports with strict CI exit codes

## Quick start
```bash
mix test ; mix escript.build ; ./po_audit --strict test/fixtures/sample.po ; ./po_audit --json test/fixtures/sample.po
```

## Project layout
- `CHANGELOG.md`
- `LICENSE`
- `README.md`
- `VERSION`
- `docs/DEVLOG.md`
- `lib/po_audit.ex`
- `lib/po_audit/audit.ex`
- `lib/po_audit/cli.ex`
- `mix.exs`
- `test/cli_test.exs`
- `test/fixtures/sample.po`
- `test/po_audit_test.exs`
- `test/test_helper.exs`

## Versioning
This repository follows a versioned commit timeline: each commit in the history records a concrete milestone, starting from 0.1.0 up to v1.0.0. See `CHANGELOG.md` for the full release timeline.

## License
MIT © 2026 Alpha Insiders
