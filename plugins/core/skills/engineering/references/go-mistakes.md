Leaf of `core:engineering` (was skill `stack-go:mistakes`). Covers: Go mistakes that a linter cannot decide - slice aliasing, nil-versus-empty at API boundaries, JSON and time traps, resource and pool sizing, panic policy, and test design. Load when reviewing Go diffs or debugging surprising Go behavior. The mechanically enforceable half lives in `go-lint.md`.

# Go mistakes that need a human

The sources of this list are *100 Go Mistakes and How to Avoid Them* (Teiva
Harsanyi) and field experience. The manual checks in this file need context, a
boundary contract, or knowledge of the deployment.

Before you use this list, make sure that `golangci-lint` reports no findings.

## Already enforced: do not report these

Do not report or restate a finding that `golangci-lint` with the config of
`go-lint.md` reports. Trust the linter result. A duplicate finding wastes
the attention of the reader, and the reader then reads reports less carefully.

The source files are in `${CLAUDE_SKILL_DIR}/assets/`:

- `${CLAUDE_SKILL_DIR}/assets/golangci.yml`: the enabled linters and their settings.
- `${CLAUDE_SKILL_DIR}/assets/rules.go`: the ruleguard rules.
- `${CLAUDE_SKILL_DIR}/assets/lint-checks.sh`: the text checks.

Examples of mistakes that the linters find:

| Mistake | Enforced by |
|---|---|
| variable shadowing | `govet` (shadow) |
| silently dropped errors | `errcheck` |
| `%v` where `%w` was meant | `errorlint` |
| HTTP body not closed | `bodyclose` |
| `time.Sleep` in tests | `forbidigo` |

The ruleguard rules are not visible in the linter list of
`${CLAUDE_SKILL_DIR}/assets/golangci.yml`. Ruleguard rules in `${CLAUDE_SKILL_DIR}/assets/rules.go` find these
mistakes:

| Mistake | Enforced by |
|---|---|
| string concatenation in a loop | ruleguard |
| `http.Client` without a timeout | ruleguard |
| `http.Error` without a return | ruleguard |
| `time.Time` compared with `==` | ruleguard |
| money in `float64` | ruleguard |
| the same error logged and returned | ruleguard |

## pgx code has no linter check: check it manually

`rowserrcheck` and `sqlclosecheck` check only `database/sql` code. No linter
checks a repository layer that uses `jackc/pgx`. Do these checks manually:

- Make sure that a `rows.Err()` check follows each `for rows.Next()` loop.
  Without the check, a connection that drops during the iteration gives a short
  result set and a nil error. The caller gets fewer rows and no reason.
- Make sure that each `Query` result has a `defer rows.Close()`.
- Prefer `defer rows.Close()` so that the linter can see the call. A
  type-erasing wrapper such as
  `defer func(c interface{ Close() }) { c.Close() }(rows)` closes the rows
  correctly. But `sqlclosecheck` reports a leak for it, and it does not report
  a real leak behind such a wrapper.

## Data and boundaries

- **Slice aliasing.** A sub-slice shares the backing array with its parent
  slice, so a change in one slice shows in the other. A small sub-slice of a
  very large slice keeps the full array in memory. An `append` to a sub-slice
  with spare capacity overwrites elements of the parent. If the slices must be
  independent, use a full slice expression `s[low:high:max]` or `copy`. The
  reviewer must decide whether the slices must be independent.
- **Nil versus empty slice.** `var s []T` is nil and `[]T{}` is not nil. JSON
  encodes them as `null` and `[]`. At each API boundary, select one of the two
  on purpose. Use the same selection on all endpoints. A client that must
  handle `null` on one route and `[]` on a different route shows a defect in
  the API.
- **A map does not shrink.** A delete does not release bucket memory.
  A map that grew to millions of entries keeps that memory for the life of the
  process. If the peak size is much larger than the steady-state size, create
  the map again or store pointers.
- **A substring keeps the parent string in memory.** `s[:n]` of a very large
  string keeps the full string in memory. `strings.Clone` makes an independent
  copy. Apply this when the substring stays in use after the parse is complete.
