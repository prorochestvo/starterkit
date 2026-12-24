Leaf of `core:engineering`. Covers: Production stability patterns - timeouts, retries with backoff and jitter, circuit breakers, bulkheads, backpressure, idempotency, health checks (liveness vs readiness), and graceful shutdown. Load when writing anything network-facing, designing integrations, or reviewing operational readiness.

# Production stability

Source: *Release It!* (Michael Nygard). Every external call will eventually
hang, fail, or give wrong data. Design for what happens then.

## Failure modes to design against

- **Integration point without a timeout**: the top cause of failure.
- **Slow is worse than down.** A slow downstream propagates upward as your slowness.
- **Unbounded queues and result sets.** Bound every queue. Use LIMIT or paginate every query.
- **Retry storms.** Synchronized retries stop a recovering service.
- **Dogpile.** On cache expiry, use single-flight or a lock for the recompute.

## Stability patterns

- **Timeouts, everywhere, deliberate.** Every network call has an explicit timeout
  derived from its caller's budget. "No timeout" as a default (many HTTP clients,
  DB drivers) is a bug.
- **Retries**: only idempotent operations, bounded attempts, exponential backoff
  with jitter, at ONE layer (3 layers x 3 attempts = 27 calls). Obey `Retry-After`.
  Prefer a retry budget (maximum share of traffic as retries) to per-call tuning.
- **Circuit breaker** on important integration points: after N consecutive
  failures, fail fast, probe in half-open state, pair with a fallback (cached
  value, degraded response, honest error). Log and meter every state change.
- **Bulkheads**: separate connection pools and worker pools for each downstream;
  per-tenant quotas.
- **Backpressure over buffering**: a bounded queue, and reject or shed early at
  the edge with 429/503. Do not absorb load until collapse.
- **Idempotency**: assume at-least-once delivery. Put idempotency keys on mutating
  APIs, dedup on the consumer side, and make processing a message twice harmless.
- **Fail fast**: if a required dependency is down (breaker open), answer immediately.

## Health & lifecycle

- **Liveness** (`/ping`): the process is alive. It touches no dependency and always returns 200
  unless the process must restart.
- **Readiness** (`/health/check`): real per-dependency probes (DB, external APIs,
  queues). It returns 200 only when all are healthy. A hardcoded OK is false.
- Probes are **cost-bounded**: probe cheap local dependencies live. Probe paid or
  rate-limited external APIs at most once per 2-3 hours, and serve the cached
  result and its age between probes.
- **Graceful shutdown**: stop accepting new work, drain in-flight work within a
  deadline, then exit. In-flight work lost on SIGTERM is a data bug.
- Startup: fail fast on invalid config. A missing env is an immediate fatal error.

## Observability minimum

- Logs are structured and carry request or correlation IDs across service
  boundaries. Error logs carry enough context to act. No per-item info logs in hot loops.
- Metrics: RED per endpoint (rate, errors, duration histogram), saturation of
  every pool (connections, workers, queue depth), and breaker states. Alert on
  symptoms (SLO burn). Page only on user impact.
- Every timeout, retry and breaker decision is observable.

## Review checklist

- [ ] Every network call: explicit timeout, derived from the caller's budget.
- [ ] Retries: idempotent-only, bounded, jittered backoff, single layer.
- [ ] Every queue/pool/result set bounded; overload path defined (shed/reject, not absorb).
- [ ] External integration points have a breaker or a documented reason not to.
- [ ] Liveness + readiness endpoints per the doctrine above; probes cost-bounded.
- [ ] Graceful shutdown drains in-flight work.
- [ ] Mutating endpoints idempotent or idempotency-keyed.
