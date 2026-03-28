# Sandboxing

This guide covers strategies for restricting untrusted Python scripts to
prevent malicious or accidental damage.

## Why Sandbox?

BPMN ScriptTask scripts may come from process definitions authored by
non-developers or loaded from external sources. Without sandboxing, a Python
script executed via `RodarPython.Engine.eval/2` has full access to:

- The filesystem (read, write, delete)
- The network (HTTP requests, sockets)
- System commands (`os.system`, `subprocess`)
- The Python import system (any installed package)

This is a significant security risk in multi-tenant or user-facing
environments.

## Defense Layers

A robust sandboxing strategy combines multiple layers:

### Layer 1: Process Isolation (Erlport)

Erlport runs each Python interpreter as a separate OS process. This provides
baseline isolation:

- A crashing or misbehaving script cannot crash the BEAM VM
- OS-level resource limits (`ulimit`, cgroups) can constrain CPU, memory, and
  file descriptors per Python process
- The Python process runs with the permissions of the OS user that started it

> #### OS-level Limits {: .tip}
>
> On Linux, use cgroups v2 to enforce memory and CPU limits on Python
> interpreter processes. This is the most reliable way to prevent resource
> exhaustion.

### Layer 2: RestrictedPython

[RestrictedPython](https://restrictedpython.readthedocs.io/) is a Python
package that compiles Python source into a restricted subset of the language.
It works by:

1. Parsing the script into an AST
2. Applying AST transformations that inject guard functions
3. Compiling the transformed AST into bytecode
4. Executing the bytecode in a controlled namespace

#### What RestrictedPython restricts

| Feature | Unrestricted | Restricted |
|---|---|---|
| `import` statements | Any module | Only explicitly allowed modules |
| Attribute access | Any attribute | Guarded by `_getattr_` function |
| Item access | Any item | Guarded by `_getitem_` function |
| `exec` / `eval` | Allowed | Blocked |
| `__dunder__` access | Allowed | Blocked |
| File I/O (`open`) | Allowed | Blocked unless explicitly provided |
| `print` | Built-in | Replaced with custom handler |

#### Example: restricted execution

```python
from RestrictedPython import compile_restricted, safe_globals

source = """
result = data["price"] * data["quantity"]
"""

code = compile_restricted(source, filename="<script>", mode="exec")

# Build a restricted namespace with only the allowed builtins
restricted_globals = safe_globals.copy()
restricted_globals["data"] = {"price": 10, "quantity": 3}

restricted_locals = {}
exec(code, restricted_globals, restricted_locals)

result = restricted_locals.get("result")
# => 30
```

#### Allowing specific imports

You can selectively allow safe modules:

```python
import math
import json
from datetime import datetime, date, timedelta
from decimal import Decimal

# Build an allow-list of importable modules
ALLOWED_IMPORTS = {
    "math": math,
    "json": json,
    "datetime": {"datetime": datetime, "date": date, "timedelta": timedelta},
    "decimal": {"Decimal": Decimal},
}

def guarded_import(name, *args, **kwargs):
    if name in ALLOWED_IMPORTS:
        return ALLOWED_IMPORTS[name]
    raise ImportError(f"Import of '{name}' is not allowed")

restricted_globals["__builtins__"]["__import__"] = guarded_import
```

### Layer 3: Execution Timeouts

Timeouts prevent infinite loops and long-running computations:

```elixir
# In RodarPython.Engine configuration
config :rodar_python,
  timeout: 5_000  # 5 seconds
```

The timeout is enforced at two levels:

1. **Erlport call timeout** — the BEAM side times out if the Python process
   doesn't respond within the configured duration
2. **Python signal alarm** — a `signal.alarm()` is set inside the Python
   wrapper to kill the script from within

### Layer 4: Network and Filesystem Restrictions

For maximum isolation, combine RestrictedPython with OS-level controls:

- **Network** — Use network namespaces or firewall rules (iptables/nftables)
  to block outbound connections from the Python process
- **Filesystem** — Use a read-only mount or chroot to limit file access
- **seccomp** — On Linux, apply a seccomp profile to restrict system calls

## Configuration

The sandboxing behavior should be configurable per environment:

```elixir
# config/config.exs — default (restrictive)
config :rodar_python,
  sandbox: true,
  timeout: 5_000,
  allowed_imports: ["math", "json", "datetime", "decimal"]

# config/dev.exs — relaxed for development
config :rodar_python,
  sandbox: false,
  timeout: 30_000
```

## Security Considerations

| Threat | Mitigation |
|---|---|
| Arbitrary code execution | RestrictedPython AST transformation |
| Resource exhaustion (CPU) | Execution timeout + cgroups |
| Resource exhaustion (memory) | cgroups memory limit |
| Filesystem access | RestrictedPython blocks `open`; chroot for defense-in-depth |
| Network access | Network namespace / firewall rules |
| Import of dangerous modules | Import allow-list via guarded `__import__` |
| Attribute/item access exploits | RestrictedPython guard functions |
| Infinite loops | `signal.alarm()` + Erlport timeout |

## Recommendations

1. **Always enable sandboxing in production** — even for trusted script authors,
   it prevents accidental damage.
2. **Keep the import allow-list minimal** — only add modules that scripts
   genuinely need. Review additions carefully.
3. **Set aggressive timeouts** — most BPMN scripts should complete in
   milliseconds. A 5-second timeout is generous.
4. **Log script executions** — record script content, execution time, and
   outcomes for audit trails.
5. **Test sandbox escapes** — periodically verify that restricted scripts
   cannot access blocked resources.
