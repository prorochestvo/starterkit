---
name: go-performance
description: Go performance doctrine - measurement-first optimization, benchmarks, pprof profiling, allocation reduction, GC tuning (GOGC/GOMEMLIMIT), and escape analysis. Load when optimizing Go code, writing benchmarks, or reviewing performance-sensitive paths.
disable-model-invocation: true
---

# Go performance

The source of this skill is *Efficient Go* (Bartłomiej Płotka). Efficiency is a requirement like all other requirements. State it, measure it and test it.

The `core:engineering` leaf `go-lint.md` enforces these items:

- missed preallocation (`prealloc`, `makezero`)
- conversions that are not necessary (`unconvert`, `mirror`)
- `fmt.Sprintf` where a cheaper call exists (`perfsprint`)

A linter can find an allocation. A linter cannot tell if that allocation is on a hot path. This skill gives the rules for that decision and for the measurement that supports it.

## Doctrine

- **Do not optimize without a measurement and a goal.** Use this sequence:
  1. Define the requirement (a latency, throughput or memory budget).
  2. Measure.
  3. Find the bottleneck.
  4. Change one thing.
  5. Measure again.

  An optimization without a before/after benchmark is a style change that adds risk.
- **Optimize at the correct level, in this order:**
  1. algorithm and data structure
  2. code (allocations, copies)
  3. runtime and GC tuning
  4. hardware

  If the algorithm is O(n²), a fix at the code level is wasted effort.
- **Readable first.** Optimize the 3% of the code that a profile identifies as hot. In all other code, clarity has priority. If an optimization makes the code less clear, add a comment that gives the benchmark delta.
- **Allocations are the most frequent cause.** In Go services, GC pressure from the allocation rate causes most "CPU" problems. A decrease in allocs/op frequently improves performance more than micro-optimization of instructions.

## Benchmarks

- Run `go test -bench=. -benchmem -run=^$ -count=10 ./pkg/`. Compare the results with `benchstat`. One run is not reliable. Report the median ± variance.
- Call `b.ReportAllocs()`. Call `b.ResetTimer()` after the setup. Use `b.Loop()` (Go 1.24+) or `for range b.N` as the loop.
- Make sure that the compiler does not remove the work: assign the results to a package-level `sink` variable.
- Use realistic inputs and sizes, with one sub-benchmark for each size (`b.Run("n=1000", ...)`). Micro-benchmarks on small, artificial data give wrong conclusions.
- Macro level: load-test the real service (k6/vegeta) and monitor the RED metrics. Micro-benchmarks do not show GC interaction, connection pools or contention.

## Profiling (pprof)

- CPU: use `go test -cpuprofile`, or `net/http/pprof` in services (`/debug/pprof/profile`). Read the profile with `go tool pprof -http=:8080`.
- Heap: use `-memprofile` or `/debug/pprof/heap`. Read `alloc_space` for problems with the allocation rate (GC pressure). Read `inuse_space` for footprint and leaks.
- Goroutine leaks: use the goroutine profile (`/debug/pprof/goroutine?debug=1`). A count that only increases is a leak.
- Contention: use the mutex and block profiles. Enable them with `runtime.SetMutexProfileFraction`/`SetBlockProfileRate`.
- Production: prefer continuous profiling (Pyroscope/Parca/Cloud Profiler) to manual reproduction. The hot path in production is rarely the path that you guessed.
- Latency: if the question is "where does the latency go" and not "what uses the CPU", use the execution tracer (`go tool trace`). It shows scheduler stalls, GC pauses and blocked goroutines.

## Common improvements (verify each with a benchmark)

- Preallocate: if the size is known, use `make([]T, 0, n)` or `make(map[K]V, n)`. Use `strings.Builder` with `Grow`.
- Reuse: use `sync.Pool` for large, short-lived objects that the code allocates frequently (buffers). In loops, reset and reuse slices (`s = s[:0]`).
- Remove copies that are not necessary:
  - `[]byte`↔`string` round-trips
  - large structs passed by value on hot paths
  - `io.ReadAll` where streaming works
- Interface boxing on hot paths: calls through `any` or small interfaces allocate and prevent inlining. Keep hot paths concrete. Generics can help.
- Escape analysis: `go build -gcflags='-m'` shows what escapes to the heap. The usual escapes are returned pointers to locals, closures and interface conversions.
- I/O: buffer (`bufio`) and batch (DB round-trips, syscalls). The number of round-trips causes latency problems more frequently than the CPU does.

## Runtime & GC

- `GOMEMLIMIT` (the soft memory limit) and `GOGC` are the two controls. In containers, set `GOMEMLIMIT` to about 90% of the cgroup limit. This value prevents OOM kills and lets the GC do less work when memory is available.
- `GOMAXPROCS` must agree with the container CPU quota (use `automaxprocs` or an explicit value). The default reads the host cores and causes throttling in Kubernetes.
- Long GC pauses almost always come from the allocation rate, not from GC tuning. Decrease allocs/op first, then tune the GC.

## Review checklist

- [ ] Each claimed optimization has a before/after benchmark (`benchstat` output in the pull request or the plan).
- [ ] The hot paths come from a profile, not from intuition.
- [ ] Cold paths have no `sync.Pool`, no unsafe and no complex optimizations. Clarity has priority there.
- [ ] The service exposes `net/http/pprof` on an internal or admin port.
- [ ] Container deployments set `GOMEMLIMIT` and a correct `GOMAXPROCS`.
