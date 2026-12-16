Leaf of `core:engineering` (was `common-contracts` `references/src-go-engineering.md`). Covers: Planning, writing or reviewing service-owned storage implementation in Go.

# Src Go Engineering

### Storage stays inside the owning service's infrastructure (R45)

Database, table and collection access belongs to the `infrastructure`
tree of each service. Do not create shared integration or tool packages
that directly access the storage of two or more services. Duplication is
acceptable here because it keeps ownership boundaries. Expose the
necessary behavior through consumer-local interfaces.

### MongoDB collection repository methods (R53)

A Go repository type over one MongoDB collection exposes only the methods
of this rule:

- `List` returns documents selected by prepared filters. Let callers
  combine filters. Require pagination. Use `Limit` and `Offset` as the
  default form.
- `GetByID` returns one document.
- `Create` inserts a document and sets the first `_update_tag`.
- `UpdateByID` compares and sets a document. Filter by `_id` and the
  `_update_tag` value that the caller read. Write a new tag. If no
  document matches, a different writer changed the document. Have the
  caller read the document again and decide again.
- `DeleteByID` compares and deletes a document. Filter by `_id` and the
  `_update_tag` value that the caller read. If no document matches,
  a different writer changed the document. Return `ErrConflict`. Have
  the caller read the document again and decide again.

Additional read methods are permitted. Name each by the storage fields
that it filters on, in technical terms. Use `GetByNameAndIsEnabled`,
not `GetActiveTeachers`.

Set `_update_tag` on each document. Use a UUIDv7. Replace the tag on
each write.

If the collection has automatic or encrypted fields, set automatic
fields and encrypt encrypted fields in `Create` and `UpdateByID`.
Decrypt encrypted fields in read methods.

Add any other write method only when an agreed plan names it. Examples
include bulk delete, delete by a field other than ID, upsert, counter,
and aggregate.
