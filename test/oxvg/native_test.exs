defmodule Oxvg.NativeTest do
  use ExUnit.Case, async: true

  test "loads the native library" do
    assert Oxvg.Native.nif_loaded()
  end
end
