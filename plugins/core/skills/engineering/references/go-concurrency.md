Leaf of `core:engineering` (was skill `stack-go:concurrency`). Covers: Go concurrency doctrine - goroutine lifecycle ownership, channels vs mutexes, context propagation, cancellation, bounded concurrency patterns (worker pool, pipeline, fan-out/fan-in, semaphore), memory model, and race discipline. Load when writing or reviewing concurrent Go code.

# Go concurrency

The sources of this skill are *Effective Concurrency in Go* (Burak Serdar) and
the Go memory model. Concurrency is a correctness problem first. It is a
performance tool second.

`golangci-lint` with the config of `go-lint.md` reports the mechanical
defects. Do not report or restate them. Examples:

- a copy of a mutex (`govet` copylocks)
- `WaitGroup.Add` inside the goroutine (`staticcheck` SA2000)
- a missed `cancel()` (`govet` lostcancel)
- a context in a struct field (`containedctx`)
- a context that does not inherit from the context of the caller
  (`contextcheck`)

The rules below cover what the linter cannot check: ownership, lifetime and
whether the design is correct.

## Doctrine

- **Each goroutine has an owner and a stop condition.** Before you write
  `go f()`, answer three questions:
  1. Which code waits for the goroutine?
  2. How does the goroutine get the signal to stop?
  3. Where does its result or error go?

  If one answer is missing, the goroutine is a leak.
- **Concurrency is not parallelism.** Structure the program as independent
  concerns. The runtime decides the parallelism. Do not add goroutines for
  speed before you measure (see the unlisted skill `stack-go:performance`).
- **Channels transfer, mutexes protect.** The Go proverb is "Don't communicate
  by sharing memory; share memory by communicating". The proverb has a limit.
  A mutex that protects a struct field is simpler and faster than a channel
  that does the same job. Use channels to transfer ownership, to send signals
  and to connect pipeline stages. Use mutexes to protect state in place.
- **Shared variables need a happens-before relation.** If two goroutines access
  the same variable, they need a synchronization edge: a channel operation, a
  mutex, `sync.Once`, `WaitGroup.Wait` or an atomic operation. A test that
  passes does not prove that the code obeys the memory model.
- **`-race` is mandatory in tests.** You can also run a `-race` build in
  staging. The race detector reports only the races that execute. A run with no
  report does not prove that the code has no races. Design the code to be
  correct. Use the detector only to find the defects that the design missed.
  `-race` needs CGO; see `go-conventions.md` for the command settings.

## Cancellation & context

- Pass `context.Context` through the call chain as the first parameter. Do not
  keep it in a struct field. Exception: a request-scoped type that is created
  for one request and discarded with that request.
- Each blocking operation in a goroutine must be interruptible:
  - Use `select` on `ctx.Done()` together with the channel operation.
  - Pass the context to I/O APIs.
  - For a long wait, use `NewTimer`, not `Sleep` alone.
- The function that creates a context with `WithCancel`/`WithTimeout` is the
  owner of `cancel()`. Call `defer cancel()` in that function.
- Put only request-scoped, cross-cutting data in a context, for example trace
  IDs and the auth principal. Pass configuration and dependencies through
  parameters or constructors.

## Channel discipline

- **The sender closes the channel.** The receiver must not close it. A close
  tells all receivers that no more values come. A close does not release a
  resource. It is not necessary to close a channel that the goroutines no
  longer read.
- Use an unbuffered channel by default. Set a buffer size only from a stated
  requirement. Examples: burst absorption, a rate mismatch between the sender
  and the receiver. If a buffer stops a deadlock, the buffer hides the deadlock
  and does not remove it.
- A `select` with a `default` case is a poll: it does not block. A `select`
  without a `default` case blocks. Make sure that the code uses the one you
  intend.
- A `nil` channel blocks forever. Use a `nil` channel only to disable a
  `select` case at run time. In all other code, a `nil` channel is a defect.

## Patterns (bounded by default)

- **Worker pool**: Start a fixed number N of workers that range over a jobs
  channel. Close the jobs channel to stop the workers. Collect the errors
  through a results channel or `errgroup`.
- **`errgroup.Group`** (`golang.org/x/sync/errgroup`): This is the default for
  structured concurrency. Call `g.Go` for each task. The first error cancels
  the group context. `g.Wait()` waits for all tasks. Use `g.SetLimit(n)` to
  bound the fan-out.
- **Pipeline**: Connect the stages with channels. Each stage owns its output
  channel and closes it when its input has no more values. In each stage, use
  `select` on `ctx.Done()` to propagate cancellation.
- **Fan-out/fan-in**: Distribute the work to N goroutines. Merge the results
  through one channel. Close that channel after `wg.Wait()` in a separate
  goroutine.
- **Semaphore**: Use a `chan struct{}` of capacity N (or `x/sync/semaphore`) to
  bound concurrent access to a resource.
- **Unbounded fan-out**: One goroutine for each item of user-controlled input,
  with no limit, is a denial-of-service defect. If the input size is not
  fixed, bound the fan-out. `golangci-lint` does not report an unbounded
  fan-out, because the limit can be set in a different part of the function.
  Check it during the review.

## sync primitives

- `sync.Mutex`:
  - Keep each critical section small.
  - Do not copy a struct that contains a mutex. Use pointer receivers for a
    type that embeds a mutex.
  - Do not lock a mutex again in the goroutine that holds it. A Go mutex is not
    reentrant.
- `sync.RWMutex`: Use it only when a profile shows read contention. With low
  contention it is slower than `Mutex`. It also permits a deadlock when a
  goroutine that holds the read lock requests the write lock.
- `sync.Once`: Use it for lazy initialization.
- `sync.WaitGroup`: Call `Add` before you start the goroutine. Call `Done` with
  `defer` inside the goroutine.
- `atomic`: Use it only for counters and flags. If two atomic values must stay
  consistent with each other, use a mutex.
- `sync.Map` is for a cache where most operations add entries and each
  goroutine uses a separate key set. The default is a `map` that a mutex
  protects.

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
