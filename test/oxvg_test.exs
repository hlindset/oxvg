defmodule OxvgTest do
  use ExUnit.Case, async: true

  alias Oxvg.Error

  @comment_svg ~S(<svg xmlns="http://www.w3.org/2000/svg"><!--keep me--><path d="M0 0h1v1z"/></svg>)

  test "uses the default preset when no options are given" do
    assert {:ok, output} = Oxvg.optimize(@comment_svg)
    refute output =~ "<!--keep me-->"
  end

  test "retains comments when no preset or jobs are selected" do
    assert {:ok, output} = Oxvg.optimize(@comment_svg, preset: :none)
    assert output =~ "<!--keep me-->"
  end

  test "accepts the upstream safe preset defaults" do
    scripted_svg = ~S|<svg xmlns="http://www.w3.org/2000/svg"><script>run()</script></svg>|

    assert {:ok, output} = Oxvg.optimize(scripted_svg, preset: :safe)
    assert output =~ "<script>"
  end

  test "maps the safe preset's explicitly enabled precheck failure to optimize" do
    scripted_svg = ~S|<svg xmlns="http://www.w3.org/2000/svg"><script>run()</script></svg>|

    assert {:error,
            %Error{
              stage: :optimize,
              reason: :optimization_failed,
              path: nil,
              value: nil,
              message: message
            }} =
             Oxvg.optimize(scripted_svg,
               preset: :safe,
               jobs: %{precheck: %{preclean_checks: true}}
             )

    assert message =~ "scripting"
  end

  test "enables a default-configured job without a preset" do
    assert {:ok, output} =
             Oxvg.optimize(@comment_svg,
               preset: :none,
               jobs: %{remove_comments: :default}
             )

    refute output =~ "<!--keep me-->"
  end

  test "disables a job inherited from the default preset" do
    assert {:ok, output} =
             Oxvg.optimize(@comment_svg, jobs: %{remove_comments: :disable})

    assert output =~ "<!--keep me-->"
  end

  test "prefixes an ID and rewrites its reference with explicit configuration" do
    svg = """
    <svg xmlns="http://www.w3.org/2000/svg">
      <defs><linearGradient id="paint"/></defs>
      <rect fill="url(#paint)"/>
    </svg>
    """

    assert {:ok, output} =
             Oxvg.optimize(svg,
               preset: :none,
               jobs: %{prefix_ids: %{prefix: "icon", delim: "-"}}
             )

    assert output =~ ~s(id="icon-paint")
    assert output =~ "url(#icon-paint)"
  end

  test "normalizes snake_case atom keys like exact camelCase binary keys" do
    svg = ~S(<svg xmlns="http://www.w3.org/2000/svg"><path id="shape"/></svg>)

    assert {:ok, atom_output} =
             Oxvg.optimize(svg,
               preset: :none,
               jobs: %{prefix_ids: %{prefix: "icon", delim: "-"}}
             )

    assert {:ok, binary_output} =
             Oxvg.optimize(svg,
               preset: :none,
               jobs: %{"prefixIds" => %{"prefix" => "icon", "delim" => "-"}}
             )

    assert atom_output == binary_output
    assert atom_output =~ ~s(id="icon-shape")
  end

  test "returns a config error for an unknown job" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_configuration,
              path: nil,
              value: nil,
              message: message
            }} =
             Oxvg.optimize(@comment_svg, jobs: %{not_a_job: :default})

    assert message =~ "notAJob"
  end

  test "returns a config error for an unknown nested job parameter" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_configuration,
              path: nil,
              value: nil,
              message: message
            }} =
             Oxvg.optimize(@comment_svg,
               jobs: %{prefix_ids: %{prefix: "icon", not_a_parameter: true}}
             )

    assert message =~ "notAParameter"
  end

  test "returns config errors for invalid UTF-8 configuration binaries" do
    invalid_utf8 = <<0xFF>>

    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_value,
              path: [:jobs, :prefix_ids, :prefix],
              value: ^invalid_utf8,
              message: value_message
            }} =
             Oxvg.optimize(@comment_svg,
               jobs: %{prefix_ids: %{prefix: invalid_utf8}}
             )

    assert value_message =~ "UTF-8"

    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_key,
              path: [:jobs, :prefix_ids, ^invalid_utf8],
              value: ^invalid_utf8,
              message: key_message
            }} =
             Oxvg.optimize(@comment_svg,
               jobs: %{prefix_ids: %{invalid_utf8 => true}}
             )

    assert key_message =~ "UTF-8"
  end

  test "returns a config error for an integer outside the JSON range" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_value,
              path: [:jobs, :prefix_ids, :prefix],
              value: 18_446_744_073_709_551_616,
              message: message
            }} =
             Oxvg.optimize(@comment_svg,
               jobs: %{prefix_ids: %{prefix: 18_446_744_073_709_551_616}}
             )

    assert message =~ "integer"
  end

  test "returns a config error for an improper nested list" do
    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_value,
              path: [:jobs, :prefix_ids, :prefix],
              value: ["icon" | :improper_tail],
              message: message
            }} =
             Oxvg.optimize(@comment_svg,
               jobs: %{prefix_ids: %{prefix: ["icon" | :improper_tail]}}
             )

    assert message =~ "proper list"
  end

  test "returns a parse error for malformed XML" do
    assert {:error,
            %Error{stage: :parse, reason: :invalid_svg, path: nil, value: nil, message: message}} =
             Oxvg.optimize("<svg>")

    assert is_binary(message)
    assert message != ""
  end

  test "returns a config error for a non-binary source" do
    source = ["<svg/>"]

    assert {:error,
            %Error{
              stage: :config,
              reason: :invalid_source,
              path: [:source],
              value: ^source,
              message: message
            }} = Oxvg.optimize(source)

    assert message =~ "binary"
  end

  test "optimize! returns optimized output" do
    output = Oxvg.optimize!(@comment_svg, preset: :none)

    assert is_binary(output)
    assert output =~ "<!--keep me-->"
  end

  test "optimize! raises the exact structured error returned by optimize" do
    assert {:error, %Error{} = expected} = Oxvg.optimize("<svg>")

    error = assert_raise Oxvg.Error, fn -> Oxvg.optimize!("<svg>") end

    assert error == expected
    assert error.reason == :invalid_svg
    assert is_binary(error.message)
    assert error.message != ""
    assert Exception.message(error) == "parse: #{error.message}"
  end
end
