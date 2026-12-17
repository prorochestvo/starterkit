Leaf of `core:engineering` (was skill `knowledge:production-stability`). Covers: Production stability patterns - timeouts, retries with backoff and jitter, circuit breakers, bulkheads, backpressure, idempotency, health checks (liveness vs readiness), and graceful shutdown. Load when writing anything network-facing, designing integrations, or reviewing operational readiness.

# Production stability

Summary of *Release It!* (Michael Nygard). Axiom: **every external call will eventually hang, fail, or give wrong data**; the design question is what occurs then. Stability antipatterns kill systems through resource exhaustion, not through the original error.

## Failure modes to design against

- **Integration point without a timeout**: the top cause of failure. A hung remote call holds a thread/goroutine/connection; under load, held resources are exhausted and the caller fails because another service is slow.
- **Cascading failure**: a slow downstream propagates upward as *your* slowness. Slow is worse than down: down fails fast, slow accumulates.
- **Blocked resource pools**: one stuck consumer starves all pool users (DB connections, worker pools).
- **Unbounded queues and result sets**: load will disprove "it can't grow that big". Bound every queue; LIMIT or paginate every query.
- **Retry storms / self-inflicted DDoS**: synchronized retries after a short fault stop the recovering service.
- **Dogpile**: cache expiry sends many requests to the backend together (single-flight/lock the recompute).

## Stability patterns

- **Timeouts, everywhere, deliberate.** Every network call has an explicit timeout derived from its caller's budget (an endpoint with a 2s SLO cannot make three sequential 1s calls). A default of "no timeout" (many HTTP clients, DB drivers) is a bug.
- **Retries: only idempotent ops, bounded attempts, exponential backoff + jitter,** and only at ONE layer (retries at every layer multiply: 3 layers × 3 attempts = 27 calls). Obey `Retry-After`. A retry budget (max % of traffic as retries) is better than per-call tuning.
- **Circuit breaker** on important integration points: after N consecutive failures, fail fast without calling; probe occasionally (half-open); pair with a fallback (cached value, degraded response, honest error). Record every breaker state change in logs and metrics: it is incident telemetry.
- **Bulkheads**: partition resources so one dependency's failure cannot starve another: separate connection pools/worker pools per downstream, per-tenant quotas, container-level isolation.
- **Backpressure over buffering**: on overload, push back (bounded queue + reject/shed with 429/503 early at the edge); do not absorb load until collapse. Early, cheap shedding is better than late, expensive failure.
- **Idempotency**: consumers get at-least-once delivery in any retried/queued system. Put idempotency keys on mutating APIs, dedup on the consumer side, and design handlers so that processing a message twice is harmless (see the unlisted skill `knowledge:data-systems`).
- **Fail fast**: validate what you need before expensive work; if a required dependency is down (breaker open), answer immediately.

## Health & lifecycle

- Two endpoints with different jobs:
  - **Liveness** (`/ping`): "process is alive"; touches no dependency, always 200 unless the process must restart.
  - **Readiness** (`/health/check`): "can do real work"; real per-dependency probes (DB, external APIs, queues), 200 only when all are healthy. A hardcoded OK is false and hides the cause of outages.
- Probes are **cost-bounded**: probe cheap local dependencies live; probe paid/rate-limited external APIs at most once per 2–3 hours, serving the cached result and its age between probes.
- **Graceful shutdown**: stop accepting new work, drain in-flight work within a deadline, then exit. In-flight work lost on SIGTERM is a data bug, not an ops detail.
- Startup: fail fast on invalid config (a missing env is an immediate fatal error, not a degraded process).

## Observability minimum

- Logs: structured, with request/correlation IDs across service boundaries; error logs carry enough context to act (what operation, what input class, what downstream). Log volume is a cost: no per-item info logs in hot loops.
- Metrics: RED per endpoint (rate, errors, duration histogram) + saturation of every pool (connections, workers, queue depth) + breaker states. Alert on symptoms (SLO burn); page only on user impact.
- Every timeout/retry/breaker decision is observable: when the system degrades, the *why* must be readable from telemetry, without reconstruction.

## Review checklist

- [ ] Every network call: explicit timeout, derived from the caller's budget.
- [ ] Retries: idempotent-only, bounded, jittered backoff, single layer.
- [ ] Every queue/pool/result set bounded; overload path defined (shed/reject, not absorb).
- [ ] External integration points have a breaker or a documented reason not to.
- [ ] Liveness + readiness endpoints per the doctrine above; probes cost-bounded.
- [ ] Graceful shutdown drains in-flight work.
- [ ] Mutating endpoints idempotent or idempotency-keyed.
