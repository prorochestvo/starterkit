---
name: flutter-conventions
description: Flutter/Dart project conventions. The skill covers forbidden constructs, state management discipline, layering (business logic vs UI, interfaces for dependencies) and coverage targets. It also covers widget rules, async safety, the error-handling contract and test structure. Load before writing or reviewing any Dart/Flutter code.
paths:
  - "**/*.dart"
  - "**/pubspec.yaml"
---

# Flutter conventions

The project `AGENTS.md` or `CLAUDE.md` overrides the rules in this skill. These rules are the defaults for every Flutter repository.

## Forbidden constructs

- Do not use `print` in production code. Use a logger. The `avoid_print` analyzer rule enforces this rule.
- Use `dynamic` only at a decode boundary. Convert the value to a typed model immediately.
- Unless the previous line proves that a value is not null, do not use `!` (null-bang) on that value.
- After an `await`, check `mounted` before you use a `BuildContext`.
- Do not call `setState` after dispose. Guard with `if (!mounted) return`.
- Do not ignore an error silently. Do not write `try { ... } catch (_) {}` without a log call or an explanatory comment. The comment must explain why the empty catch is correct.

## State management discipline

- Use one state management approach in each app. The project `AGENTS.md` or `CLAUDE.md` names the approach (for example bloc, riverpod or provider).
- Two approaches in one app cause silent duplicate updates and rebuilds that have no visible cause. Report a second approach as a finding.
- You can use `setState` for local, view-only state. Manage app-level state only through the chosen approach.
- Inject each state holder. Make each state holder testable. For BLoC, test the state holder with `bloc_test`. For Riverpod, test it with `ProviderContainer` overrides.

## Layering and dependencies

Report each violation of this section as a finding, not as a minor comment.

The code has three layers:

- UI: screens and widgets.
- Business logic: models, use cases, state holders and repository interfaces.
- Adapters: implementations of the business-logic interfaces.

The composition root is `main.dart`, unless the project `AGENTS.md` or `CLAUDE.md` names a different file. The composition root belongs to no layer. It is the only file that imports UI, business logic and adapters together. Take the layer directories from the project `AGENTS.md` or `CLAUDE.md`.

Import rules:

- Business logic must not import from `package:flutter/`, except `foundation.dart`.
- Business logic must not import a UI package (for example `flutter_bloc` or `go_router`).
- UI must not import repository implementations, adapters, HTTP clients or storage.

Interface rules:

- Business logic must access each external technology only through an interface that business logic declares.
- External technologies include HTTP, storage, platform channels, URL launch, TTS, media, clock, UUID and third-party SDKs.
- Register adapters only at the composition root. A change of technology then changes only the adapter and its registration.
- Keep each of these interfaces, also when it has only one implementation. Do not inline it.
- For Flutter, this rule overrides the "interfaces are the cost" and "not speculation" rules in `knowledge:software-design`. The interface lets you replace a technology with a change to only the adapter and its registration.

Coverage rules:

- Measure line coverage with `flutter test --coverage`.
- For all files in the business-logic directories together, line coverage must be at least 80%. The target is 100%.
- If this coverage is below 100%, list in the pull request description each business-logic file that has uncovered lines. Give the reason for each file.
- For all files in the UI directories together, line coverage must be at least 50%.
- Count a file that is not in `lcov.info` as 0%. `flutter test --coverage` omits a file that no test imports.
- Exclude only generated files: `*.g.dart`, `*.freezed.dart`, and each other file that the build or `flutter gen-l10n` writes.
- For Flutter business logic, these targets override "never make a number the goal" in `knowledge:testing-doctrine`. The ban in that skill on tests that only add coverage still applies.

## Widget and async rules

- Give each stable widget in a list an explicit key (`ValueKey` or `ObjectKey`). The key keeps the widget state when the list order changes or an item is inserted.
- `await` each `Future`, or wrap it in `unawaited(...)` from `dart:async`. The `unawaited(...)` call shows that the code intentionally does not wait for the result.
- Prefer `mocktail` to `mockito`. `mocktail` needs no code generation and works with null safety.
- `flutter analyze` must report zero issues before review.

## Error-handling contract (default pattern)

- A sealed `Failure` hierarchy (`sealed class Failure`) is the only mechanism for error messages that the user sees.
- Construct the `Failure` where the error occurs: in business logic or in an adapter.
- All other errors are plain `Exception` or `Error` objects. At the UI boundary, translate them to one generic fallback constant.
- The return type of a use case is `Result<T, Failure>` or `Either<Failure, T>`. Use one library for this type in the full app.

Each test of an error branch must assert these three items:

1. The UI rendered something, so the failure is not silent.
2. For a `Failure`, the text matches the matched `Failure` case.
3. For an error that is not a `Failure`, the text equals the fallback constant.

## Test structure

Write one `group()` for each tested unit. Inside the `group()`, write one `test()`, `testWidgets()` or `blocTest()` for each scenario. Test reports then group the results by the tested unit, not by the scenario type. Do not put scenarios in separate top-level `test()` calls.

- Pure function: one `group` with the name of the function.
- Method on a class: one `group` for each method, with the name `ClassName.methodName`.
- Widget: one `group` for each widget, and one `testWidgets` for each scenario.
- State holder: one `group` for each public method, and one `blocTest` (or the equivalent) for each scenario.

Regenerate golden files (`flutter test --update-goldens`) only for an intentional UI change. State in the commit body that you regenerated the golden files for an intentional change.

## Configuration and secrets

- Use compile-time `--dart-define` values for secrets and for the URLs of each flavor. Each flavor has its own set of defines.
- `flutter_dotenv` assets are part of the app bundle. Do not put real secrets in them.
- Do not read or edit `.env` files.
- Do not commit signing key material.
