defmodule PoAudit.CLI do
  @moduledoc false
  alias PoAudit.Audit

  @switches [strict: :boolean, json: :boolean, help: :boolean]

  def main(args) do
    {output, code} = run(args)
    IO.write(output)
    if code != 0, do: System.halt(code)
  end

  def run(args) do
    {opts, files, invalid} = OptionParser.parse(args, strict: @switches, aliases: [h: :help])

    cond do
      opts[:help] ->
        {usage(), 0}

      invalid != [] ->
        {error("invalid option(s): " <> inspect(invalid)) <> usage(), 2}

      files == [] ->
        {error("no PO files supplied") <> usage(), 2}

      true ->
        results = Enum.map(files, &audit_file/1)

        case Enum.find(results, &Map.has_key?(&1, :read_error)) do
          %{file: file, read_error: message} ->
            {error("cannot read #{file}: #{message}"), 2}

          nil ->
            strict = opts[:strict] == true

            output =
              if opts[:json] do
                Audit.format_json(results)
              else
                issues = Enum.flat_map(results, & &1.issues)
                counts = Audit.summary(issues)
                detail = Enum.map_join(results, "", fn result -> Audit.format_text(result.issues, result.file) end)
                mode = if strict, do: " (strict)", else: ""

                detail <>
                  "Summary: #{length(results)} file(s), #{counts.errors} error(s), #{counts.warnings} warning(s)#{mode}\n"
              end

            {output, exit_code(results, strict)}
        end
    end
  end

  defp audit_file(path) do
    case File.read(path) do
      {:ok, content} ->
        %{file: path, issues: content |> PoAudit.parse() |> Audit.audit()}

      {:error, reason} ->
        %{file: path, read_error: to_string(:file.format_error(reason))}
    end
  end

  defp exit_code(results, strict) do
    issues = Enum.flat_map(results, & &1.issues)
    errors = Enum.count(issues, &(&1.severity == :error))
    warnings = length(issues) - errors
    if errors > 0 or (strict and warnings > 0), do: 1, else: 0
  end

  defp error(message), do: "error: " <> message <> "\n"

  defp usage do
    """
    po-audit - lint Gettext .po catalogs before shipping translations

    Usage: po_audit [--json] [--strict] FILE...

    Checks:
      missing translations, fuzzy flags, plural form completeness,
      interpolation placeholder parity, duplicate msgids, and malformed PO syntax

    Options:
      --json      emit a JSON report with per-file issues
      --strict    treat warnings (fuzzy entries) as failures
      --help      show this help

    Exit codes: 0 clean, 1 errors or strict warnings, 2 usage or read error
    """
  end
end
