---
name: scala-conventions
description: Scala 2.13 / ZIO 2 code style conventions - expression-oriented bodies, match over if chains, Option pipelines, lambda and for-comprehension form, named and one-per-line arguments for constructors and for calls with 3 or more arguments, no logic inside argument lists, no default field values, no Boolean flag parameters, reuse of project combinators, dead-code hygiene. Load before writing or reviewing any Scala code. Not for logic or language-agnostic rules; those live in `core:engineering`.
paths:
  - "**/*.scala"
  - "**/build.sbt"
---

# Scala conventions

The project `AGENTS.md` or `CLAUDE.md` overrides all rules in this skill.

If the project runs scalafmt, scalafmt controls the layout. If config-style arguments are kept (the scalafmt default), scalafmt does not change the one-argument-per-line form in this skill. The other rules apply to the things that scalafmt does not change.

## Expressions

- Write a method body as one expression. If a `val` only names an intermediate value and the code uses it one time, inline it. Do not bind a result to a `val` only to return it. Exception: keep the `val` that moves an `if` or `match` out of an argument list (see Calls and constructors).
- If a method branches on the value of one input, normalize the value one time. Then `match` on the normalized value. Do not write an `if`/`else` chain of `trim`/`equalsIgnoreCase` comparisons. Example:
  ```scala
  def label: String = status.trim.toLowerCase match {
    case "" | "unknown" => fallbackLabel
    case _              => status
  }
  ```
- Clean a value in the `Option` pipeline that produces it (`.map(_.trim)`, `.filter(_.nonEmpty)`, `.orElse(...)`). Do not test the result after the pipeline with an `if` to select a fallback.
- Use eta-reduction: `.map(describe)`, not `.map(x => describe(x))`.
- Write a lambda of one expression with parentheses: `.catchAll(e => ...)`. Use braces only for a lambda of two or more statements.
- If an equivalent exists, prefer these forms to explicit `flatMap`, `flatten` and other flat methods (`flatTap`, `flatMapError` and similar methods):
  - a for-comprehension
  - `map`/`collect`
  - pattern matching
  - the existing combinators of the project
- Write a sequence of two or more ZIO effects as a for-comprehension, not as a `flatMap(...).map(...)` chain.
- Keep `Option` clean-up as a pipeline.
- Match on the type (`case r: Retry => r.attempts`). Do not match on a positional extractor that has `_` in most positions (`case Retry(_, _, n, _) => n`).
- If the expected type is known (a declared return type, parameter or field), write `Nil`/`None`, not `List.empty[(String, String)]`.
- Call a case class without `new`.

## Calls and constructors

- Move `if`/`else` and `match` expressions out of argument lists. Do not change the evaluation order, the evaluation frequency or the scope.
  - If the argument is strict and the move keeps the evaluation order, use a local `val`.
  - If the argument is by-name, use a local `def`. Call the `def` at the original argument position.
  - If a computation depends on a callback, keep the computation in the callback.
  - If the expression has a comment, keep the comment on the extracted definition.

  Example:
  ```scala
  // a retry needs the full record, not the summary
  val fields = mode match {
    case Mode.retry => Fields.all
    case _          => Fields.summary
  }

  Request(
    client = client,
    fields = fields
  )
  ```
- Use named arguments, one argument on each line, for the calls below. This rule applies to test code also.
  - Each constructor call or factory call that has more than one argument (error types, case classes, `Impl` factories).
  - Each other call to a Scala-defined method with 3 or more arguments in one argument list.

  These items are exempt:
  - Calls to Java-defined constructors and methods. Scala cannot reliably get their parameter names.
  - Arguments to a repeated (`T*`) parameter (`List(a, b)`, `ZLayer.make[R](a, b, c)`). These arguments cannot have names.

  Example:
  ```scala
  saveMapping(
    orgId = orgId,
    ownerId = ownerId,
    source = source,
    targetId = targetId
  )
  ```
- If the project defines an extension that fails a ZIO with a domain error, use that extension to raise errors. Do not use `ZIO.fail(...)`. In that case, chain the guard on the same expression (`.unless(cond)`). Do not put an `if` around the expression.
- Use the existing ZIO/Option combinators of the project. Do not build them again. For example, use a flat-traverse helper, not `ZIO.foreach(xs)(f).map(_.flatten)`. Before you write a helper, search the utils of the project.

## Declarations

- Do not give default values to case class fields. Pass each field at each call site. If a field always holds one constant, make it a `val` in the class body.
- Write two methods, not one method with a `Boolean` flag parameter (`enable` / `disable`, not `setStatus(enabled: Boolean)`).
- Pass the full config or model object, not a selected subset of its fields. If parameters are always passed together, group them into one case class.
- Keep the private helpers of an `Impl` class in that class, not in its companion object.
- For the names of values, read and apply R13 in `core:engineering` (leaf `contract-go-engineering.md`). R13 applies to Scala also, although the scope of the contract is Go.

## Duplication and hygiene

- If the same lookup fails with the same domain error in several places, extract one helper. Call the helper in each of those places. This helper holds one decision that occurs in several places. Thus it is not the trivial helper that R9 in `core:engineering` prohibits (leaf `references/contract-go-engineering.md`; R9 applies to all languages).
- For other duplication, obey `knowledge:software-design` (Duplication vs abstraction).
- Remove the imports, methods and commented-out code that a change makes unused.
- End each `.scala` file with a newline.
