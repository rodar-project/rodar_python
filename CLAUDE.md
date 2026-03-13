# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Python script engine adapter for [Rodar](https://github.com/rodar-project/rodar). Implements the `Rodar.Expression.ScriptEngine` behaviour to enable Python scripts in BPMN ScriptTask elements. Uses [Erlport](https://github.com/erlport/erlport) (Erlang/Python interop via OS-level ports) as the runtime.

## Build & Development Commands

```bash
mix deps.get          # Install dependencies
mix compile           # Compile the project
mix test              # Run all tests
mix test path/to/test.exs          # Run a single test file
mix test path/to/test.exs:42       # Run a specific test by line number
mix format            # Format code
mix format --check-formatted       # Check formatting without changes
```

## Architecture

- **`RodarPython`** — top-level module with overview documentation
- **`RodarPython.Engine`** — core module implementing `Rodar.Expression.ScriptEngine` behaviour with `eval(script, bindings)` callback (stub)
- Engine registration: `Rodar.Expression.ScriptRegistry.register("python", RodarPython.Engine)`

## Key Dependencies

- `rodar` (path: `../rodar`) — the BPMN execution engine this adapter plugs into
- `erlport ~> 0.11` — Erlang/Python interop via OS-level ports

## Implementation Notes

- Data marshalling between BEAM and Python should use JSON for safe serialization
- Complex types (dates, decimals) need explicit conversion strategies
- Consider process pooling (e.g., Poolboy) for Python interpreter lifecycle management
- Untrusted scripts should be sandboxed — Python's `RestrictedPython` package can help
- Execution timeouts are essential to prevent runaway Python processes
