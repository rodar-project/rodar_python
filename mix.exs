defmodule RodarPython.MixProject do
  use Mix.Project

  def project do
    [
      app: :rodar_python,
      version: "0.1.0-dev",
      elixir: "~> 1.16",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: "Python script engine for the Rodar BPMN execution engine",
      package: package()
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:rodar, path: "../rodar"},
      {:erlport, "~> 0.11"}
    ]
  end

  defp package do
    [
      licenses: ["Apache-2.0"],
      links: %{"GitHub" => "https://github.com/rodar-project/rodar_python"}
    ]
  end
end
