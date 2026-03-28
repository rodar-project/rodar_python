# Data Marshalling

This guide explains how data flows between the BEAM (Elixir) and Python,
including type mapping, edge cases, and strategies for complex types.

## Why JSON?

`rodar_python` uses JSON as the serialization format between Elixir and Python
rather than Erlport's native Erlang term encoding. The reasons:

- **Predictable type mapping** — JSON types have well-defined equivalents in
  both languages
- **Debuggability** — JSON payloads are human-readable and can be logged or
  inspected
- **Library maturity** — `Jason` on the Elixir side and `json` (stdlib) on the
  Python side are fast and battle-tested
- **Avoids Erlport quirks** — Erlport's native encoding can produce surprising
  results with strings, atoms, and nested structures

## Type Mapping

### Elixir → Python (bindings injection)

| Elixir type | JSON type | Python type |
|---|---|---|
| `integer` | number | `int` |
| `float` | number | `float` |
| `boolean` | boolean | `bool` |
| `nil` | null | `None` |
| `String.t()` (binary) | string | `str` |
| `list` | array | `list` |
| `map` (string keys) | object | `dict` |

### Python → Elixir (result extraction)

| Python type | JSON type | Elixir type |
|---|---|---|
| `int` | number | `integer` |
| `float` | number | `float` |
| `bool` | boolean | `boolean` |
| `None` | null | `nil` |
| `str` | string | `String.t()` |
| `list` / `tuple` | array | `list` |
| `dict` | object | `map` |

## Complex Types

JSON natively supports only the types above. Complex domain types require
explicit conversion strategies.

### Dates and Times

Elixir `Date`, `DateTime`, and `NaiveDateTime` structs are not directly
JSON-serializable. The recommended approach:

**Elixir side (before sending):**

```elixir
# Convert dates to ISO 8601 strings before JSON encoding
bindings = %{
  "created_at" => DateTime.to_iso8601(~U[2024-01-15 10:30:00Z]),
  "due_date" => Date.to_iso8601(~D[2024-02-01])
}
```

**Python side (in script):**

```python
from datetime import datetime, date

created = datetime.fromisoformat(data["created_at"])
due = date.fromisoformat(data["due_date"])
result = (due - created.date()).days
```

### Decimals

Elixir's `Decimal` struct (from the `decimal` library) should be converted to
a string representation to avoid floating-point precision loss:

**Elixir side:**

```elixir
bindings = %{"price" => Decimal.to_string(price)}
```

**Python side:**

```python
from decimal import Decimal

price = Decimal(data["price"])
tax = price * Decimal("0.21")
result = str(price + tax)  # Return as string for lossless round-trip
```

### Atoms

Elixir atoms are converted to strings when JSON-encoded. This is generally
the desired behavior since Python has no atom equivalent. Be aware that atoms
will **not** round-trip: an atom sent as a string will come back as a string.

```elixir
# Sent as:
%{"status" => :active}
# Python receives:
# data["status"] == "active"
```

### Structs

Custom Elixir structs are not automatically serializable. Convert them to
plain maps before sending:

```elixir
bindings = %{"user" => Map.from_struct(user)}
```

Or implement the `Jason.Encoder` protocol for automatic conversion.

## Data Flow Diagram

```
Elixir (bindings map)
    │
    ▼ Jason.encode!/1
JSON string
    │
    ▼ Erlport send
Python interpreter
    │
    ▼ json.loads()
Python dict (available as `data`)
    │
    ▼ User script executes
Python result (from `result` variable)
    │
    ▼ json.dumps()
JSON string
    │
    ▼ Erlport receive
Elixir
    │
    ▼ Jason.decode!/1
Elixir term (returned as {:ok, result})
```

## Size Limits

Be mindful of payload sizes when passing data to Python scripts:

- **Erlport message size** — Erlport uses the Erlang port protocol, which
  supports messages up to 4 GB. In practice, keep payloads reasonable.
- **JSON encoding overhead** — JSON is text-based and typically 2-3x larger
  than binary formats. For large datasets, consider passing a file path or
  database reference instead of inline data.
- **Python memory** — The entire JSON payload is loaded into Python's memory.
  Very large bindings maps can cause memory pressure in the Python process.

## Error Cases

| Scenario | Error returned |
|---|---|
| Bindings contain non-JSON-serializable value | `{:error, "JSON encoding failed: ..."}` |
| Python script raises exception | `{:error, "Python error: ..."}` |
| Script does not assign `result` variable | `{:error, "no result variable"}` |
| Result is not JSON-serializable in Python | `{:error, "JSON encoding failed in Python: ..."}` |
