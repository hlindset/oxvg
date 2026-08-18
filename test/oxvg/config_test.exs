defmodule Oxvg.ConfigTest do
  use ExUnit.Case, async: true

  alias Oxvg.Error

  test "uses the default preset and no jobs by default" do
    assert {:ok, {:default, [], %{}, []}} = Oxvg.Config.prepare([])
  end

  test "normalizes job names and separates default, configured, and disabled jobs" do
    assert {:ok,
            {:none, ["removeComments"], %{"prefixIds" => %{"prefix" => "icon"}}, ["removeXMLNS"]}} =
             Oxvg.Config.prepare(
               preset: :none,
               jobs: %{
                 remove_comments: :default,
                 prefix_ids: %{prefix: "icon"},
                 remove_xmlns: :disable
               }
             )
  end

  test "preserves false as an explicit job configuration" do
    assert {:ok, {:default, [], %{"prefixIds" => %{"prefixClassNames" => false}}, []}} =
             Oxvg.Config.prepare(jobs: %{"prefixIds" => %{"prefixClassNames" => false}})
  end

  test "preserves integers at the JSON transport boundaries" do
    assert {:ok,
            {:default, [],
             %{
               "prefixIds" => %{
                 "minimum" => -9_223_372_036_854_775_808,
                 "maximum" => 18_446_744_073_709_551_615
               }
             }, []}} =
             Oxvg.Config.prepare(
               jobs: %{
                 prefix_ids: %{
                   minimum: -9_223_372_036_854_775_808,
                   maximum: 18_446_744_073_709_551_615
                 }
               }
             )
  end

  test "rejects integers beyond the JSON transport boundaries" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_value,
              path: [:jobs, :prefix_ids, :prefix],
              value: -9_223_372_036_854_775_809,
              message: below_message
            }} =
             Oxvg.Config.prepare(jobs: %{prefix_ids: %{prefix: -9_223_372_036_854_775_809}})

    assert below_message =~ "integer"

    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_value,
              path: [:jobs, :prefix_ids, :prefix],
              value: 18_446_744_073_709_551_616,
              message: above_message
            }} =
             Oxvg.Config.prepare(jobs: %{prefix_ids: %{prefix: 18_446_744_073_709_551_616}})

    assert above_message =~ "integer"
  end

  test "rejects a non-keyword options value" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_options,
              path: nil,
              value: %{},
              message: message
            }} =
             Oxvg.Config.prepare(%{})

    assert is_binary(message)
  end

  test "rejects unknown options" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :unknown_option,
              path: [:unknown],
              value: true,
              message: message
            }} = Oxvg.Config.prepare(unknown: true)

    assert is_binary(message)
  end

  test "rejects an invalid preset" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_preset,
              path: [:preset],
              value: :unsafe,
              message: message
            }} = Oxvg.Config.prepare(preset: :unsafe)

    assert is_binary(message)
  end

  test "rejects a non-map jobs value" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_jobs,
              path: [:jobs],
              value: [],
              message: message
            }} =
             Oxvg.Config.prepare(jobs: [])

    assert is_binary(message)
  end

  test "rejects a non-atom and non-binary job key" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_key,
              path: [:jobs, 1],
              value: 1,
              message: message
            }} =
             Oxvg.Config.prepare(jobs: %{1 => true})

    assert is_binary(message)
  end

  test "rejects unsupported atom configuration values recursively" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_value,
              path: [:jobs, :prefix_ids, :prefix],
              value: :icon,
              message: message
            }} =
             Oxvg.Config.prepare(jobs: %{prefix_ids: %{prefix: :icon}})

    assert is_binary(message)
  end

  test "rejects normalized key collisions" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :key_collision,
              path: [:jobs, :prefix_ids],
              value: :prefix_ids,
              message: message
            }} =
             Oxvg.Config.prepare(jobs: %{"prefixIds" => false, prefix_ids: true})

    assert is_binary(message)
  end
end
