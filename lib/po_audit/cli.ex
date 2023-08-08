defmodule PoAudit.CLI do
  @moduledoc false
  alias PoAudit.Audit

  @switches [json: :boolean, help: :boolean]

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
            output =
              if opts[:json] do
                Audit.format_json(results)
              else
                issues = Enum.flat_map(results, & &1.issues)
                counts = Audit.summary(issues)
                detail = Enum.map_join(results, "", fn result -> Audit.format_text(result.issues, result.file) end)

                detail <>
                  "Summary: #{length(results)} file(s), #{counts.errors} error(s), #{counts.warnings} warning(s)\n"
              end

            {output, exit_code(results)}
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

  defp exit_code(results) do
    issues = Enum.flat_map(results, & &1.issues)
    if Enum.any?(issues, &(&1.severity == :error)), do: 1, else: 0
  end

  defp error(message), do: "error: " <> message <> "\n"

  defp usage do
    """
    po-audit - lint Gettext .po catalogs before shipping translations

    Usage: po_audit [--json] FILE...

    Checks:
      missing translations, fuzzy flags, plural form completeness,
      interpolation placeholder parity, and malformed PO syntax

    Options:
      --json      emit a JSON report with per-file issues
      --help      show this help

    Exit codes: 0 clean, 1 errors, 2 usage or read error
    """
  end
end
