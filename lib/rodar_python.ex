defmodule RodarPython do
  @moduledoc """
  Python script engine adapter for Rodar.

  Enables Python scripts in BPMN ScriptTask elements by implementing the
  `Rodar.Expression.ScriptEngine` behaviour via [Erlport](https://github.com/erlport/erlport).

  ## Registration

  Register the engine at application startup:

      Rodar.Expression.ScriptRegistry.register("python", RodarPython.Engine)

  Then use `scriptFormat="python"` in your BPMN diagrams:

      <scriptTask id="task1" name="Python Task" scriptFormat="python">
        <script>result = data["count"] + 1</script>
      </scriptTask>
  """
end
