# Getting Started

This guide walks you through installing and configuring `rodar_python` to
run Python scripts inside BPMN ScriptTask elements managed by
[Rodar](https://github.com/rodar-project/rodar).

## Prerequisites

- Elixir ~> 1.16
- Python 3.8+ installed and available on `PATH`
- A working [Rodar](https://hexdocs.pm/rodar) project

## Installation

Add `rodar_python` to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:rodar, "~> 1.4"},
    {:rodar_python, "~> 0.1.0"}
  ]
end
```

Then fetch dependencies:

```bash
mix deps.get
```

## Registering the Engine

Register the Python engine at application startup so it is available before
any BPMN process instance executes. Add it to your `Application.start/2`
callback:

```elixir
defmodule MyApp.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # ... your supervision tree
    ]

    # Register the Python engine after the supervision tree starts
    Rodar.Expression.ScriptRegistry.register("python", RodarPython.Engine)

    opts = [strategy: :one_for_one, name: MyApp.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

> #### Registration Timing {: .info}
>
> The `Rodar.Expression.ScriptRegistry` GenServer must already be running
> when you call `register/2`. Since it is started by the `:rodar` application
> (a dependency), it will be available in your `Application.start/2` callback.

## Writing a BPMN Script Task

Use `scriptFormat="python"` in your BPMN XML to route script evaluation to
the Python engine:

```xml
<scriptTask id="calculate_total" name="Calculate Total" scriptFormat="python">
  <script>
result = data["price"] * data["quantity"]
  </script>
</scriptTask>
```

### How it works

1. Rodar encounters the ScriptTask during process execution.
2. The `scriptFormat="python"` attribute tells `Rodar.Activity.Task.Script` to
   look up the `"python"` engine in the `ScriptRegistry`.
3. `RodarPython.Engine.eval/2` is called with the script text and the current
   process data map as bindings.
4. The script runs in a Python interpreter via Erlport. The `data` variable
   contains the process bindings and the script assigns its output to `result`.
5. The result is decoded back to an Elixir term and stored in the process
   context under the `:script_result` key (or a custom key when the task
   specifies `output_variable`).

## Verifying the Setup

You can verify the engine is registered and callable from an IEx session:

```elixir
# Check registration
{:ok, RodarPython.Engine} = Rodar.Expression.ScriptRegistry.lookup("python")

# Evaluate a script (once implemented)
{:ok, 6} = RodarPython.Engine.eval("result = data['count'] + 1", %{"count" => 5})
```

## Next Steps

- [Architecture](architecture.md) — understand the Erlport-based runtime design
- [Data Marshalling](data_marshalling.md) — learn how data flows between BEAM and Python
- [Sandboxing](sandboxing.md) — restrict untrusted scripts for safety
