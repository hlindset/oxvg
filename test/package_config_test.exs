defmodule Oxvg.PackageConfigTest do
  use ExUnit.Case, async: true

  @cargo_config Path.expand("../native/oxvg_nif/.cargo/config.toml", __DIR__)
  @release_workflow Path.expand("../.github/workflows/release.yml", __DIR__)

  test "configures both released musl NIF targets as dynamic libraries" do
    cargo_config = File.read!(@cargo_config)
    release_workflow = File.read!(@release_workflow)

    for target <- ["x86_64-unknown-linux-musl", "aarch64-unknown-linux-musl"] do
      assert cargo_config =~ "[target.#{target}]"
      assert release_workflow =~ "target: #{target}"
    end

    assert cargo_config =~ ~s(rustflags = ["-C", "target-feature=-crt-static"])
  end
end
