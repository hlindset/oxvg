defmodule Oxvg.Config do
  @moduledoc false

  alias Oxvg.Error

  @acronyms %{"svg" => "SVG", "xml" => "XML", "ns" => "NS", "xmlns" => "XMLNS"}
  @min_json_integer -9_223_372_036_854_775_808
  @max_json_integer 18_446_744_073_709_551_615
  @options [:preset, :jobs]
  @presets [:default, :safe, :none]

  @spec prepare(term()) ::
          {:ok, {atom(), [String.t()], map(), [String.t()]}} | {:error, Error.t()}
  def prepare(opts) do
    with :ok <- validate_options(opts),
         preset <- Keyword.get(opts, :preset, :default),
         :ok <- validate_preset(preset),
         jobs <- Keyword.get(opts, :jobs, %{}),
         :ok <- validate_jobs(jobs),
         {:ok, {defaults, configured, disabled}} <- normalize_jobs(jobs) do
      {:ok, {preset, defaults, configured, disabled}}
    end
  end

  defp validate_options(opts) when is_list(opts) do
    case Keyword.keyword?(opts) do
      true -> validate_option_keys(opts)
      false -> config_error(:invalid_options, "options must be a keyword list", nil, opts)
    end
  end

  defp validate_options(opts),
    do: config_error(:invalid_options, "options must be a keyword list", nil, opts)

  defp validate_option_keys(options) do
    case Enum.find(options, fn {key, _value} -> key not in @options end) do
      nil ->
        :ok

      {key, value} ->
        config_error(:unknown_option, "unknown option: #{inspect(key)}", [key], value)
    end
  end

  defp validate_preset(preset) when preset in @presets, do: :ok

  defp validate_preset(preset),
    do: config_error(:invalid_preset, "invalid preset: #{inspect(preset)}", [:preset], preset)

  defp validate_jobs(jobs) when is_map(jobs), do: :ok

  defp validate_jobs(jobs),
    do: config_error(:invalid_jobs, "jobs must be a map, got: #{inspect(jobs)}", [:jobs], jobs)

  defp normalize_jobs(jobs) do
    initial = {[], %{}, [], %{}}

    case Enum.reduce_while(ordered_entries(jobs), {:ok, initial}, fn entry, {:ok, acc} ->
           case normalize_job_entry(entry, acc, [:jobs]) do
             {:ok, next_acc} -> {:cont, {:ok, next_acc}}
             {:error, _reason} = error -> {:halt, error}
           end
         end) do
      {:ok, {defaults, configured, disabled, _seen}} ->
        {:ok, {Enum.sort(defaults), configured, Enum.sort(disabled)}}

      {:error, _reason} = error ->
        error
    end
  end

  defp normalize_job_entry({key, value}, {defaults, configured, disabled, seen}, path) do
    key_path = path ++ [key]

    with {:ok, normalized_key} <- normalize_key(key, key_path),
         :ok <- ensure_unique_key(seen, normalized_key, key_path, key),
         {:ok, next_acc} <-
           classify_job(normalized_key, value, key_path, {defaults, configured, disabled, seen}) do
      {:ok, next_acc}
    end
  end

  defp classify_job(key, :default, _path, {defaults, configured, disabled, seen}) do
    {:ok, {[key | defaults], configured, disabled, Map.put(seen, key, true)}}
  end

  defp classify_job(key, :disable, _path, {defaults, configured, disabled, seen}) do
    {:ok, {defaults, configured, [key | disabled], Map.put(seen, key, true)}}
  end

  defp classify_job(key, value, path, {defaults, configured, disabled, seen}) do
    with {:ok, normalized_value} <- normalize_value(value, path) do
      {:ok,
       {defaults, Map.put(configured, key, normalized_value), disabled, Map.put(seen, key, true)}}
    end
  end

  defp normalize_value(value, path) when is_binary(value),
    do: normalize_binary(value, :invalid_value, "configuration value", path)

  defp normalize_value(value, _path)
       when is_integer(value) and value >= @min_json_integer and value <= @max_json_integer,
       do: {:ok, value}

  defp normalize_value(value, path) when is_integer(value),
    do:
      config_error(:invalid_value, "configuration integer is outside the JSON range", path, value)

  defp normalize_value(value, _path) when is_float(value) or is_boolean(value) or is_nil(value),
    do: {:ok, value}

  defp normalize_value(value, path) when is_list(value), do: normalize_list(value, path)
  defp normalize_value(value, path) when is_map(value), do: normalize_map(value, path)

  defp normalize_value(value, path),
    do:
      config_error(
        :invalid_value,
        "unsupported configuration value: #{inspect(value)}",
        path,
        value
      )

  defp normalize_list(list, path), do: normalize_list(list, list, path, [], 0)

  defp normalize_list([], _original, _path, acc, _index), do: {:ok, Enum.reverse(acc)}

  defp normalize_list([value | rest], original, path, acc, index) do
    with {:ok, normalized} <- normalize_value(value, path ++ [index]) do
      normalize_list(rest, original, path, [normalized | acc], index + 1)
    end
  end

  defp normalize_list(_improper_tail, original, path, _acc, _index),
    do: config_error(:invalid_value, "configuration lists must be proper lists", path, original)

  defp normalize_map(map, path) do
    case Enum.reduce_while(ordered_entries(map), {:ok, %{}}, fn {key, value}, {:ok, acc} ->
           key_path = path ++ [key]

           with {:ok, normalized_key} <- normalize_key(key, key_path),
                :ok <- ensure_unique_key(acc, normalized_key, key_path, key),
                {:ok, normalized_value} <- normalize_value(value, key_path) do
             {:cont, {:ok, Map.put(acc, normalized_key, normalized_value)}}
           else
             {:error, _reason} = error -> {:halt, error}
           end
         end) do
      {:ok, normalized} -> {:ok, normalized}
      {:error, _reason} = error -> error
    end
  end

  defp normalize_key(key, path) when is_binary(key),
    do: normalize_binary(key, :invalid_key, "configuration key", path)

  defp normalize_key(key, _path) when is_atom(key), do: {:ok, normalize_atom_key(key)}

  defp normalize_key(key, path),
    do: config_error(:invalid_key, "unsupported configuration key: #{inspect(key)}", path, key)

  defp normalize_atom_key(key) do
    [first | rest] = key |> Atom.to_string() |> String.split("_")

    [String.downcase(first) | Enum.map(rest, &normalize_key_segment/1)]
    |> Enum.join()
  end

  defp normalize_key_segment(segment) do
    Map.get(@acronyms, String.downcase(segment), String.capitalize(segment))
  end

  defp normalize_binary(binary, reason, kind, path) do
    case String.valid?(binary) do
      true -> {:ok, binary}
      false -> config_error(reason, "#{kind} must be valid UTF-8", path, binary)
    end
  end

  defp ensure_unique_key(map, key, path, value) do
    case Map.has_key?(map, key) do
      true ->
        config_error(
          :key_collision,
          "normalized configuration key collision: #{inspect(key)}",
          path,
          value
        )

      false ->
        :ok
    end
  end

  defp ordered_entries(map), do: Enum.sort_by(map, fn {key, _value} -> inspect(key) end)

  defp config_error(reason, message, path, value) do
    {:error, %Error{stage: :config, reason: reason, message: message, path: path, value: value}}
  end
end
