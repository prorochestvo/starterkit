---
name: go-conventions
description: Go project conventions that need judgment - code placement, deduplication policy, the error-handling contract, test-code boundaries, and build hygiene. Load before writing, placing, or reviewing any Go code. The conventions that a linter enforces are in stack-go:lint.
paths:
  - "**/*.go"
  - "**/go.mod"
---

# Go conventions

The project `AGENTS.md` or `CLAUDE.md` overrides this skill. These conventions
are the defaults for each Go repository.

## Enforced mechanically

`golangci-lint` with the config of `stack-go:lint` enforces style, declaration
order, godoc, error discipline and test scaffolding. This file does not repeat
those rules.

- Do not report or restate a finding that `golangci-lint` with the config of
  `stack-go:lint` reports.
- Before you add a convention to this file, make sure that a linter does not
  enforce it.

The source files are in `stack-go:lint`:

- `assets/golangci.yml` holds the enabled linters and their settings.
- `assets/rules.go` holds the ruleguard rules.
- `assets/lint-checks.sh` holds the text checks.

Examples of conventions that a linter enforces:

| Convention | Enforced by |
|---|---|
| errors wrapped with `%w`, matched with `errors.Is`/`As` | `errorlint` |
| no discarded errors, with the documented exceptions | `errcheck` |
| type first, then its constructor, then methods; exported before unexported | `funcorder`, `decorder` |
| `t.Parallel()`, `t.Helper()`, `t.Context()` | `paralleltest`, `tparallel`, `thelper`, `usetesting` |

These checks have no linter name in `golangci.yml`:

| Convention | Enforced by |
|---|---|
| no section-divider comments | `lint-checks.sh` |
| compile-time interface assertion on every mock | `lint-checks.sh` |

## File declaration order

Use this order in a file:

1. The type declaration.
2. The `New<Object>` constructor of the type.
3. The methods of the type, exported before unexported.

This is the order of the standard library. `bytes.Buffer`, `bufio.Reader` and
`http.ServeMux` use it. `funcorder` enforces it by default.

- Do not apply the order to all current files in one change. The linter
  baseline applies the rule to new code only.
- If you edit a file for a different reason, apply the order to that file.

The linter does not check two parts of the order. Check them in review:

- The methods in each block are in alphabetical order.
- Decide if a file that holds two large objects should be split.

## Style essentials

- Write idiomatic Go: early returns, short functions, meaningful names.
- Where it is applicable, make `context.Context` the first parameter.
- In a comment, give the reason that is not clear from the code. Do not
  describe what the code shows.
- Exception: a doc comment that a linter requires follows the Go convention,
  also when it repeats the name.
- If the project does not need CGO, set `CGO_ENABLED=0` for each build and test
  command that does not use `-race`.
- Set `CGO_ENABLED=1` for `go test -race`. The race detector needs CGO, and CGO
  needs a C compiler on the machine.

## Code organization principles

**Put code where its consumers are, not where a possible future consumer could
be.**

- If more than one binary uses the code, put it in the shared tree
  (`internal/`).
- If the code has exactly one consumer, put it next to that consumer
  (`cmd/<binary>/`). Do not put it in the shared tree.
- Use `internal/`, not `pkg/`, unless a real consumer outside the module
  exists.
- Do not keep code in the shared tree because it is "reusable in principle".
  Examine which packages import it. These placement rules govern code inside one module;
  logic with genuine cross-project value follows R10 in `common-contracts`
  (`references/go-engineering.md`).

**Deduplication is not a goal.**

- Decide if similar code is similar by coincidence or is a real cross-cutting
  invariant.
- Code that is similar by coincidence must stay free to change independently.
  Duplicate the trivial lines.
- Put a real cross-cutting invariant in one place.
- Do not make a shared `bootstrap`/`startup`/`wiring` layer for the binaries.
- Write the startup code in each entry point, so that each entry point can
  change independently.
- Before you extract a helper, make sure that the shared code is not already a
  one-line call. A wrapper for a one-line call adds a name and removes no code.

**Organize business logic by concern, not by the binary that starts it.** A
package must be simple and isolated. The binary that runs the package is not a
criterion. Do not reorganize packages by runtime-versus-operator, by
deployment, or by the binary that uses them.

**Layer boundaries are configuration.** If a project has layers, write the
boundaries as `depguard` rules that select files by path. Examples: services
must not import `net/http`, and domain must not import `database/sql`. Nothing
enforces a boundary that is only in a document, and the code breaks it over
time.

## Put test-only code in `_test.go`

A test-only symbol is a symbol whose only compile-time consumer is a test.
Examples are a fake, a stub, a mock, a test helper, and an option constructor
that only tests call. Put each test-only symbol in a `_test.go` file.
`go build` excludes `_test.go` files, so the suffix keeps test scaffolding out
of the production binary.

The criterion is **consumption at compile time, not intent**:

- A field that the production path reads stays in the production file, even if
  only tests set it.
- A setter that only tests call goes in a `_test.go` file.

Rules for helpers:

- Put white-box helpers in the `_test.go` file beside their tests.
- Use `export_test.go` only to expose unexported symbols to an external
  `<pkg>_test` package. Do not put other code in it.
- For helpers that more than one package uses, apply the deduplication rule.
  Duplicate trivial helpers in each package, and centralize only a heavy
  fixture.

## Error-handling contract

Keep the errors for the user separate from internal failures:

- Use a dedicated public-error type: `internal.PublicError`, built with
  `internal.NewPublicError("...")`.
- The public-error type is the **only** mechanism that shows a safe,
  human-readable message to the user.
- Create the public error where the error occurs, usually in the service layer.
- For all other failures, return a plain wrapped error. The controller or
  boundary translates it into one generic fallback constant.
- Each test of an error branch must assert three things:
  1. A response was sent.
  2. If the error is a public error, the text equals the message of the public
     error.
  3. If the error is not a public error, the text equals the fallback constant.

A linter cannot check this contract. Whether a message is safe to show to a
user is a security decision about the content, not about the type.

## Test structure

- Use `github.com/stretchr/testify` (`assert` + `require`).
- Run the tests with `-race`. See "Style essentials" for the `CGO_ENABLED`
  value.
- **Write one `Test*` function for each tested method. Write the scenarios as
  `t.Run` subtests in that function.**
- Example: write `TestEncode` with subtests. Do not write `TestEncode_Empty`
  and `TestEncode_Unicode` as separate top-level functions.
- Name the test of a method on a type `TestType_Method`.
- Write a `Benchmark*` function for each performance-critical path.

## Build hygiene

- Write binaries to `./build/` (`go build -o ./build/<name> ./cmd/<name>`).
- Write scratch files to `./tmp/` and runtime logs to `./logs/`.
- Do not write binaries, scratch files or runtime logs to the repository root.
- Migrations:
  - Only a dedicated migrator binary changes the schema.
  - Each service binary verifies at startup that the schema is current.
  - If the schema is stale, the service binary must stop with an error at
    startup.
  - Do not change the filename of a migration after it is applied in any
    shared environment.
  - New migration work must be additive only.
- Refer to table names and column names through `const` declarations in the
  repository layer. A schema rename then causes a compile error, not a runtime
  "no such column" error.
