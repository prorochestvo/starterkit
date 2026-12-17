Leaf of `core:engineering` (was `common-contracts` `references/engineering.md`). Covers: Operational limits, correctness guards, shell pipelines; fixing a real bug (R54); adding a dependency; dependency-update bot configurations (R52).

# Engineering

### `configs/` and `scripts/` have narrow jobs (R40)

`configs/` holds configuration and the first-run and deployment setup.
`scripts/` holds repeatable operational scripts. Do not put Go source or
used one-time migration artifacts in either directory.

## Dependencies

### No new dependency or dependency-update bot after planning (R52)

Discuss new dependencies with the owner at the start of work, in the plan.
After that, do not add a library, module, or package to a manifest
(`go.mod`, `pubspec.yaml`, `package.json`, and equivalent files). Do not
add Dependabot, Renovate, or another automated dependency-update
configuration. If a repository already has such a configuration, propose
its removal; do not ask whether to keep it. Use the standard library and
the dependencies that the repository already has. If a task needs a new
dependency, stop only that task and ask the owner. Continue the other
tasks.

## Correctness and verification

### Unit-sensitive tests require divergent fixtures (R25)

If a contract distinguishes units (for example bytes, runes and UTF-16
units; cents and dollars; seconds and milliseconds), use a fixture where
the competing units give different values, and assert that they differ.
When it is practical, mutation-test the incorrect unit.

### Cover each bug fix with a regression test (R54)

When you fix a confirmed bug, use a test that fails without the fix and passes
with it. If the bug affects business logic, test it in that layer. Otherwise,
test the affected behavior where you can reproduce the bug. If no existing
test meets these requirements, add one. When practical, also cover the bug
with a user interface (UI) test.

### Fail-closed guards must be proportionate (R26)

If the process can safely repair the required state, repair it and read
the state again. Fail only if the state is still incorrect. Do not
change a repairable condition into a full outage.

Before a privileged repair of a path, protect against symlink traversal.
Do not imply that a race is closed when it is not. Operators must be
able to see each repair.

### Operational limits are configurable defaults (R27)

Timeouts, quotas, retention windows, concurrency limits, and similar
operational policy have a shipped default and stay configurable without
a rebuild.

### Test seams are not configuration (R28)

A parameter documented as "zero = default" whose only non-default
caller is a test is a test seam, not configuration. Remove it, or make it real configuration with a
production use case.

### Cache failures as well as successes when protecting an upstream (R29)

A read-through cache that stops repeated successful upstream calls but
retries each failure can overload a dependency that fails. Negative and error results also need an applicable bounded cache
or backoff policy.

### Do not trust early-exit pipeline status under `pipefail` (R33)

When a pipeline ends in `grep -q`, `head`, `read`, or another consumer
that exits early, do not use the pipeline status as the producer result
under `pipefail`. SIGPIPE can make a successful producer show a failure.
Capture the producer output or status separately, or, where applicable,
explicitly cancel the effect of the early-exit stage.
