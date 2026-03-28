# Architecture

This guide describes how `rodar_python` integrates with the Rodar BPMN engine
and how Python scripts are executed via Erlport.

## Overview

```
┌─────────────────────────────────────────────────────────┐
│                    Rodar BPMN Engine                     │
│                                                         │
│  ScriptTask ──► ScriptRegistry ──► RodarPython.Engine   │
└──────────────────────────┬──────────────────────────────┘
                           │ eval(script, bindings)
                           ▼
┌─────────────────────────────────────────────────────────┐
│                   RodarPython.Engine                     │
│                                                         │
│  1. JSON-encode bindings                                │
│  2. Send script + data to Python via Erlport            │
│  3. Receive result                                      │
│  4. JSON-decode result back to Elixir term              │
└──────────────────────────┬──────────────────────────────┘
                           │ Erlang port protocol
                           ▼
┌─────────────────────────────────────────────────────────┐
│               Python Interpreter (OS process)            │
│                                                         │
│  • Receives `data` dict from JSON payload               │
│  • Executes user script                                 │
│  • Returns `result` variable                            │
└─────────────────────────────────────────────────────────┘
```

## Component Roles

### `RodarPython` (top-level module)

Entry point and overview documentation. No runtime logic — exists to provide
a clear namespace and `@moduledoc` for the library.

### `RodarPython.Engine`

Implements the `Rodar.Expression.ScriptEngine` behaviour. This is the module
registered in the `ScriptRegistry` and the single point of contact between
Rodar and Python.

Responsibilities:

- Serialize the bindings map to JSON
- Manage communication with the Python interpreter via Erlport
- Deserialize the Python result back to an Elixir term
- Enforce execution timeouts
- Return structured `{:ok, result}` or `{:error, reason}` tuples

### Erlport

[Erlport](https://github.com/erlport/erlport) provides Erlang/Python interop
through OS-level ports. Each Python interpreter runs as a separate OS process,
which provides:

- **Process isolation** — a crashing Python script cannot bring down the BEAM VM
- **Resource control** — OS-level limits (memory, CPU) can be applied per process
- **Concurrency** — multiple interpreters can run in parallel

## Execution Flow

When a BPMN ScriptTask with `scriptFormat="python"` is reached:

1. **Dispatch** — `Rodar.Activity.Task.Script` calls
   `Rodar.Expression.ScriptRegistry.lookup("python")` to find the engine module.

2. **Invocation** — `RodarPython.Engine.eval(script, bindings)` is called with the
   script source text and the current process data map.

3. **Serialization** — The `bindings` map is JSON-encoded. JSON is used because:
   - Both Elixir and Python have mature, fast JSON libraries
   - It avoids Erlport's native term encoding quirks with complex types
   - It provides a clear, debuggable wire format

4. **Python execution** — The JSON payload and script text are sent to the Python
   interpreter. A wrapper script:
   - Deserializes the JSON into a `data` dict
   - Executes the user script via `exec()`
   - Reads the `result` variable from the local namespace
   - Serializes `result` back to JSON

5. **Deserialization** — The JSON response is decoded to an Elixir term and
   returned as `{:ok, result}`.

6. **Result storage** — `Rodar.Activity.Task.Script` stores the result in the
   process context under `:script_result` (or a custom key when the task
   specifies `output_variable`).

7. **Error handling** — Any failure (JSON encoding, Python syntax error, runtime
   exception, timeout) is caught and returned as `{:error, reason}` with a
   descriptive message. In a BPMN process, an `{:error, reason}` propagates as
   a process error that can be caught by an error boundary event.

## Process Lifecycle

### Spawn-per-eval vs. Pooling

Two strategies for managing Python interpreter processes:

| Strategy | Pros | Cons |
|---|---|---|
| **Spawn-per-eval** | Simple, fully isolated | Higher latency (interpreter startup) |
| **Process pool** | Low latency, reuse | Shared state risk, pool sizing |

For production use, a process pool (e.g., via [Poolboy](https://github.com/devinus/poolboy))
is recommended. The pool supervisor manages a fixed number of long-lived Python
interpreters that are checked out for each evaluation and returned afterward.

### Timeout Strategy

Every `eval/2` call should enforce a timeout to prevent runaway scripts:

- **Default timeout** — configurable per-application (e.g., 5 seconds)
- **Per-call timeout** — optionally overridable at the call site
- **Enforcement** — Erlport's call timeout + BEAM process monitoring

If a script exceeds the timeout, the Python process is killed and
`{:error, :timeout}` is returned.

## Alternative: Pythonx (NIF-based)

[Pythonx](https://github.com/cocoa-xu/pythonx) embeds a Python interpreter
directly in the BEAM VM via NIF. This offers lower latency but tighter coupling:

| | Erlport (ports) | Pythonx (NIF) |
|---|---|---|
| **Isolation** | Full OS-process isolation | Shares BEAM memory space |
| **Crash safety** | Python crash cannot crash BEAM | NIF crash can crash BEAM |
| **Latency** | Higher (IPC overhead) | Lower (in-process) |
| **Resource control** | OS-level limits possible | Limited to NIF scheduling |

`rodar_python` uses Erlport for safety, but the `RodarPython.Engine` interface
is designed so that a Pythonx-based engine could be swapped in as a separate
package without changing the BPMN definitions.
