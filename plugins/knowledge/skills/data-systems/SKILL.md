---
name: data-systems
description: Data systems fundamentals - transactions and isolation levels, replication and replication lag, exactly-once myths and idempotent consumers, outbox pattern, event logs vs queues, partitioning, and storage engine trade-offs. Load when choosing storage/messaging, designing cross-service data flows, or debugging consistency issues.
disable-model-invocation: true
---

# Data systems fundamentals

Summary of *Designing Data-Intensive Applications* (Martin Kleppmann). Main theme: **the guarantees you assume are stronger than the guarantees you configured.**

## Transactions & isolation

- Default isolation is not serializable: Postgres/MySQL default to Read Committed / Repeatable Read. Know what your level does NOT prevent:
  - **Lost update**: two read-modify-writes interleave and one is lost. Fix: atomic ops (`UPDATE ... SET x = x + 1`), `SELECT FOR UPDATE`, or optimistic version checks.
  - **Write skew**: two transactions each check a condition, then write different rows and together break the invariant (two doctors both go off-call). Fix: serializable isolation, or materialize the conflict into a lockable row/constraint.
  - **Phantoms**: a row lock cannot protect a predicate ("no booking overlaps") on rows that do not exist yet; use serializable or an exclusion constraint.
- Rule: state each multi-step invariant and name its enforcement mechanism (constraint > atomic op > lock > serializable). "The code checks first" is not a mechanism under concurrency.
- Long transactions hold locks and block vacuum-style maintenance: keep them short and free of network I/O.

## Replication

- **Replication lag is not an edge case.** Async replicas are always behind (ms to minutes under load). Read-your-own-writes fails when reads hit replicas: route the writer's later reads to the primary, or use token/LSN-based read-after-write.
- Failover of an async primary can **lose acknowledged writes**. If a write must survive failover, it needs synchronous/quorum acknowledgment, which costs latency. Choose per data class, not globally.
- Monotonic reads: a user moving between replicas can see time go backwards; pin sessions if it matters.

## Messaging: the exactly-once myth

- Delivery is **at-least-once** in all practical systems (retries after unacked processing). "Exactly-once delivery" in marketing means "at-least-once + dedup/transactional processing".
- So each consumer is **idempotent**: dedup by message/idempotency key, upserts instead of inserts, version checks. Design the handler so processing a message twice is harmless; this is a requirement, not an optimization.
- **Dual-write causes defects**: if you write to the DB *and* publish to a broker separately, one will eventually succeed alone (ghost or missed events). Fix: **transactional outbox**. Write the event to an outbox table in the same DB transaction. A relay (poller or CDC/Debezium) publishes it. See `knowledge:ddd-tactical`.
- **Log (Kafka-style) vs queue (RabbitMQ/SQS-style)**: a log keeps ordered history, consumers track offsets, replay is possible, order is per partition. A queue deletes on ack and gives per-message routing, retry and DLQ. Use a log for replay, fan-out or ordering, and a queue for task distribution with per-task retry.
- Ordering guarantees are per-partition/per-key only. Cross-key ordering does not exist at scale. Pick partition keys that align with the invariant (all events of one aggregate go to the same partition).

## Storage engines & derived data

- **B-tree** (Postgres/MySQL): read-optimized, in-place updates. **LSM** (RocksDB/Cassandra/ClickHouse-ish): write-optimized, compaction cost later. B-trees are a bad fit for high-ingest workloads, and LSMs for read-heavy point lookups.
- **OLTP vs OLAP**: use row stores for transactional point access, column stores to scan aggregates over millions of rows. Reporting queries on the OLTP primary cause database failure: replicate/ETL to a replica or warehouse.
- **Derived data is rebuildable**: caches, search indexes, materialized views and read models are projections of a source of truth. For each, answer: how is it invalidated/updated, how stale may it be, how do we rebuild it from zero? A cache without an invalidation plan causes an incident later (see the dogpile note in `core:engineering` leaf `production-stability.md`).
- Schema evolution: producers and consumers deploy independently, so formats must be backward/forward compatible (additive fields, no repurposed tags/names). This applies to APIs, events and stored blobs.

## Partitioning (sharding)

- Partition by key (hash for even spread, range for range queries). A hot key (celebrity problem) defeats hashing; know your skew.
- Secondary indexes across partitions are scatter/gather. Re-partitioning is a project, not a config change. Delay sharding until a single node with replicas cannot carry the load; most systems never need it.

## Checklist

- [ ] Each multi-step invariant has a named enforcement mechanism (constraint / atomic op / lock / serializable).
- [ ] Reads after writes: routing handles replication lag where it matters.
- [ ] Each consumer is idempotent. Each DB+broker write pair goes through an outbox.
- [ ] Each cache/read model has invalidation, a staleness bound, and a rebuild plan.
- [ ] Event/API schemas evolve additively; compatibility is tested.
- [ ] No analytics scans on the OLTP primary.
