defmodule PoAudit.Audit do
  @moduledoc false

  def audit(parsed) do
    parse_issues =
      Enum.map(parsed.errors, fn err ->
        %{line: err.line, severity: :error, rule: "parse-error", message: err.message}
      end)

    entry_issues = Enum.flat_map(parsed.entries, fn entry -> entry_issues(entry, parsed.nplurals) end)
    (parse_issues ++ entry_issues) |> Enum.sort_by(fn issue -> {issue.line, issue.rule} end)
  end

  defp entry_issues(entry, nplurals) do
    fuzzy =
      if "fuzzy" in entry.flags do
        [issue(entry, :warning, "fuzzy", "fuzzy flag requires review")]
      else
        []
      end

    translation =
      if entry.msgid_plural == nil do
        missing_translation_issues(entry)
      else
        plural_form_issues(entry, nplurals)
      end

    fuzzy ++ translation
  end

  defp missing_translation_issues(entry) do
    translation = entry.msgstr || ""

    if String.trim(translation) == "" do
      [issue(entry, :error, "missing-translation", "missing translation")]
    else
      []
    end
  end

  defp plural_form_issues(entry, nplurals) do
    expected = Enum.to_list(0..(nplurals - 1))

    missing =
      for index <- expected, String.trim(Map.get(entry.msgstr_plural, index, "")) == "" do
        issue(entry, :error, "plural-forms", "missing plural form msgstr[#{index}] (nplurals=#{nplurals})")
      end

    extra =
      entry.msgstr_plural
      |> Map.keys()
      |> Enum.reject(&(&1 in expected))
      |> Enum.sort()
      |> Enum.map(fn index ->
        issue(entry, :error, "plural-forms", "unexpected plural form msgstr[#{index}] (nplurals=#{nplurals})")
      end)

    missing ++ extra
  end

  defp issue(entry, severity, rule, message) do
    %{line: entry.line, severity: severity, rule: rule, message: message}
  end
end