- **Range copies the element.** `for _, v := range s` gives a copy of each
  element. A change to `v` does not change the slice. For a large struct, the
  copy has a cost. If the loop changes elements, use the index.
- **Bytes versus runes.** `s[i]` is a byte. `for i, r := range s` gives the
  start index of each rune. Code that mixes the two corrupts each non-ASCII
  character. On Cyrillic or other non-ASCII input, this corrupts the full text.

## Errors

- **`%w` is an API decision.** `%w` makes the wrapped error a part of the
  function contract. Callers can match it with `errors.Is` or `errors.As`. A
  later change to the wrapped error breaks those callers. To stop the error
  chain at a boundary, use `%v` on purpose. The linter makes sure that a
  decision was made. It cannot tell which decision is correct.
- **Log or return, once.** The linter finds the mechanical case: the code logs
  an error and returns the same error. One case needs judgment: the code logs
  an error and returns it wrapped. This is sometimes correct. An example is an
  operational log record at a point where the operation is partly complete and
  the caller must also handle the error. Ask this question: does the log line
  tell an operator something that the returned error does not?
- **Errors from deferred calls.** `defer f.Close()` discards the error. On a
  write path, a flush that fails loses data, so capture the error:
  `defer func() { err = errors.Join(err, f.Close()) }()`. On a read path, the
  error is not important.
- **Panic policy.** Use `panic` only for programmer errors: states that cannot
  occur, and constants that are invalid at init. Do not use `panic` for bad
  input, for I/O errors, or for a failure that a caller can retry.
- **Deferred argument evaluation.** Go evaluates the arguments of a deferred
  call at the `defer` statement, not when the call runs. If the final value is
  necessary, use a closure that reads the variable. Do not pass the variable as
  an argument.

## Standard library hazards

- **JSON into `map[string]any`.** Each number becomes a `float64`. An `int64`
  ID larger than 2^53 loses precision, and no error occurs. Use typed structs
  or `json.Number`.
- **Embedded `time.Time`.** An embedded `time.Time` promotes `MarshalJSON`,
  which then controls the JSON output of the full struct. Give the field a
  name.
- **Connection pool size.** An unlimited `MaxOpenConns` overloads the database
  when the load is high. A limit that is too low makes the service wait for
  connections. Get the correct numbers from the deployment: the pgbouncer pool
  mode, the instance size and the expected concurrency. Do not use a default.
  Set max-open, max-idle and conn-max-lifetime explicitly. Be able to give the
  reason for each value.
- **Read the body before the close.** `bodyclose` proves that the code closed
  the body. It does not prove that the code read the body. A body that is not
  read prevents the reuse of the connection. On each path that stops before it
  reads the full response, call `io.Copy(io.Discard, resp.Body)` before the
  close.
- **Server timeouts.** No linter in the config of `go-lint.md` reports an
  HTTP server without read and header timeouts. Make sure that each HTTP server
  sets them.

## Structure

- **Unnecessary interfaces.** The linters report interfaces that are too large
  or duplicated. They cannot tell that an interface is not necessary yet.
  Define an interface in the package that uses it. Define it only when a second
  implementation or a real test seam exists, not before.
- **Utility packages.** `util`, `common`, `helpers` and `base` are names that
  give no information. Such a package collects code that has no clear owner.
  Name each package for what it provides. A ban list finds the known names. It
  cannot find `tools` or `shared`.
- **Embedded types as inheritance.** An embedded type adds its full method set
  to the public API of the outer type. Embed a type only when that promotion is
  the intent. Do not embed a type to write less code.

## Concurrency

Refer to `go-concurrency.md`. Its doctrine and its review checklist contain
the concurrency items that need judgment.

## Tests

- Write fixed cases as explicit named subtests (R47, `contract-go-layout.md`).
- Assert observable behavior, not internal state. A test that fails on each
  refactor measures the implementation (see the unlisted skill `knowledge:testing-doctrine`).
- For the number of `Test*` functions for each tested method, refer to
  `go-conventions.md`, section "Test structure".
