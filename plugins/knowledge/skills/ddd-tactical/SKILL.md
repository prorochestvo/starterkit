---
name: ddd-tactical
description: Tactical domain-driven design - value objects, entities, aggregates and invariants, domain events, repositories, and typed domain modeling (making illegal states unrepresentable). Load when modeling domain objects, designing aggregates, enforcing invariants, or structuring a domain layer.
disable-model-invocation: true
---

# Tactical DDD

Summary of *Implementing Domain-Driven Design* (Vaughn Vernon), *Go With The Domain* (Three Dots Labs), and *Domain Modeling Made Functional* (Scott Wlaschin). Tactical patterns are for **core** subdomains; a supporting CRUD screen needs no aggregates (see `knowledge:ddd-strategic`).

## Value objects (default building block)

- No identity, immutable, defined by attributes: `Money`, `Email`, `DateRange`, `Coordinates`. Two value objects with equal attributes are equal.
- **Validate in the constructor; exist only valid.** `NewEmail("not-an-email")` returns an error; an existing `Email` is correct by construction. This removes repeated validation and the "is this string checked yet?" class of bug.
- Model as much as possible as value objects. Primitives (`string userID`, `float64 amount`) let callers swap arguments and skip validation ("primitive obsession").
- Operations return new values (`price.Add(tax)`) and do not mutate.

## Make illegal states unrepresentable

- Prefer types that cannot express invalid combinations to runtime checks: separate `UnverifiedEmail` and `VerifiedEmail` types instead of a `verified bool`, a `PaidOrder` type instead of `if order.Status == "paid"` everywhere.
- Model a state machine as explicit states with legal transitions as methods (`draft.Submit() (Submitted, error)`), not as a status string plus discipline.
- Optional means optional in the type (`*T`, `Option`), not "empty string means missing".
- In Go, unexported struct fields + validating constructor + methods enforce this. If a struct's zero value is invalid, its fields must be unexported and construction must use `New*`.

## Entities

- An entity has identity that persists when attributes change (`User`, `Order`); equality is by ID, not attributes.
- Keep behavior on the entity: `order.AddItem(item)` enforces its own rules, not a "manager" service that mutates an anemic struct. An anemic model with all logic in services is procedural code with DDD names.

## Aggregates (consistency boundaries)

- An aggregate is a cluster of entities/values that changes **as one unit in one transaction**, guarded by a root. External code refers only to the root, by ID, and holds no pointers inside.
- **The aggregate is the invariant boundary**: a rule that must hold *always* ("order total = sum of lines") is in one aggregate. A rule that may lag ("customer's order count") spans aggregates through eventual consistency.
- **Keep aggregates small.** Default to one entity per aggregate; grow only when a true always-consistent invariant needs it. A large aggregate sends all writes through one lock and kills throughput.
- One transaction modifies one aggregate. Cross-aggregate changes = domain events + eventual consistency, or a saga for multi-step flows.
- All mutation goes through root methods that enforce invariants and fully succeed or leave the state unchanged.

## Domain events

- A domain event records a fact in past tense and domain language: `OrderPlaced`, `PaymentFailed`. An aggregate raises it during mutation; publish it after the owning transaction commits.
- Use them to decouple contexts (integration events) and to trigger side effects (email, projections). Keep the side effects out of the aggregate transaction.
- **Reliable publishing needs an outbox**: write the event to an outbox table in the same transaction as the state change. A relay publishes from the outbox. Publishing to a broker in the transaction (or after, without a guard) loses events or creates ghost events (see `knowledge:data-systems`).

## Repositories & services

- A repository gives collection-like access to **aggregate roots only** (one repository per aggregate, not per table). Define its interface in or next to the domain (consumer side) and implement it in the infrastructure layer.
- Repositories return whole aggregates ready to enforce invariants, not row fragments the service reassembles.
- **Domain service**: logic that spans multiple aggregates and belongs to no single one (`TransferService` between two `Account`s). Stateless, domain language, no I/O orchestration.
- **Application service / use case**: orchestrates (load aggregate, call behavior, persist, publish events). Thin, no business rules; this is the transaction boundary.
- Keep the domain layer dependency-free: it imports nothing from infrastructure, and infrastructure implements domain-defined interfaces (ports & adapters).

## Checklist

- [ ] No primitive obsession on domain concepts crossing boundaries (IDs, money, emails are types).
- [ ] Each domain type is valid by construction. Zero-value-invalid structs have unexported fields and a constructor.
- [ ] Aggregates are small. Each invariant belongs to exactly one aggregate. One aggregate per transaction.
- [ ] No external references into aggregate internals (by-ID references between aggregates).
- [ ] Events go through the outbox, not in or around the transaction without a guard.
- [ ] Business rules are in domain objects, not application services (no anemic model).
