defmodule PoAuditCLITest do
  use ExUnit.Case, async: true
  alias PoAudit.CLI

  @fixture Path.expand("fixtures/sample.po", __DIR__)

  test "reports fuzzy warnings without failing unless strict" do
    {output, 0} = CLI.run([@fixture])
    assert output =~ "warning: fuzzy"
    assert output =~ "Summary: 1 file(s), 0 error(s), 1 warning(s)"

    {strict_output, 1} = CLI.run(["--strict", @fixture])
    assert strict_output =~ "(strict)"
  end

  test "emits JSON with file and issue metadata" do
    {output, 0} = CLI.run(["--json", @fixture])
    assert output =~ "sample.po"
    assert output =~ "\"rule\":\"fuzzy\""
    assert output =~ "\"ok\":true"
  end

  test "returns usage error when no files are supplied" do
    {output, 2} = CLI.run([])
    assert output =~ "no PO files supplied"
  end
end
