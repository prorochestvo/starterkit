Leaf of `core:engineering`. Covers: Go concurrency doctrine - goroutine lifecycle ownership, channels vs mutexes, context propagation, cancellation, bounded concurrency patterns (worker pool, pipeline, fan-out/fan-in, semaphore), memory model, and race discipline. Load when writing or reviewing concurrent Go code.

# Go concurrency

Sources: *Effective Concurrency in Go* (Burak Serdar) and the Go memory model.
`golangci-lint` with the config of `go-lint.md` reports the mechanical defects
(mutex copy, `WaitGroup.Add` in the goroutine, missed `cancel()`, context in a
struct field, a context that does not inherit from the caller). Do not report
them. The rules below cover ownership, lifetime and design.

## Doctrine

- **Each goroutine has an owner and a stop condition.** Before you write
  `go f()`, answer: which code waits for it, how does it get the stop signal,
  where do its result or error go? If one answer is missing, the goroutine is a leak.
- **Do not add goroutines for speed before you measure.**
- **Channels transfer, mutexes protect.** Use channels to transfer ownership, to
  send signals and to connect pipeline stages. Use a mutex to protect a struct
  field in place.
- **Shared variables need a happens-before relation** (channel operation, mutex,
  `sync.Once`, `WaitGroup.Wait`, atomic). A passing test does not prove it.
- **`-race` is mandatory in tests.** It reports only the races that execute, so
  design the code to be correct. `-race` needs CGO; see `go-conventions.md` for
  the command settings.

## Cancellation & context

- Pass `context.Context` as the first parameter. Do not keep it in a struct
  field, except in a request-scoped type that is discarded with the request.
- Each blocking operation in a goroutine must be interruptible: `select` on
  `ctx.Done()`, pass the context to I/O APIs, use `NewTimer` and not `Sleep`
  for a long wait.
- The function that creates a context with `WithCancel`/`WithTimeout` calls
  `defer cancel()`.
- Put only request-scoped, cross-cutting data in a context (trace IDs, the auth
  principal). Pass configuration and dependencies through parameters or constructors.

## Channel discipline

- The sender closes the channel. The receiver does not.
- Use an unbuffered channel by default. Set a buffer size only from a stated
  requirement (burst absorption, a rate mismatch). A buffer that stops a
  deadlock hides it.
- A `select` with `default` is a poll. Make sure that the code uses the one you intend.
- Use a `nil` channel only to disable a `select` case at run time.

## Patterns (bounded by default)

- **Worker pool**: N workers range over a jobs channel. Close the jobs channel to stop them.
- **`errgroup.Group`** (`golang.org/x/sync/errgroup`) is the default for
  structured concurrency. Use `g.SetLimit(n)` to bound the fan-out.
- **Pipeline**: each stage owns its output channel, closes it when its input has
  no more values, and uses `select` on `ctx.Done()`.
- **Fan-out/fan-in**: close the merged channel after `wg.Wait()` in a separate goroutine.
- **Semaphore**: a `chan struct{}` of capacity N, or `x/sync/semaphore`.
- **Unbounded fan-out**: one goroutine for each item of user-controlled input,
  with no limit, is a denial-of-service defect. The linter does not report it.
  Check it during the review.

## sync primitives

- `sync.Mutex`: keep each critical section small. Use pointer receivers for a
  type that embeds a mutex. A Go mutex is not reentrant.
- `sync.RWMutex`: use it only when a profile shows read contention. A goroutine
  that holds the read lock and requests the write lock deadlocks.
- `sync.WaitGroup`: call `Add` before you start the goroutine. Call `Done` with
  `defer` inside the goroutine.
- `atomic`: only for counters and flags. If two atomic values must stay
  consistent with each other, use a mutex.
- `sync.Map`: only for a cache where most operations add entries and each
  goroutine uses a separate key set. The default is a `map` that a mutex protects.

## Review checklist

- [ ] Each `go` statement has an identified owner, stop signal and error path.
- [ ] Each channel has a known sender, receiver and closer, and a capacity with
      a stated reason.
- [ ] Each `select` loop includes `ctx.Done()`, or the code documents the
      reason for its absence.
- [ ] The fan-out is bounded (`SetLimit`, pool, semaphore) when the input size
      is not fixed.
- [ ] Each shared mutable state has a synchronization edge. `-race` runs in CI.
- [ ] A blocking send or receive cannot cause a deadlock on an early return
      path. Check the order of the deferred close and cancel calls.
