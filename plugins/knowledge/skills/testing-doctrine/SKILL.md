---
name: testing-doctrine
description: Testing doctrine - what makes a good test (the four pillars), observable behavior vs implementation details, mock discipline (managed vs unmanaged dependencies), test pyramid shape, and test smells. Load when designing test suites, deciding what and how to mock, or reviewing test quality.
disable-model-invocation: true
---

# Testing doctrine

Summary of *Unit Testing Principles, Practices, and Patterns* (Vladimir Khorikov). Structure conventions (naming, subtests) are in the stack skill; this one covers **what to test and how to avoid false confidence**.

## The four pillars (grade every test against them)

1. **Protection against regressions**: does it catch real bugs? Tests of trivial code (getters, mappers with no logic) score zero and have no value.
2. **Resistance to refactoring**: does it survive a refactor that preserves behavior? A test coupled to implementation details fails on rename/restructure and teaches people to ignore failed tests. *This pillar is non-negotiable; the others trade off against each other.*
3. **Fast feedback**: people stop running slow suites.
4. **Maintainability**: small, readable, no hidden machinery.

False positives (test red, behavior correct) decrease trust faster than missed bugs. If a refactor broke fifty tests but zero behavior, the tests were wrong.

## Test observable behavior, not implementation

- Assert on **outcomes visible to the caller**: return values, state changes observable through the public API, messages sent to external systems. Do not assert "method X called internal method Y".
- The unit of "unit test" is a **unit of behavior**, not a class. A test can exercise several classes that form one behavior; it is still a unit test if it is fast and isolated from out-of-process dependencies.
- If a test must know private structure to pass, the test (or the API) is wrong.

## Mock discipline (the core rule)

Divide dependencies into:

- **Managed** (owned by the app, invisible to the outside): your database, your filesystem state. **Do not mock**: use the real dependency (or in-memory/testcontainer equivalent). Mocking your own DB verifies conversation, not behavior, and misses schema/SQL bugs. Communication with managed dependencies is an implementation detail. For layered Go services, R49 in `core:engineering` leaf `contract-go-engineering.md` (when installed) narrows this rule for application-layer tests.
- **Unmanaged** (observable by external parties, contract-bound): third-party APIs, payment gateways, message buses consumed by others, sent emails. **Mock/fake these**: the communication pattern *is* the observable behavior, and tests cannot call them for real.

Corollaries:
- Mock only types you own at the boundary (wrap third-party clients in your own interface; mock the wrapper).
- Verify the *fact and payload* of the outgoing interaction (`Publish` called with correct event), not the sequence of internal calls.
- Overspecified mocks (`.Times(3)`, ordering asserts without a contract reason) break on refactoring.

## Architecture for testability

- **Humble object pattern**: split "hard to test" (I/O, UI, time, randomness) from "worth testing" (decisions). Business logic in pure functions/domain objects (test heavily, no mocks needed); thin orchestration around it (integration tests); glue too simple to break (do not test).
- Inject clocks and randomness; a `time.Sleep` in a test is a design defect (see stack skills).
- Output-based (pure function) tests > state-based > communication-based (mocks). Move code toward the left of that ranking.

## Suite shape

- Bulk: fast in-process tests of domain logic and algorithms.
- A significant set of **integration tests through real managed dependencies** (real Postgres in a container is better than a mocked repository), covering the happy path + key failure of each external touchpoint.
- A few end-to-end smoke tests. An inverted pyramid (all E2E) is slow and flaky; an all-mocks suite is fast and has no value.
- Coverage is a negative indicator only: low coverage proves gaps; high coverage proves nothing. Do not make a number the goal.

## Test smells (review checklist)

- [ ] Test breaks when internals are refactored without behavior change → coupled to implementation.
- [ ] Mocked repository/DB owned by the app → replace with real dependency.
- [ ] A test without assertions, or that asserts only "no error" on a rich result.
- [ ] Logic in tests (if/for/computation of expected values): expected values are literals; a bug in test logic hides a bug in code.
- [ ] Shared mutable fixtures coupling tests to execution order.
- [ ] Sleep-based synchronization; time-dependent expectations without an injected clock.
- [ ] Trivial tests that only add coverage (testing the language, the framework, or a mapper with no branches).
