---
name: postgres-performance
description: PostgreSQL performance doctrine - EXPLAIN analysis, index selection (btree/GIN/GiST/BRIN, partial, covering), connection pooling, autovacuum and bloat, configuration essentials, and lock diagnostics. Load when queries are slow, designing indexes, or operating Postgres under load.
disable-model-invocation: true
---

# PostgreSQL performance

Summary of *PostgreSQL High Performance Cookbook* and current Postgres practice. First rule: **measure on realistic data**; the planner behaves differently at 1K rows and at 10M.

## Reading queries

- `EXPLAIN (ANALYZE, BUFFERS)` is the tool; run it on production-sized data. Warning signs: Seq Scan on a large table with a selective filter; estimated rows that differ from actual by orders of magnitude (stale stats → `ANALYZE`, or correlated columns → `CREATE STATISTICS`); Sort/Hash that spills to disk (`work_mem`); a nested loop over a huge outer set.
- `pg_stat_statements` is mandatory in each deployment: find the top total-time queries. The worst is usually an average query that runs 10K/min, not the slow report.
- `auto_explain` with a threshold records plans you cannot reproduce.

## Indexing

- **B-tree** (default): equality/range, leftmost-prefix rule for composite indexes. `(a, b)` serves `WHERE a = ?` and `WHERE a = ? AND b = ?`, not `WHERE b = ?` alone. Column order: equality columns first, then range.
- **Partial indexes** for hot subsets: `CREATE INDEX ... WHERE status = 'pending'`. It is small, cheap to maintain, and fits the queue-poll query.
- **Covering** (`INCLUDE`) permits index-only scans on hot reads; needs vacuum to keep the visibility map current.
- **GIN** for `jsonb` containment, arrays, full-text; **GiST** for ranges/geometry/exclusion constraints; **BRIN** for huge append-only tables ordered by the indexed column (timestamps): kilobytes instead of gigabytes.
- An expression index must match the expression of the query exactly (`lower(email)`).
- Each index adds cost to each write and vacuum: review `pg_stat_user_indexes.idx_scan` and drop unused ones. Do not index FK columns blindly; index those that your joins and cascades traverse (usually yes, but verify).
- Always use `CREATE INDEX CONCURRENTLY` in production; it can fail and leave an INVALID index: check and re-run.

## Connections

- Postgres connections are processes: hundreds of idle connections use memory and load the scheduler. Size service-side pools deliberately (see `core:engineering` leaf `go-mistakes.md` for `database/sql` settings); put PgBouncer (transaction mode) in front when many services share one cluster.
- Transaction-mode pooling breaks session state (prepared statements, `SET`, advisory locks). Know what your driver does.
- Monitor `pg_stat_activity` for `idle in transaction`. These hold locks and block vacuum; end them with `idle_in_transaction_session_timeout`.

## Vacuum & bloat

- With MVCC, UPDATE/DELETE leave dead tuples; autovacuum reclaims them. Do not disable it: tune it.
- High-churn tables (queues, counters): lower `autovacuum_vacuum_scale_factor` (e.g. 0.01) per table so vacuum runs frequently and cheaply.
- Bloat symptoms: table/index size grows while row count does not; index-only scans degrade. Monitor with pgstattuple; fix bloat with `pg_repack` (online), not plain `VACUUM FULL` (exclusive lock).
- Long-running transactions (and abandoned replication slots) hold back the xmin horizon and block all vacuum cluster-wide; alert on both.
- HOT updates: updates that do not touch indexed columns avoid index churn: another reason not to over-index.

## Configuration essentials

- `shared_buffers` ~25% RAM; `effective_cache_size` ~70% (planner hint only); `work_mem` is per sort/hash node per query: size it for concurrency, not generously.
- `random_page_cost` ≈ 1.1 on SSD/NVMe (default 4 assumes spinning disks and makes the planner avoid index scans).
- WAL: set `max_wal_size` large enough that checkpoints are time-driven (`checkpoint_timeout`), not size-driven. Use `synchronous_commit = off` only for data where you can accept the loss of milliseconds of writes.
- Log slow queries: `log_min_duration_statement` (e.g. 200ms) + `log_lock_waits = on`.

## Locks & hot rows

- Writers do not block readers (MVCC), but writers serialize on the same row; single-row counters and "grab the next job" patterns become very slow under concurrency.
- Queue pattern: `SELECT ... FOR UPDATE SKIP LOCKED LIMIT n`. Workers take disjoint rows without blocking each other.
- Lock queues cascade: an `ALTER TABLE` waiting behind a long SELECT blocks *everything* after it. Run DDL with `lock_timeout` set (fail fast, retry) during low traffic.
- Diagnose with `pg_locks` joined to `pg_stat_activity`; alert on lock waits, not only CPU.

## Checklist

- [ ] `pg_stat_statements` enabled; top queries reviewed, not guessed.
- [ ] Each new query on a large table has an `EXPLAIN (ANALYZE, BUFFERS)` from realistic data in the PR/plan.
- [ ] Indexes justified by a query, created `CONCURRENTLY`, unused ones dropped.
- [ ] Pool sizes explicit at app and infra level; `idle in transaction` bounded.
- [ ] Autovacuum tuned per hot table; xmin-horizon alerts exist (long transactions, stale slots).
- [ ] DDL migrations state their lock level and run with `lock_timeout`.
