defmodule PoAudit.CLI do
  @moduledoc false

  def main(args) do
    {output, code} = run(args)
    IO.write(output)
    if code != 0, do: System.halt(code)
  end

  def run(args) do
    {opts, files, invalid} = OptionParser.parse(args, strict: [help: :boolean], aliases: [h: :help])

    cond do
      opts[:help] -> {usage(), 0}
      invalid != [] -> {"error: invalid option(s): " <> inspect(invalid) <> "\n" <> usage(), 2}
      files == [] -> {"error: no .po files supplied\n" <> usage(), 2}
      true -> {"po-audit: " <> Integer.to_string(length(files)) <> " file(s) queued\n", 0}
    end
  end

  defp usage do
    """
    po-audit - lint Gettext .po catalogs before shipping translations

    Usage: po_audit [--json] FILE...

    Options:
      --help      show this help
    """
  end
end
