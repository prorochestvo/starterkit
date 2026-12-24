Leaf of `core:engineering`. Covers: Go mistakes that a linter cannot decide - slice aliasing, nil-versus-empty at API boundaries, JSON and time traps, resource and pool sizing, panic policy, and test design. Load when reviewing Go diffs or debugging surprising Go behavior. The mechanically enforceable half lives in `go-lint.md`.

# Go mistakes that need a human

Sources: *100 Go Mistakes and How to Avoid Them* (Teiva Harsanyi) and field
experience. These checks need context, a boundary contract, or knowledge of the
deployment. Before you use this list, make sure that `golangci-lint` reports no
findings.

## Already enforced: do not report these

Do not report a finding that `golangci-lint` with the config of `go-lint.md`
reports. The source files are in `${CLAUDE_SKILL_DIR}/assets/`:

- `${CLAUDE_SKILL_DIR}/assets/golangci.yml`: the enabled linters and their settings.
- `${CLAUDE_SKILL_DIR}/assets/rules.go`: the ruleguard rules.
- `${CLAUDE_SKILL_DIR}/assets/lint-checks.sh`: the text checks.

The linters find: variable shadowing (`govet`), dropped errors (`errcheck`), `%v`
where `%w` was meant (`errorlint`), unclosed HTTP body (`bodyclose`), `time.Sleep`
in tests (`forbidigo`). Ruleguard finds: string concatenation in a loop,
`http.Client` without a timeout, `http.Error` without a return, `time.Time`
compared with `==`, money in `float64`, the same error logged and returned.

## pgx code has no linter check: check it manually

`rowserrcheck` and `sqlclosecheck` check only `database/sql` code. No linter
checks a repository layer that uses `jackc/pgx`.

- Make sure that a `rows.Err()` check follows each `for rows.Next()` loop.
  Without it, a connection that drops during the iteration gives a short result
  set and a nil error.
- Make sure that each `Query` result has a `defer rows.Close()`.
- Use `defer rows.Close()` directly so that the linter can see the call. A
  type-erasing wrapper closes the rows correctly, but `sqlclosecheck` reports a
  leak for it and does not report a real leak behind it.

## Data and boundaries

- **Slice aliasing.** If two slices must be independent, use `s[low:high:max]` or
  `copy`. The reviewer decides whether they must be independent.
- **Nil versus empty slice.** JSON encodes them as `null` and `[]`. At each API
  boundary, select one on purpose. Use the same selection on all endpoints.
- **Large maps and strings.** A map keeps its memory after deletes: if the peak
  is much larger than the steady state, create the map again. A substring of a
  very large string that stays in use needs `strings.Clone`.

## Errors

- **`%w` is an API decision.** It makes the wrapped error part of the function
  contract. To stop the chain at a boundary, use `%v` on purpose. The linter
  checks that a decision was made, not that it is correct.
- **Log or return, once.** Logging an error and returning it wrapped is
  sometimes correct. Ask: does the log line tell an operator something that the
  returned error does not?
- **Errors from deferred calls.** On a write path, capture the close error:
  `defer func() { err = errors.Join(err, f.Close()) }()`. On a read path, ignore it.
- **Panic policy.** Use `panic` only for programmer errors: states that cannot
  occur, and constants that are invalid at init. Do not use it for bad input,
  I/O errors, or a failure that a caller can retry.

## Standard library hazards

- **JSON into `map[string]any`.** An `int64` ID larger than 2^53 loses
  precision. Use typed structs or `json.Number`.
- **Embedded `time.Time`.** It promotes `MarshalJSON` to the outer struct. Give
  the field a name.
- **Connection pool size.** Do not use a default. Set max-open, max-idle and
  conn-max-lifetime explicitly, from the deployment (pgbouncer pool mode,
  instance size, expected concurrency). Be able to give the reason for each value.
- **Read the body before the close.** `bodyclose` does not prove that the code
  read the body. On each path that stops before the full response is read, call
  `io.Copy(io.Discard, resp.Body)` before the close.
- **Server timeouts.** No linter reports an HTTP server without read and header
  timeouts. Make sure that each HTTP server sets them.

## Structure

- **Unnecessary interfaces.** Define an interface in the package that uses it,
  and only when a second implementation or a real test seam exists.
- **Utility packages.** Name each package for what it provides. A ban list finds
  `util`, `common`, `helpers`, `base`. It cannot find `tools` or `shared`.
- **Embedded types as inheritance.** Embed a type only when promotion of its
  full method set to the public API is the intent.

## Concurrency

Refer to `go-concurrency.md`.

## Tests

- Write fixed cases as explicit named subtests (R47, `contract-go-layout.md`).
- Assert observable behavior, not internal state. A test that fails on each
  refactor measures the implementation.
- For the number of `Test*` functions for each tested method, refer to
  `go-conventions.md`, section "Test structure".
