---
name: software-design
description: Software design doctrine - complexity as the enemy, deep vs shallow modules, information hiding, when to duplicate vs abstract, define-errors-out-of-existence, strategic vs tactical programming, and comment discipline. Load when designing module boundaries, APIs, abstractions, or judging whether an abstraction pays its rent.
disable-model-invocation: true
---

# Software design

Summary of *A Philosophy of Software Design* (John Ousterhout). The one problem is **complexity**: anything that makes a system hard to understand or modify. It comes in small increments, from "just this once" dependencies and obscurity, and accumulates.

Complexity has three symptoms. **Change amplification**: one logical change touches many places. **Cognitive load**: how much a developer must remember. **Unknown unknowns**: it is not clear what must change or where the needed information is. The last is the worst.

## Deep vs shallow modules

- A module's value = functionality it hides ÷ interface it exposes. **Deep**: small interface, large implementation (a file API hiding caching, buffering, permissions). **Shallow**: a wide interface over almost nothing (a wrapper renaming three methods).
- A shallow module adds complexity: you must learn the interface, but it hides nothing. A pass-through method (same signature in, same call out) is a warning sign: one abstraction split across two places.
- **Classitis / layeritis**: decomposition into tiny pieces does not decrease complexity but moves it into the interfaces between them. Interfaces are the cost: count them.
- The best modules make the common case trivial. **Somewhat general-purpose** interfaces ("do X") stay useful longer than special-purpose ones ("do X for the settings screen"). Known needs, not speculation, must drive generality.

## Information hiding & leakage

- Each module hides design decisions (formats, algorithms, storage), so they can change without changes to callers.
- **Leakage**: a decision is visible in multiple modules. Two files that must change together (both know the serialization format) leak, even if neither imports the other. Fix: put the knowledge in one place.
- Temporal decomposition is a classic leak: code structured by execution order (`readFile`, `processFile`, `writeFile`, each knowing the format). Structure by knowledge instead.

## Duplication vs abstraction

- Duplication is a problem **only when it duplicates a decision**. Keep coincidental similarity (two snippets that look alike today but have different purposes) duplicated and free to diverge. Unifying them couples unrelated changes.
- Extract when the abstraction has a **name in the domain of the problem** and hides a real decision. Do not extract only because lines match. A helper that needs six parameters and a boolean mode flag to serve both callers shows the similarity was coincidental.
- An abstraction must be **deeper than the code it replaces**. If a caller must understand its internals (or its name is `doProcess`), it decreases value.

## Errors & edge cases

- **Define errors out of existence**: redesign APIs so the error case cannot occur. Deleting a missing file is a no-op success. `substring` clamps out-of-range values and does not throw. Unset config gets a sane default. Each exception path a caller must handle is interface complexity.
- Where errors are real, handle them once at a level that can act, not at each level (see stack error contracts).
- **Pull complexity downward**: the module implementer, not each caller, must take the difficulty. Do not add configuration parameters for decisions the module can make.

## Strategic vs tactical programming

- Tactical: the fastest path to working code now. Each shortcut leaves some complexity, and velocity decreases toward zero. A "tactical tornado" ships features and leaves complex code.
- Strategic: the goal is not working code but a great design that also works. Invest continuously (~10–20% time) in design improvements as you touch code.
- When a change conflicts with the current design, consider a redesign first instead of a patch. Scope the redesign as a separate deliberate task (one plan per concern), not a side change.

## Comments & names (design tools, not decoration)

- Comments record what code cannot: **why**, invariants, units, ownership/lifetime, out-of-bounds behavior. A comment that repeats the code has no value. The valuable comment is the one you needed during debugging.
- Interface comments describe what callers need (contract). Implementation comments explain non-obvious how/why. If a module needs paragraphs to explain its interface, the interface is too complex. Comments are a design feedback tool.
- Names are small abstractions: make them precise and consistent (one word per concept codebase-wide). If you cannot find a good short name, the entity's design is probably not clear.

## Design review checklist

- [ ] New modules deep? (interface small relative to what it hides; no pass-throughs)
- [ ] Any decision in two places? (format/protocol/layout known by >1 module)
- [ ] Abstractions named by domain meaning, extracted over real decisions, not line similarity.
- [ ] Error cases designed away where possible; remaining ones handled at one level.
- [ ] Complexity pulled down into implementations, not pushed up into interfaces/config.
- [ ] Names and comments record intent and invariants, not restatements.
