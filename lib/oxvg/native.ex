defmodule Oxvg.Native do
  @moduledoc false

  version = Mix.Project.config()[:version]

  use RustlerPrecompiled,
    otp_app: :oxvg,
    crate: "oxvg_nif",
    base_url: "https://github.com/hlindset/oxvg/releases/download/v#{version}",
    version: version,
    force_build:
      System.get_env("OXVG_BUILD") in ["1", "true"] or
        Application.compile_env(:oxvg, :force_build, false),
    nif_versions: ["2.15", "2.16", "2.17"],
    targets: ~w(
      aarch64-apple-darwin
      x86_64-apple-darwin
      x86_64-unknown-linux-gnu
      aarch64-unknown-linux-gnu
      x86_64-unknown-linux-musl
      aarch64-unknown-linux-musl
      x86_64-pc-windows-msvc
    )

  def nif_loaded, do: :erlang.nif_error(:nif_not_loaded)

  def optimize(_source, _preset, _default_jobs, _configured_jobs, _disabled_jobs),
    do: :erlang.nif_error(:nif_not_loaded)
end
