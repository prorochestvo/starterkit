---
name: ddd-strategic
description: Strategic domain-driven design - subdomain classification (core/supporting/generic), bounded contexts, ubiquitous language, and context mapping. Load when carving a system into modules or services, deciding build-vs-buy, naming domain concepts, or drawing boundaries between teams/components.
disable-model-invocation: true
---

# Strategic DDD

Summary of *Domain-Driven Design* (Eric Evans) and *Learning Domain-Driven Design* (Vlad Khononov). Strategic design decides **where the boundaries are and where the effort goes**, before any tactical pattern.

## Subdomain classification (decides where effort goes)

Classify each part of the problem space:

- **Core**: what the business competes on; complex, changes often, the differentiator. Build it in-house, give it the best design effort, and expect many iterations.
- **Supporting**: necessary, but not a differentiator; simple ETL/CRUD around the core. Build it simply, without work that the requirements do not need; a transaction script is sufficient.
- **Generic**: solved problems (auth, billing, email, monitoring). Buy or adopt off-the-shelf; to write your own is a strategic error.

Core-grade engineering (aggregates, event sourcing, deep models) in a supporting subdomain is over-engineering. CRUD design in the core is under-engineering. **Match the pattern to the subdomain type.**

## Ubiquitous language

- One language per bounded context, shared by code, tests, docs and conversation with domain experts. `Order` has exactly one meaning in a context.
- The code *is* the language: class/function names use the domain terms, not technical jargon (`SubmitClaim`, not `ProcessData`). If the expert says "policy is bound", the method is `Bind()`.
- Translation occurs **only at context boundaries**; in a context, a term has one meaning. When two meanings of "Customer" conflict, there are two contexts, not one class with modes.
- If the model is correct, the language needs no enforcement; constant translation in conversation is a sign of a wrong boundary.

## Bounded contexts

- A bounded context is the boundary in which a model and its language are consistent. It is a **solution-space** decision (you choose the size). Subdomains are problem-space (discovered, not chosen).
- General rules: exactly one team owns a context (one team can own several contexts). By default, one context = one deployable/schema. Do not share models across contexts: integrate through explicit contracts.
- Too fine a split costs integration overhead; too coarse a split gives a model without a clear meaning. If not sure, start coarser: merging contexts later is harder than splitting.
- In a modular monolith the same rules apply, with packages/modules instead of services: separate models, explicit interfaces between them, and no access to another module's tables.

## Context mapping (relationships between contexts)

Name each relationship explicitly; each has a different coupling cost:

- **Partnership**: two teams coordinate as equals; this needs real communication capacity.
- **Shared kernel**: a shared model subset (shared lib/schema). Cheap to start, expensive permanently: each change needs agreement between teams. Keep the kernel minimal or avoid it.
- **Customer–supplier**: the downstream can negotiate requirements with the upstream.
- **Conformist**: the downstream accepts the upstream model as-is (typical with external providers or a much stronger team). Accept this only when translation is not worth the cost.
- **Anticorruption layer (ACL)**: the downstream translates the upstream model into its own model before it touches domain code. Default for integration with legacy or third-party APIs: keep the disorder at the boundary.
- **Open-host service / published language**: the upstream exposes a stable, versioned public contract (REST/gRPC/events) decoupled from its internal model.
- **Separate ways**: no integration. Duplicate the small item instead of coupling to another context for it.

## Boundary heuristics

- Split where the **language** splits (same word, different meaning / different word, same thing).
- Split where the **change cadence** splits (parts that change together stay together).
- Split where **consistency requirements** split: things that need transactional consistency belong in one context; eventual consistency is the default between contexts.
- Do not split by technical layer ("validation service", "database service"). That distributes layers, not domain boundaries.

## Checklist

- [ ] Each part of the system labeled core / supporting / generic, with effort matched to the label.
- [ ] Each domain term has one meaning in its context. Translations are at boundaries (ACL/OHS), not spread through the code.
- [ ] Each cross-context relationship named (partnership, ACL, conformist, ...), not accidental.
- [ ] No model or database is shared across contexts without an explicit decision.
- [ ] Generic subdomains are bought/adopted, not hand-built.
