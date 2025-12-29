defmodule OrderProcessing.MixProject do
  use Mix.Project

  def project do
    [
      app: :order_processing,
      version: "0.1.0",
      elixir: "~> 1.9.4",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {OrderProcessing.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:jason, "~> 1.1"},
      {:amqp, "~> 1.1.0"}
    ]
  end
end