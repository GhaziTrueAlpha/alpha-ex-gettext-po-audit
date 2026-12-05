defmodule PoAudit.MixProject do
  use Mix.Project

  def project do
    [
      app: :po_audit,
      version: "1.0.0",
      elixir: "~> 1.16",
      start_permanent: Mix.env() == :prod,
      escript: [main_module: PoAudit.CLI],
      deps: []
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end
end
