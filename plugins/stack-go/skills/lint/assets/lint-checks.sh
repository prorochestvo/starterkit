#!/usr/bin/env bash
# Text checks for review rules that an AST linter cannot express.
#
# Linters based on go/analysis do not see comments. ruleguard cannot match a
# mock type that has no compile-time interface assertion, because it cannot
# match code that is absent. A text scan finds each case exactly and at low
# cost, so the checks are in this script.
#
# The script exits with code 1 if it finds a violation. In `make lint`, run it
# after golangci-lint. The script needs bash. On Windows, Git Bash or WSL
# supplies it.
set -uo pipefail

root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
cd "$root" || exit 1

status=0

report() {
	printf '%s\n' "$1" >&2
	status=1
}

# Section-divider comments. They repeat the structure that the file already has.
if hits=$(grep -rnE '^\s*//\s*[-=*#]{3,}' --include='*.go' . 2>/dev/null); then
	report "section-divider comments (structure is not documentation):"
	printf '%s\n' "$hits" >&2
fi

# Plan and task references outside the .agents/plans/ tree. Write the reason in
# the code. A plan number tells a later reader of the file nothing.
#
# .claude/agent-memory is exempt. Agents write it to record the source of a
# piece of context, so a plan reference is correct there. People write the
# other files in .claude/ by hand, and the rule applies to those files.
if hits=$(grep -rnE '(plans/[0-9]{3}-|PLAN-[0-9]+|task #[0-9]+)' \
	--include='*.go' --include='*.sql' --include='*.md' \
	--exclude-dir=plans --exclude-dir=.agents --exclude-dir=.git --exclude-dir=agent-memory \
	--exclude-dir=logs --exclude-dir=tmp --exclude-dir=build --exclude-dir=backups \
	. 2>/dev/null); then
	report "plan or task references outside .agents/plans/ (write the reason, not the ticket):"
	printf '%s\n' "$hits" >&2
fi

# Mock, stub and fake types in tests must have a compile-time interface
# assertion. With the assertion, an interface change causes a build failure.
# Without it, the change can silently alter what the test checks.
while IFS= read -r file; do
	[ -n "$file" ] || continue
	types=$(grep -oE '^type (mock|stub|fake)[A-Za-z0-9_]* ' "$file" 2>/dev/null | awk '{print $2}')
	[ -n "$types" ] || continue
	while IFS= read -r t; do
		[ -n "$t" ] || continue
		if ! grep -qE "^var _ .* = \(?\*?&?$t\b" "$file"; then
			report "$file: $t has no compile-time interface assertion (var _ Iface = (*$t)(nil))"
		fi
	done <<<"$types"
done < <(find . -name '*_test.go' -not -path './vendor/*' 2>/dev/null)

exit $status
