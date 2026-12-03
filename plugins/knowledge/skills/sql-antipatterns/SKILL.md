---
name: sql-antipatterns
description: SQL schema and query antipattern catalog - comma-separated lists, EAV, polymorphic FKs, multicolumn sprawl, floating money, enum-in-check, index misuse, NULL traps, GROUP BY violations, N+1, and injection. Load when designing schemas, writing migrations, or reviewing SQL.
paths:
  - "**/*.sql"
  - "**/migrations/**"
---

# SQL antipatterns (review catalog)

Summary of *SQL Antipatterns* (Bill Karwin). Each entry gives the antipattern, why it fails, and the fix. Some have legitimate uses; the error is to use them by default.

## Schema design

- **Comma-separated lists in a column** (`tags = 'a,b,c'`): no index, no FK, no join, and queries need LIKE scans. Fix: intersection (junction) table. Exception: opaque display-only data, or a deliberately denormalized cache with the source of truth elsewhere.
- **Multicolumn sprawl** (`phone1, phone2, phone3`): arbitrary limit, and queries OR over N columns. Fix: dependent table, one row per value.
- **Entity-Attribute-Value** (`entity_id, attr_name, attr_value`): no types, no NOT NULL, no FK, and very complex pivot queries. Fix: model known attributes as columns, subtype tables (class-table or single-table inheritance) for variants, and a `jsonb` column for truly dynamic attributes; promote indexed/queried fields to real columns.
- **Polymorphic association** (`commentable_type + commentable_id`): no real FK; integrity by convention only. Fix: separate FK columns (nullable, CHECK exactly-one-set) or junction tables per parent type.
- **FK-less "for flexibility"**: orphans accumulate without a signal, and app-side checks race. Fix: real constraints (executable documentation). Choose cascades deliberately (`ON DELETE RESTRICT` default; `CASCADE` only where child data has no owner without the parent).
- **Enum in a CHECK / DB enum for volatile sets**: a new value needs a migration (or `ALTER TYPE`), and you cannot attach metadata. Fix: reference (lookup) table with FK. DB enums are acceptable for truly closed sets (days of week).
- **Floating-point money** (`FLOAT`): rounding errors accumulate. Fix: `NUMERIC(p,s)` or integer minor units.
- **Images/blobs in rows by default**: backups and memory use grow. Put files in object storage and the path + checksum in the DB, unless the requirement is transactional integrity of the bytes.
- **Pseudokey neurosis**: an effort to get gap-free IDs. Gaps are normal (rollbacks, concurrency). Do not reuse or renumber keys.
- **ID everywhere without natural keys considered**: surrogate PKs are a good default. But add UNIQUE constraints on the real natural key (email, code), or duplicates will occur.

## Query traps

- **Fear of NULL**: `x <> 'value'` drops NULL rows without a signal; `NULL = NULL` is not true. Use `IS [NOT] DISTINCT FROM`, `COALESCE`, and explicit `IS NULL` branches. Do not invent magic values (-1, '1900-01-01') to avoid NULL. That is worse.
- **Ambiguous GROUP BY**: selecting non-aggregated columns not in GROUP BY (MySQL's loose mode picks arbitrary values). Each selected column must be grouped, aggregated, or functionally dependent on the group key. "Latest row per group" = window function (`ROW_NUMBER() OVER (PARTITION BY ... ORDER BY ...)`) or lateral join.
- **`ORDER BY RAND()` / `random()`**: sorts the whole table per query. Fix: random offset, or `TABLESAMPLE`.
- **Poor man's search engine**: `LIKE '%word%'` cannot use an index at scale. Fix: full-text search (`tsvector` + GIN) or trigram indexes (`pg_trgm`). Use an external engine when relevance ranking matters.
- **Implicit columns**: `SELECT *` in production code and `INSERT` without column lists break on schema change and fetch unused data. Name the columns.
- **N+1 queries**: a loop issues one query per row. Fix: JOIN, `WHERE id = ANY(...)`, or batched IN. To find it in ORMs, log query counts per request.
- **Spaghetti query**: one query tries to answer five questions with many JOINs and DISTINCT patches (the sign: unexpected row multiplication from many-to-many joins). Split into separate queries or CTEs. DISTINCT added to "fix" duplicates is a warning sign.

## Application-side

- **SQL injection**: SQL built from strings. Always use parameterized queries. Identifiers (table/column names) cannot be parameters: whitelist them. This is mandatory, also in "internal" tools.
- **Readable passwords**: plaintext/reversible or fast-hash (MD5/SHA-x) passwords. Use Argon2id/bcrypt/scrypt with per-user salt. Use reset flows, never "email me my password".
- **Diplomatic immunity**: SQL is treated as exempt from code review, version control, and tests. Migrations are code: reviewed, versioned, tested, rollback-considered.
- **Magic beans / ORM worship**: the ORM designs the schema and queries without review. The ORM is a mapper. Design and review the schema and hot queries as SQL (`EXPLAIN` on anything non-trivial; see `knowledge:postgres-performance`).

## Migration discipline

- Additive first: add a new column (nullable/defaulted), backfill in batches, tighten the constraint, then drop the old one. Do not rewrite a large hot table in one transaction.
- Each migration states its lock impact (does it take ACCESS EXCLUSIVE? for how long?) and is idempotent or clearly single-shot.
- Flag destructive migrations (drops, irreversible transforms) and separate them from deploys that can roll back.
