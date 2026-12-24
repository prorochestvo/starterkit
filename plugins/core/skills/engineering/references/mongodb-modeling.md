Leaf of `core:engineering`. Covers: MongoDB data modeling and operations - embedding vs referencing decisions, schema patterns, index rules (ESR), write concerns and durability, aggregation discipline, and antipatterns (unbounded arrays, hot documents). Load when designing MongoDB schemas or reviewing MongoDB usage.

# MongoDB modeling & operations

Sources: *MongoDB: The Definitive Guide* (Chodorow) and current MongoDB practice.
Data that is accessed together is stored together. Model around query patterns,
not normalized entities.

## Embedding vs referencing

- Embed when the child is accessed with the parent, has no meaning outside it,
  the set is bounded and small (tens, not thousands), or you need atomic updates
  of parent and children.
- Reference when the set is unbounded or only grows, the child is queried
  independently or shared, or the parent is hot and the child changes often.
- Hybrid (extended reference): embed the few slow-changing fields that you always
  need (`{userId, userName}`) and accept the update fan-out when a copied field changes.

## Antipatterns

- **Unbounded arrays.** Use one document per item, or the bucket pattern (one
  document per device per hour or day with a capped array).
- **MongoDB as relational.** `$lookup` is for occasional analytics, not the hot
  path. If each read needs three lookups, the model is wrong, or the workload is
  relational (use Postgres).
- **Hot single document.** A global counter or config document that each request
  writes serializes on it. Shard the counter (N documents summed on read) or move it out.
- **Negation queries** (`$ne`, `$nin`, `$not`) cannot use indexes selectively.
- **Schemaless as no-schema.** The application owns the schema. Enforce it with
  `$jsonSchema` validation, a schema-version field with lazy migration, and typed
  structs in code.

## Indexing

- **ESR rule** for compound indexes: Equality fields first, then Sort, then
  Range. `find({status: "A", ts: {$gt: x}}).sort({created: -1})` needs
  `{status: 1, created: -1, ts: 1}`.
- Each index costs writes and RAM. Review with `$indexStats` and drop unused indexes.
- In `explain("executionStats")`, `totalDocsExamined` must be close to
  `nReturned`. `COLLSCAN` on a large collection in the hot path is a finding.
- A multikey index writes one entry per array element.

## Durability & consistency

- Write concern is a per-operation choice: `w: "majority"` for data you cannot
  lose. Secondary reads are stale reads: use them only where staleness is
  explicitly acceptable.
- Multi-document transactions are expensive. If you need them everywhere, the
  workload is relational. Prefer models where the invariant is in one document.
- Use idempotent writes (upserts with deterministic `_id`). `retryWrites=true`
  does not cover read-modify-write races: use `findOneAndUpdate` with operators
  (`$inc`, `$push`), not read-then-set.

## Aggregation discipline

- Put `$match` and `$project` as early as possible. Put `$lookup` and `$unwind` late and rarely.
- A pipeline that reshapes whole collections on the hot path is ETL. Precompute
  with a materialized view (incremental `$merge`).
- `allowDiskUse` is acceptable for batch and a bug in request paths.

## Checklist

- [ ] The top queries of each collection (written down) justify its design, not entity purity.
- [ ] No unbounded arrays. Each embedded set has a named growth path.
- [ ] Compound indexes follow ESR. `explain` ratios are checked on new hot queries.
- [ ] Write/read concerns are explicit per operation class. Stale-read tolerance is documented.
- [ ] Schema validation is active. A schema version field is present from day one.
