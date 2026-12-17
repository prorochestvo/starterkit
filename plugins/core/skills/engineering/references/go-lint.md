Leaf of `core:engineering` (was skill `stack-go:lint`). Covers: This skill holds the Go review rules that tools enforce. It contains the canonical .golangci.yml, the ruleguard rules for conventions that no upstream linter implements, and the text checks for comments and test scaffolding. Load when adopting linting in a Go repo, when adding or changing a review rule, or when deciding whether a new rule belongs in a linter or in a review skill.

# Go linting

Review rules have three tiers. The tier shows who enforces the rule. Put each
rule in the correct tier. If a reviewer must enforce a mechanical rule, the
check is not reliable and the reviewer derives the rule again in each review.
If a linter must enforce a rule that needs judgment, the linter reports correct
code until a person disables it.

| Tier | Enforced by | Type of rule |
|---|---|---|
| 1 | an upstream linter | deterministic; an upstream implementation exists |
| 2 | `gorules/rules.go` (ruleguard) or `lint-checks.sh` | deterministic, local pattern, no upstream implementation |
| 3 | the review skills | needs judgment, context or flow analysis |

## Add a rule: decide the tier first

Before you write a rule into a review skill, answer these questions in order.
The first "yes" answer gives the tier.

1. **Does an upstream linter enforce the rule?** Search the golangci-lint
   linter list. About sixty rules that look like project style have an upstream
   linter. Examples are declaration order (`funcorder`), godoc (`godoclint`),
   mixed receivers (`recvcheck`), `t.Context()` (`usetesting`) and context in a
   struct (`containedctx`). Enable the linter. Do not repeat the rule in a
   skill.
2. **Is the rule a local AST pattern?** A local AST pattern matches one
   expression, one statement or one block. The match does not need data from
   other parts of the function. Write the rule in `gorules/rules.go`.
3. **Is the rule a text pattern?** AST tools cannot see a comment or the
   absence of a declaration. Write the rule in `lint-checks.sh`.
4. **If each answer is "no", the rule needs judgment.** Put the rule in a
   review skill. The skill entry must say why a tool cannot enforce the rule.
   This reason prevents a second discussion of the tier.

If a tier 2 rule cannot tell correct code from incorrect code, delete it. Then
write the rule in a review skill (tier 3). Do not keep it in tier 2 as an
imprecise rule. Such a rule gives false findings, and false findings cause
people to read the full report with less care.

## Adopt the configuration in a repository

1. Copy `${CLAUDE_SKILL_DIR}/assets/golangci.yml` to `.golangci.yml` at the repository root. Set
   the project values in the two blocks marked `PROJECT`.
2. Copy `${CLAUDE_SKILL_DIR}/assets/rules.go` to `gorules/rules.go`. Then run
   `go get github.com/quasilyte/go-ruleguard/dsl`.
   - The file has a `//go:build ruleguard` tag, so the file does not go into a
     binary.
   - The dependency must be in `go.mod`. If it is not there, the type check of
     the rules fails.
   - `go mod tidy` keeps the dependency, because import resolution also reads
     files with custom build tags.
3. Copy `${CLAUDE_SKILL_DIR}/assets/lint-checks.sh` to `scripts/lint-checks.sh`.
4. Make `make lint` run `golangci-lint run ./...` and then
   `scripts/lint-checks.sh`. The script runs under `bash`. On Windows, Git Bash
   or WSL supplies `bash`.
5. Add a CI job that pins the linter version. If the version is not pinned, a
   new linter release can fail the build of a branch that did not change.
6. If the repository has existing code, use a baseline (`--new-from-rev`) so
   that the existing findings do not block merges. Without a baseline, the
   existing findings are too many to fix at one time, and the team disables the
   lint check.

## Cautions

- **The golangci-lint cache key does not include the rules file.** A change to
  `gorules/rules.go` changes no analysed source file. golangci-lint then
  replays the cached result, and the change seems to have no effect. After each
  change to the rules, run `golangci-lint cache clean`.
- **The ruleguard settings must contain `failOn: all`.** Without it, an error
  in the rules file disables all custom rules without a message, and the run
  passes.
- **Use the same linter version on all machines and in CI.** Different versions
  report different findings. A review then becomes a discussion about the
  tools.

## Known gaps

The tools cannot enforce these rules. A reviewer must check each one. Each rule
is a candidate for a `go/analysis` analyzer in the golangci-lint module plugin
system. Such a plugin also removes the need for a `gorules/` copy in each
repository.

- **pgx result sets:** see "pgx code has no linter check: check it manually" in
  `go-mistakes.md`.
- **Type-erasing defer wrapper:** see "pgx code has no linter check: check it
  manually" in `go-mistakes.md`.
- **Log and return a wrapped error:** see "Log or return, once" in
  `go-mistakes.md`.
- **Unbounded fan-out:** see "Patterns (bounded by default)" in
  `go-concurrency.md`.
