Leaf of `core:engineering` (was skill `knowledge:mongodb-modeling`). Covers: MongoDB data modeling and operations - embedding vs referencing decisions, schema patterns, index rules (ESR), write concerns and durability, aggregation discipline, and antipatterns (unbounded arrays, hot documents). Load when designing MongoDB schemas or reviewing MongoDB usage.

# MongoDB modeling & operations

Summary of *MongoDB: The Definitive Guide* (Chodorow) and current MongoDB practice. The primary rule: **data that is accessed together is stored together**. Model around query patterns, not normalized entities.

## Embedding vs referencing

Embed when:
- The same operations access the child with the parent (order + its lines).
- The child has no meaning outside the parent.
- The set is **bounded and small** (tens, not thousands).
- You need atomic updates of parent+children (single-document updates are atomic).

Reference when:
- The set is unbounded or only grows (events, comments, logs).
- The child is queried independently or shared by many parents.
- The parent is hot and the child changes often (separation decreases write amplification).

Hybrid (extended reference): embed with the reference the few fields you always need (`{userId, userName}`), and accept the update fan-out when a copied field changes. Copy only slow-changing fields.

## Antipatterns

- **Unbounded arrays**: an array that grows without limit (all events on a device doc). Documents grow toward the 16MB cap, each append rewrites more, and indexes on the array bloat. Fix: one document per item, or the **bucket pattern** (one doc per device per hour/day with a capped array).
- **Treating MongoDB as relational**: normalizing everything into id-only docs and "joining" with `$lookup` per request. `$lookup` is for occasional analytics, not the hot path; if each read needs three lookups, the model is wrong (or the workload is relational: use Postgres).
- **Hot single document**: a global counter/config doc that each request writes. Document-level concurrency serializes on it. Shard the counter (N docs summed on read) or move it out.
- **Massive negation queries**: `$ne`/`$nin`/`$not` cannot use indexes selectively.
- **Schemaless as no-schema**: "flexible schema" means the *application* owns the schema. Enforce it: schema validation (`$jsonSchema`) on collections, a versioned migration strategy (schema-version field + lazy migration), and typed structs in code.

## Indexing

- **ESR rule** for compound indexes: **E**quality fields first, then **S**ort fields, then **R**ange fields. `find({status: "A", ts: {$gt: x}}).sort({created: -1})` needs `{status: 1, created: -1, ts: 1}`.
- The prefix rule applies as in B-trees: `{a: 1, b: 1}` serves queries on `a`, not on `b` alone.
- Covered queries: if all projected fields are in the index, no document fetch occurs.
- Each index costs writes and RAM (indexes must fit in the working set). Review with `$indexStats` and drop unused ones.
- `explain("executionStats")`: `totalDocsExamined` must be close to `nReturned`; a large ratio means a scan or a bad index. `COLLSCAN` on a large collection in the hot path is a finding.
- Multikey (array) indexes have one entry per element: an index on a 1000-element array field writes 1000 entries per document.

## Durability & consistency

- Write concern is a per-operation choice: `w: "majority"` for data you cannot lose; `w: 1` accepts rollback on failover. Read concern/preference is also per operation: secondary reads are **stale reads**, so use them only where staleness is explicitly acceptable.
- Multi-document transactions exist but are expensive. If you need them everywhere, that is a sign that the workload is relational. Prefer models where the invariant is in one document (see embedding).
- Idempotent writes (upserts with deterministic `_id`) survive retries. `retryWrites=true` covers single ops, not read-modify-write races, so use `findOneAndUpdate` with operators (`$inc`, `$push`) instead of read-then-set.

## Aggregation discipline

- Put `$match` and `$project` as early as possible (use indexes, shrink the stream), and `$lookup`/`$unwind` late and rarely.
- A pipeline that reshapes entire collections on the hot path is ETL. Precompute instead (materialized view pattern: incremental `$merge`).
- `allowDiskUse` shows that the pipeline is larger than RAM: acceptable for batch, a bug in request paths.

## Checklist

- [ ] The top queries of each collection (written down) justify its design, not entity purity.
- [ ] No unbounded arrays. Each embedded set has a named growth path.
- [ ] Compound indexes follow ESR. `explain` ratios are checked on new hot queries.
- [ ] Write/read concerns are explicit per operation class. Stale-read tolerance is documented.
- [ ] Schema validation is active. A schema version field is present from day one.
