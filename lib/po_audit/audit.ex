defmodule PoAudit.Audit do
  @moduledoc false

  @placeholder_regex ~r/%(?:\{[A-Za-z0-9_]+\}|(?:\d+\$)?[-+0# ]*\d*(?:\.\d+)?[sdif])/

  def audit(parsed) do
    parse_issues =
      Enum.map(parsed.errors, fn err ->
        %{line: err.line, severity: :error, rule: "parse-error", message: err.message}
      end)

    entry_issues = Enum.flat_map(parsed.entries, fn entry -> entry_issues(entry, parsed.nplurals) end)
    (parse_issues ++ entry_issues) |> Enum.sort_by(fn issue -> {issue.line, issue.rule} end)
  end

  def placeholders(text) do
    cleaned = String.replace(text, "%%", "")

    @placeholder_regex
    |> Regex.scan(cleaned)
    |> List.flatten()
    |> MapSet.new()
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
        singular_issues(entry)
      else
        plural_form_issues(entry, nplurals)
      end

    fuzzy ++ translation
  end

  defp singular_issues(entry) do
    translation = entry.msgstr || ""

    if String.trim(translation) == "" do
      [issue(entry, :error, "missing-translation", "missing translation")]
    else
      placeholder_issues(entry, [translation], [entry.msgid], nil)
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

    mismatches =
      Enum.flat_map(expected, fn index ->
        translation = Map.get(entry.msgstr_plural, index, "")
        source = if index == 0, do: entry.msgid, else: entry.msgid_plural || entry.msgid

        if String.trim(translation) == "" do
          []
        else
          placeholder_issues(entry, [translation], [source], "msgstr[#{index}]")
        end
      end)

    missing ++ extra ++ mismatches
  end

  defp placeholder_issues(entry, translations, sources, label) do
    source_placeholders =
      sources
      |> Enum.flat_map(&MapSet.to_list(placeholders(&1)))
      |> MapSet.new()

    Enum.flat_map(translations, fn translation ->
      target_placeholders = placeholders(translation)

      if MapSet.equal?(source_placeholders, target_placeholders) do
        []
      else
        missing =
          source_placeholders
          |> MapSet.difference(target_placeholders)
          |> MapSet.to_list()
          |> Enum.sort()
          |> Enum.join(", ")

        extra =
          target_placeholders
          |> MapSet.difference(source_placeholders)
          |> MapSet.to_list()
          |> Enum.sort()
          |> Enum.join(", ")

        details =
          [
            if(missing != "", do: "missing " <> missing),
            if(extra != "", do: "extra " <> extra)
          ]
          |> Enum.reject(&(&1 == nil))
          |> Enum.join("; ")

        suffix = if label == nil, do: "", else: " in " <> label
        [issue(entry, :error, "placeholder-mismatch", "placeholder mismatch" <> suffix <> ": " <> details)]
      end
    end)
  end

  defp issue(entry, severity, rule, message) do
    %{line: entry.line, severity: severity, rule: rule, message: message}
  end
end
