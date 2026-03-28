defmodule RodarPython.Engine do
  @moduledoc """
  Core engine implementing `Rodar.Expression.ScriptEngine` for Python.

  This module is the single integration point between the Rodar BPMN engine and
  Python script execution. It is registered in `Rodar.Expression.ScriptRegistry`
  under the `"python"` language key and called by `Rodar.Activity.Task.Script`
  whenever a ScriptTask specifies `scriptFormat="python"`.

  ## How It Works

  Uses [Erlport](https://github.com/erlport/erlport) to evaluate Python scripts
  in an external interpreter process. The BPMN process data map is serialized as
  JSON, injected into the Python namespace as the `data` variable, the script
  executes, and the `result` variable is read back and decoded to an Elixir term.

  ## Execution Flow

  1. A Python interpreter is started (or borrowed from a pool) via Erlport
  2. The `bindings` map is JSON-encoded and injected as the `data` variable
  3. The script runs with a configurable timeout
  4. The `result` variable is read back and decoded to an Elixir term
  5. Errors at any stage are caught and returned as `{:error, reason}`

  ## Return Values

  - `{:ok, value}` — the decoded result value
  - `{:error, reason}` — a human-readable error string

  ## Configuration

  The following application environment keys are supported under `:rodar_python`:

  | Key | Type | Default | Description |
  |---|---|---|---|
  | `:timeout` | integer | `5_000` | Max execution time in milliseconds |
  | `:sandbox` | boolean | `true` | Enable RestrictedPython sandboxing |
  | `:allowed_imports` | list | `["math", "json"]` | Python modules allowed in sandbox mode |
  | `:pool_size` | integer | `5` | Number of persistent Python interpreters |

  ## Examples

  Register the engine, then evaluate scripts:

      Rodar.Expression.ScriptRegistry.register("python", RodarPython.Engine)

      # Simple arithmetic
      {:ok, 6} = RodarPython.Engine.eval(
        "result = data['count'] + 1",
        %{"count" => 5}
      )

      # String manipulation
      {:ok, "HELLO"} = RodarPython.Engine.eval(
        "result = data['name'].upper()",
        %{"name" => "hello"}
      )

      # Using allowed imports
      {:ok, 4.0} = RodarPython.Engine.eval(
        \"\"\"
        import math
        result = math.sqrt(data['value'])
        \"\"\",
        %{"value" => 16}
      )

  ## Status

  Not yet implemented — `eval/2` currently returns `{:error, :not_implemented}`.

  ## See Also

  - `RodarPython` — top-level module with overview documentation
  - `Rodar.Expression.ScriptEngine` — behaviour definition
  - `Rodar.Expression.ScriptRegistry` — runtime engine registration
  - [Architecture guide](guides/architecture.md) — detailed runtime design
  - [Data Marshalling guide](guides/data_marshalling.md) — type conversion details
  - [Sandboxing guide](guides/sandboxing.md) — security considerations
  """

  @behaviour Rodar.Expression.ScriptEngine

  @doc """
  Evaluate a Python script with the given bindings.

  The `bindings` map is injected as the `data` variable in the Python
  namespace. The script should assign its output to a `result` variable,
  which is decoded and returned as `{:ok, result}`.

  ## Parameters

  - `script` — Python source code as a string. May contain multiple
    statements; the last assigned value of `result` is returned.
  - `bindings` — a map of process data. Keys must be strings. Values must
    be JSON-serializable (see the [Data Marshalling guide](guides/data_marshalling.md)).

  ## Return Values

  - `{:ok, result}` — the decoded Python `result` variable
  - `{:error, :not_implemented}` — current stub response
  - `{:error, reason}` — error string describing what went wrong

  ## Examples

  Once implemented:

      iex> RodarPython.Engine.eval("result = data['x'] + data['y']", %{"x" => 1, "y" => 2})
      {:ok, 3}

      iex> RodarPython.Engine.eval("result = [x * 2 for x in data['items']]", %{"items" => [1, 2, 3]})
      {:ok, [2, 4, 6]}

      iex> RodarPython.Engine.eval("undefined_var", %{})
      {:error, "Python error: NameError: name 'undefined_var' is not defined"}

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
