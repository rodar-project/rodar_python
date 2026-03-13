defmodule RodarPython.Engine do
  @moduledoc """
  Core engine implementing `Rodar.Expression.ScriptEngine` for Python.

  Will use Erlport to evaluate Python scripts in an external interpreter process.
  The BPMN process data map is serialized as JSON, injected into the Python
  namespace, the script executes, and the result is converted back to an Elixir term.

  ## Planned Execution Flow

  1. A Python interpreter is started (or borrowed from a pool) via Erlport
  2. The `bindings` map is JSON-encoded and injected as the `data` variable
  3. The script runs with a configurable timeout
  4. The `result` variable is read back and decoded to an Elixir term
  5. Errors at any stage are caught and returned as `{:error, reason}`

  ## Return Values

    * `{:ok, value}` — the decoded result value
    * `{:error, reason}` — a human-readable error string

  ## Status

  Not yet implemented — `eval/2` currently returns `{:error, :not_implemented}`.
  """

  @behaviour Rodar.Expression.ScriptEngine

  @doc """
  Evaluate a Python script with the given bindings.

  The `bindings` map will be injected as the `data` variable in the Python
  namespace. The script should assign its output to a `result` variable.

  Returns `{:ok, result}` with the decoded Python result, or
  `{:error, reason}` for errors.

  ## Examples

  Once implemented:

      RodarPython.Engine.eval("result = data['count'] + 1", %{"count" => 5})
      #=> {:ok, 6}

  Currently returns:

      iex> RodarPython.Engine.eval("result = 1 + 2", %{})
      {:error, :not_implemented}
  """
  @impl true
  @spec eval(String.t(), map()) :: {:ok, any()} | {:error, any()}
  def eval(_script, _bindings) do
    {:error, :not_implemented}
  end
end
