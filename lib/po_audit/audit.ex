defmodule PoAudit.Audit do
  @moduledoc false

  @placeholder_regex ~r/%(?:\{[A-Za-z0-9_]+\}|(?:\d+\$)?[-+0# ]*\d*(?:\.\d+)?[sdif])/

  def audit(parsed) do
    parse_issues =
      Enum.map(parsed.errors, fn err ->
        %{line: err.line, severity: :error, rule: "parse-error", message: err.message}
      end)

    entry_issues = Enum.flat_map(parsed.entries, fn entry -> entry_issues(entry, parsed.nplurals) end)
    duplicate_issues = duplicate_issues(parsed.entries)

    (parse_issues ++ entry_issues ++ duplicate_issues)
    |> Enum.sort_by(fn issue -> {issue.line, issue.rule} end)
  end

  def placeholders(text) do
    cleaned = String.replace(text, "%%", "")

    @placeholder_regex
    |> Regex.scan(cleaned)
    |> List.flatten()
    |> MapSet.new()
  end

  def format_text(issues, source) do
    lines =
      Enum.map(issues, fn issue ->
        "#{source}:#{issue.line}: #{issue.severity}: #{issue.rule}: #{issue.message}"
      end)

    if lines == [], do: "", else: Enum.join(lines, "\n") <> "\n"
  end

  def summary(issues) do
    errors = Enum.count(issues, &(&1.severity == :error))
    %{errors: errors, warnings: length(issues) - errors}
  end

  def format_json(results) do
    payload = %{
      "ok" => Enum.all?(results, fn result -> Enum.all?(result.issues, &(&1.severity != :error)) end),
      "files" =>
        Enum.map(results, fn result ->
          %{"file" => result.file, "issues" => Enum.map(result.issues, &issue_to_map/1)}
        end)
    }

    json_encode(payload) <> "\n"
  end

  def json_encode(value) do
    cond do
      is_nil(value) -> "null"
      is_boolean(value) -> Atom.to_string(value)
      is_integer(value) -> Integer.to_string(value)
      is_binary(value) -> json_string(value)
      is_list(value) -> "[" <> Enum.map_join(value, ",", &json_encode/1) <> "]"
      is_map(value) ->
        entries =
          value
          |> Map.to_list()
          |> Enum.sort_by(fn {key, _item} -> to_string(key) end)
          |> Enum.map(fn {key, item} -> json_string(to_string(key)) <> ":" <> json_encode(item) end)

        "{" <> Enum.join(entries, ",") <> "}"
      true -> "null"
    end
  end

  defp duplicate_issues(entries) do
    {issues, _seen} =
      entries
      |> Enum.sort_by(& &1.line)
      |> Enum.reduce({[], %{}}, fn entry, {acc, seen} ->
        key = {entry.msgctxt, entry.msgid}

        case Map.fetch(seen, key) do
          {:ok, first_line} ->
            message = "duplicate msgid #{inspect(entry.msgid)} (first defined at line #{first_line})"
            {[issue(entry, :error, "duplicate-msgid", message) | acc], seen}

          :error ->
            {acc, Map.put(seen, key, entry.line)}
        end
      end)

    Enum.reverse(issues)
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

  defp issue_to_map(issue) do
    %{
      "line" => issue.line,
      "severity" => Atom.to_string(issue.severity),
      "rule" => issue.rule,
      "message" => issue.message
    }
  end

  defp json_string(value) do
    escaped =
      value
      |> String.replace("\\", "\\\\")
      |> String.replace("\"", "\\\"")
      |> String.replace("\n", "\\n")
      |> String.replace("\r", "\\r")
      |> String.replace("\t", "\\t")

    "\"" <> escaped <> "\""
  end

  defp issue(entry, severity, rule, message) do
    %{line: entry.line, severity: severity, rule: rule, message: message}
  end
end
