defmodule Oxvg.Error do
  @moduledoc """
  Error raised by `Oxvg.optimize!/2`.
  """

  defexception [:stage, :reason, :message, :path, :value]

  @type t :: %__MODULE__{
          stage: atom(),
          reason: atom(),
          message: String.t(),
          path: [term()] | nil,
          value: term() | nil
        }

  @impl true
  def message(%__MODULE__{stage: stage, message: message}) do
    "#{stage}: #{message}"
  end
end
