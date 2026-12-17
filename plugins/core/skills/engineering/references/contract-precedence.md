Leaf of `core:engineering` (was skill `common-contracts`, its main file). Covers: contract naming, contract selection, precedence between rules, working principle.

# Common contracts

Use progressive disclosure. Select contracts by applicability and task triggers. Do not load all contracts by default.

## Naming convention

Contract file names use the pattern `[<type>-][<language>-]<subject>.md`. `src` means a service, and `app` means an application for users. Include the language only for rules that depend on it. Omit the type or language for rules that apply more widely. Do not infer applicability from the original project.

## Contract selection

1. Identify the affected component, type, language, runtime, and deployment environment.
2. Match both the contract scope and its task trigger.
3. Read only the contracts that match. More than one contract can apply.
4. Apply each contract only to its affected component, not automatically to the full repository.

A repository can contain services, applications, libraries, and tools. Do not create empty categories or placeholder contracts.

## Precedence

1. Explicit instructions for the current task.
2. Project-specific `AGENTS.md`, `CLAUDE.md`, ADRs, and documented contracts.
3. Applicable common contracts.
4. General conventions.

A more specific rule has precedence. Obey deliberate project overrides and do not report them. If an exception is ambiguous, report the uncertainty.

## Working principle

Contracts are constraints, not formal procedure. Do not add abstractions, files, comments, or process steps only to show compliance.
