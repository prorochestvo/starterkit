# AGENTS.md

This file provides guidance to Claude Code when working with code in this repository.

> **Template note.** Replace every `<...>` placeholder with real project values, then
> delete this note. Conventions (style, test structure, error contract, code
> organization) come from the `core:engineering` leaves `go-*.md` — this file holds only what is
> specific to THIS project.

## What this service is

<One paragraph: what the service does and its main flow.>

## Build & run

```bash
make build    # builds binaries to ./build/
make run      # runs the application
make test     # go test -race ./... (CGO_ENABLED=1: the race detector needs cgo)
make lint     # gofmt check + go vet + forbidden-import checks
make verify   # lint + test: the gate before review and commit
```

Targeted runs: standard `go test` flags (`-run`, `-bench=. -benchmem -run=^$`),
prefixed with `CGO_ENABLED=0` and scoped to `./<package>/`. A run with `-race` needs
`CGO_ENABLED=1`.

## Architecture

| Layer | Location | Role |
|-------|----------|------|
| Entry point | `cmd/<binary>/` | Composition root, startup wiring (inlined per binary) |
| Service | `internal/service/` | Business logic |
| Domain | `internal/domain/` | Domain types and invariants |
| Gateway | `internal/gateway/` | Routers, controllers, middleware |
| Repository | `internal/repository/` | Persistence queries |
| Infrastructure | `internal/infrastructure/` | External clients (DB, third-party APIs) |

<Adjust rows to the real layout. Delete what doesn't exist.>

## Database

- Engine: `<engine + driver>` (pure-Go driver, `CGO_ENABLED=0`).
- Migrations: `<./migrations/*.sql>` via `//go:embed`; `cmd/migrator` is the only
  thing that mutates schema; services verify schema currency at startup and fail fast.
- Deploy order: `make build` → `make migrate` → `make run`.

## HTTP routes

- `GET /api/<resource>` — <what it returns>
- `GET /ping` — liveness (no dependencies, always 200)
- `GET /health/check` — readiness (real per-dependency probes)

## Environment variables

- `<NAME>_DSN` — <purpose>. Format: `<scheme://...>`

Never read or edit `.env` files.

## Key dependencies

- `<module path>` — <purpose>
- Go version: `<x.y.z>`

## Deployment

<systemd unit / Docker / k8s — how this ships.>

## Working agreement

Plan-first pipeline; the canonical procedure is the `pipeline:working-agreement` skill — load it
before starting non-trivial work. Project delta:

- **Gate:** `make verify`
- **Review focus:** standard staged set — see `pipeline:working-agreement`.
- **Branching:** standard — `dev` is the integration branch.
