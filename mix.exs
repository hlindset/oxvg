defmodule Oxvg.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/hlindset/oxvg"

  def project do
    [
      app: :oxvg,
      version: @version,
      elixir: "~> 1.18",
      description: "Elixir bindings for the OXVG SVG optimizer",
      deps: deps(),
      docs: docs(),
      package: package()
    ]
  end

  def application, do: []

  defp deps do
    [
      {:rustler_precompiled, "~> 0.9.0"},
      {:rustler, "~> 0.38.0", optional: true},
      {:ex_doc, "~> 0.40.3", only: :dev, runtime: false}
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: ["README.md", "CHANGELOG.md"],
      name: "Oxvg",
      source_ref: "v#{@version}",
      source_url: @source_url
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url},
      files:
        [
          "mix.exs",
          "lib",
          "native/oxvg_nif/src",
          "native/oxvg_nif/.cargo/config.toml",
          "native/oxvg_nif/Cargo.toml",
          "native/oxvg_nif/Cargo.lock",
          "README.md",
          "CHANGELOG.md",
          "LICENSE"
        ] ++ Path.wildcard("checksum-*.exs")
    ]
  end
end
