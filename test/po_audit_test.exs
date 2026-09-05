defmodule PoAuditTest do
  use ExUnit.Case, async: true
  alias PoAudit.Audit

  @sample """
  msgid ""
  msgstr ""
  "Language: fr\\n"

  #: lib/greeting.ex:3
  msgid "Hello"
  msgstr "Bonjour"

  #, fuzzy
  msgid "Save"
  msgstr "Enregistrer"

  msgid "One file"
  msgid_plural "%{count} files"
  msgstr[0] "Un fichier"
  msgstr[1] "%{count} fichiers"

  msgctxt "menu"
  msgid "Open"
  msgstr "Ouvrir"

  msgid "Retry"
  msgstr "Réessayer %{name}"
  """

  test "parses header, context, plurals, flags, and references" do
    parsed = PoAudit.parse(@sample)
    assert parsed.errors == []
    assert parsed.header["Language"] == "fr"
    assert length(parsed.entries) == 5

    menu = Enum.find(parsed.entries, &(&1.msgctxt == "menu"))
    assert menu.msgid == "Open"

    plural = Enum.find(parsed.entries, &(&1.msgid == "One file"))
    assert plural.msgid_plural == "%{count} files"
    assert plural.msgstr_plural[1] == "%{count} fichiers"
  end

  test "reports fuzzy flags and placeholder mismatches" do
    issues = @sample |> PoAudit.parse() |> Audit.audit()
    assert Enum.any?(issues, &(&1.rule == "fuzzy" and &1.severity == :warning))
    assert Enum.count(issues, &(&1.rule == "placeholder-mismatch")) == 1
  end

  test "detects missing translations and scoped duplicate msgids" do
    po = """
    msgid "Hello"
    msgstr ""

    msgid "Hello"
    msgstr "Bonjour"

    msgctxt "menu"
    msgid "Hello"
    msgstr "Salut"
    """

    issues = po |> PoAudit.parse() |> Audit.audit()
    assert Enum.any?(issues, &(&1.rule == "missing-translation"))
    assert Enum.count(issues, &(&1.rule == "duplicate-msgid")) == 1
  end

  test "reports missing plural forms for default nplurals" do
    po = """
    msgid "One file"
    msgid_plural "Many files"
    msgstr[0] "Un fichier"
    """

    issues = po |> PoAudit.parse() |> Audit.audit()
    plural_issues = Enum.filter(issues, &(&1.rule == "plural-forms"))
    assert length(plural_issues) == 1
    assert hd(plural_issues).message =~ "msgstr[1]"
  end

  test "decodes continuations and escapes" do
    po = """
    msgid "Hello "
    "world\\n"
    msgstr "Bonjour "
    "le monde\\n"
    """

    assert [entry] = PoAudit.parse(po).entries
    assert entry.msgid == "Hello world\n"
    assert entry.msgstr == "Bonjour le monde\n"
  end

  test "handles percent placeholders and literal percent signs" do
    refute MapSet.equal?(Audit.placeholders("%{count} files for %s"), Audit.placeholders("%{count} fichiers"))
    assert MapSet.equal?(Audit.placeholders("100%% of %{name}"), Audit.placeholders("%{name}"))
  end
end
