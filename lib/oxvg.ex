defmodule Oxvg do
  @moduledoc """
  Optimizes SVG binaries with OXVG.

  Jobs inherit from a preset unless they use OXVG defaults, have explicit
  configuration, or are disabled.
  """

  alias Oxvg.{Config, Error, Native}

  @type preset :: :default | :safe | :none
  @type job_name :: atom() | String.t()
  @type job_config :: :default | :disable | term()
  @type reason :: Error.t()

  @doc """
  Optimizes an SVG binary.

  Returns `{:ok, output}` on success or `{:error, %Oxvg.Error{}}` with a
  stable reason and optional input path.
  """
  @spec optimize(term(), term()) :: {:ok, binary()} | {:error, reason()}
  def optimize(source, opts \\ [])

  def optimize(source, opts) when is_binary(source) do
    with {:ok, {preset, default_jobs, configured_jobs, disabled_jobs}} <-
           Config.prepare(opts) do
      source
      |> Native.optimize(preset, default_jobs, configured_jobs, disabled_jobs)
      |> normalize_native_result()
    end
  end

  def optimize(source, _opts) do
    {:error,
     %Error{
       stage: :config,
       reason: :invalid_source,
       message: "source must be a binary",
       path: [:source],
       value: source
     }}
  end

  @doc """
  Optimizes an SVG binary and returns the output.

  Raises `Oxvg.Error` when configuration or native processing fails.
  """
  @spec optimize!(term(), term()) :: binary()
  def optimize!(source, opts \\ []) do
    case optimize(source, opts) do
      {:ok, output} -> output
      {:error, %Error{} = error} -> raise error
    end
  end

  defp normalize_native_result({:ok, output}), do: {:ok, output}

  defp normalize_native_result({:error, {:config, message}}),
    do: native_error(:config, :invalid_configuration, message)

  defp normalize_native_result({:error, {:parse, message}}),
    do: native_error(:parse, :invalid_svg, message)

  defp normalize_native_result({:error, {:optimize, message}}),
    do: native_error(:optimize, :optimization_failed, message)

  defp normalize_native_result({:error, {:serialize, message}}),
    do: native_error(:serialize, :serialization_failed, message)

  defp native_error(stage, reason, message) do
    {:error, %Error{stage: stage, reason: reason, message: message, path: nil, value: nil}}
  end
end
