Leaf of `core:engineering` (was `common-contracts` `references/src-health-check.md`). Covers: A new long-running service, or its health endpoints (`/ping`, `/health/check`).

# Health-check contract

Each new long-running service ships two endpoints:

- `/ping`: liveness only. It does no dependency work, is cheap, and normally returns `200`.
- `/health/check`: readiness. It verifies that the service can do its job.

A hardcoded readiness `ok` is not acceptable.

If an existing service lacks one of the endpoints, state the gap in the
report. Do not add the endpoints unless a request or a plan asks for
them. The addition of the pair to an existing service is a separate
task, not a side effect of unrelated work.

## Dependency contract

Each external dependency owns a cheap, real, read-only health probe and
a stable unique name. The inspector depends only on a minimal interface
such as:

``` go
type service interface {
    Name() string
    CheckUP(context.Context) error
}
```

Examples:

- SQL: a connection ping, plus a trivial query when it is necessary to prove that queries work.
- Repository: a real read in a rolled-back or read-only path that proves the required schema and access.
- Messaging bot API: the cheapest authenticated identity call.
- External API or AI: the cheapest authenticated probe.
- Registry: check the members and aggregate the failures.

Do not change application state during a health check. Keep the probes isolated.

## Inspector

The aggregator:

- has a timeout for the full sweep;
- checks each registered dependency, even when one fails;
- reports each dependency separately as `ok` or an error reason;
- treats a panic as an unhealthy response and does not crash the process;
- accepts dependencies explicitly at construction.

A slow or dead dependency must not hang the endpoint.

## Cost and freshness

Cheap local dependencies can be checked on each readiness call. Monitor
polling must not multiply calls to paid or rate-limited external
providers. Cache the last health result of such a provider for a bounded
interval (approximately hours, not days) and report its age.

Do not store health verdicts as history. Monitoring and history belong
to the monitoring system, not to the service.

## Response and exposure

Return a machine-readable report for each component and an overall
healthy or unhealthy result. Keep component names stable.

Do not let dependency errors show credentials, DSNs, tokens, raw URLs
that contain secrets, or sensitive internal values. Apply the common
redaction contract.

Expose detailed readiness only where it is operationally appropriate. If
the report shows internal topology, protect it. Keep liveness simple.

## Tests

For each dependency, add a test that makes only that dependency fail.
The test checks that the endpoint still answers within its timeout, that
the failed component is unhealthy, and that the other components are
`ok`.
