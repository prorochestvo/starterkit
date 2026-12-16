Leaf of `core:engineering` (was `common-contracts` `references/go-layout.md`). Covers: Organizing Go files, tests, composition roots, or transport layers; formatting call arguments.

# Go Layout

### Production files use one declaration order (R16)

Top to bottom:

1. package doc and `package`, then imports;
2. exported `const`, then exported `var`, except enum values that belong with their named type;
3. for each concrete type: type → constructor(s) → enum constants → exported methods → unexported methods; then exported types without constructors;
4. exported interfaces;
5. unexported `const`, then unexported `var`;
6. unexported support types and interfaces;
7. unexported helpers.

In `package main`, `main()` and `init()` come immediately after the
imports.

Keep the relative order in each group; do not alphabetize. A layout-only
change only moves code. Do not combine it with renames or content edits.
Keep each `//nolint:` directive attached to its target. Files separated
by build tags are ordered independently.

### Declare each type on its own (R46)

Write one `type` declaration for each type. Do not group types in a
`type (...)` block. Generated files with the standard
`// Code generated ... DO NOT EDIT.` header are exempt.

### Call arguments: one line, or one per line (R50)

Write a call on one line when:

- it has three or fewer arguments, and
- no argument is a function call or an operator expression.

If not, put each argument on its own line. Exception: a call in an
`if v, err := f(...); cond {` header is exempt from this rule.

### Test files mirror production structure (R17, R41)

Each `X_test.go` has a production counterpart `X.go` and mirrors its
declaration order. Exempt:

- `main_test.go` that holds only `TestMain`;
- `export_test.go` that holds only test-only exports of package internals;
- `example_test.go` that holds only `Example*` functions;
- integration or harness tests (below).

Merge each other test file without a counterpart into the `_test.go` of
the file that defines the tested code. Layout:

1. interface assertions (R1);
2. `Test*` functions in production-symbol order;
3. test-only contracts;
4. test-only constants and vars;
5. helpers.

A test-only interface used only by an immediately adjacent compile
assertion can be directly above that assertion. Integration or harness
tests that exercise a composition, not one production file, can use
logical grouping.

Use descriptive subtest names, not ordinal names.

Add `t.Parallel()` to top-level tests and subtests when it is legal.
Keep a test serial, with `// not t.Parallel() — <reason>`, when it uses
one of these:

- `t.Setenv`/`t.Chdir`;
- process-global mutable state;
- an exclusive OS resource;
- shared mutable fixtures;
- accumulated cross-subtest state.

Validate parallelism changes with the race detector and repeated runs.

### Explicit subtests, not case tables (R47)

Fixed cases of one production symbol are named subtests of its
`Test<Symbol>` function: one `t.Run` for each case, even when this is
more verbose. Do not write them as separate top-level `Test` functions
or as a loop over a case table. A case table is a hand-written list of
cases, even one assigned to a variable, returned by a helper, or loaded
from a fixture file.

When subtests share checks, put the checks in a closure declared in the
test function. The closure takes the subtest's `*testing.T` as a
parameter, calls `t.Helper()` on it, and does not use the enclosing
test's `t`:

```go
func TestParse(t *testing.T) {
	check := func(t *testing.T, in, want string) {
		t.Helper()
		if got := Parse(in); got != want {
			t.Errorf("Parse(%q) = %q, want %q", in, got, want)
		}
	}
	t.Run("lowercase input", func(t *testing.T) { check(t, "a", "A") })
	t.Run("empty input", func(t *testing.T) { check(t, "", "") })
}
```

A loop over inputs that the test discovers at run time (a directory
listing, the registered handlers) and `for range N` repetition are not
case tables.

## Composition and placement

### Composition roots use explicit parameters (R18)

Do not add functional options, test-only flags or production branches
only to inject fakes into a single-caller composition root. Prefer
explicit parameters. Only an API that is really broad or growing
justifies functional options.

### Bootstrap returns finished objects (R19)

Startup or bootstrap code does the fallible setup and returns
ready-to-use objects, not raw strings or intermediate option bags. Name
the function for what it does. Keep pure parsing, validation and path
decisions in helpers that can be tested separately.

### Application policy constants live in the shared root constants package (R20)

Defaults, env names, policy timeouts and limits, and policy lists belong
in the shared root constants package, one file for each concern. Keep
that package stdlib-only.

When a security or enforcement package owns behavior, move only the
literal policy data. Keep the façade that enforces the policy.

### Version names must exist on the wire (R31)

Name a package, path or API `vN` only if that version is in the external
protocol, routing or schema contract. Internal organization alone does
not justify a version boundary.

### Transport integrations split by responsibility (R23)

Keep transport concerns separate:

- infrastructure/client: communicates with the external system;
- gateway/adapter: translates transport events and data into application concepts;
- application: business behavior.

A file that mixes transport SDK mechanics, mapping and business
decisions is a finding.

### Service `main` only starts the service (R39)

`cmd/*/main.go` owns composition and startup, not maintenance modes,
one-off migrations, ad-hoc subcommands or unrelated package-level
mutable state. Put operational commands in dedicated binaries or tools.
