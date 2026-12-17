---
name: engineering
description: 'Engineering contracts and doctrine for writing, reviewing and designing code. Go: types, interfaces, packages, layout, tests, conventions, linting (golangci), concurrency, common mistakes. Services: configuration and secrets, health checks (/ping and /health/check), Linux releases and deployment. Bug fixes and regression tests, new dependencies and dependency-update bots, documentation (README, docs, specs, comments, AGENTS.md), owner-only actions (password, sudo, login, protected action, credential). Production stability (timeouts, retries, circuit breakers, graceful shutdown), MongoDB modeling. Local extensions: app Bundle ID and applicationId ("как назвать", "bundle id", "нейминг"), data model diagram ("нарисуй схему", "db-schema", "схема БД"), preferred Go libraries. Load before writing or reviewing code.'
---
Read only the rows that match the task; read every matching row; do not read other files in this folder. `${CLAUDE_SKILL_DIR}` is the directory that holds this `SKILL.md`.

## Contracts
| Task signal (RU/EN) | Read |
|---|---|
| secrets, redaction, секрет | ${CLAUDE_SKILL_DIR}/references/contract-security.md |
| README, docs/, specs, AGENTS.md, comments, документация | ${CLAUDE_SKILL_DIR}/references/contract-documentation.md |
| password, sudo, login, owner-only, пароль | ${CLAUDE_SKILL_DIR}/references/contract-operator-actions.md |
| limits, shell pipeline, bug fix, new dependency, update bot, баг | ${CLAUDE_SKILL_DIR}/references/contract-engineering.md |
| rule conflict, which rule wins, contract selection | ${CLAUDE_SKILL_DIR}/references/contract-precedence.md |

## Go
| Task signal (RU/EN) | Read |
|---|---|
| Go types, interfaces, packages, abstractions, tests | ${CLAUDE_SKILL_DIR}/references/contract-go-engineering.md |
| Go files, declaration order, composition root, transport | ${CLAUDE_SKILL_DIR}/references/contract-go-layout.md |
| write, place or review any Go code, конвенции Go | ${CLAUDE_SKILL_DIR}/references/go-conventions.md |
| golangci, ruleguard, lint rules, линтер | ${CLAUDE_SKILL_DIR}/references/go-lint.md |
| Go diff review, slice, nil, JSON, time, panic | ${CLAUDE_SKILL_DIR}/references/go-mistakes.md |
| goroutine, channel, mutex, context, race | ${CLAUDE_SKILL_DIR}/references/go-concurrency.md |

## Services
| Task signal (RU/EN) | Read |
|---|---|
| service storage in Go | ${CLAUDE_SKILL_DIR}/references/contract-src-go-engineering.md |
| service settings, env, startup validation, конфигурация | ${CLAUDE_SKILL_DIR}/references/contract-src-configuration.md |
| /ping, /health/check, new long-running service | ${CLAUDE_SKILL_DIR}/references/contract-src-health-check.md |
| systemd, release, rollback, nginx, деплой Linux | ${CLAUDE_SKILL_DIR}/references/contract-src-release-linux.md |
| timeout, retry, circuit breaker, bulkhead, graceful shutdown | ${CLAUDE_SKILL_DIR}/references/production-stability.md |
| MongoDB schema, embed vs reference, ESR index, write concern | ${CLAUDE_SKILL_DIR}/references/mongodb-modeling.md |

## Always
- A project `AGENTS.md`/`CLAUDE.md` rule beats a leaf.
- Contracts are constraints, not procedure.

If the Claude configuration directory has `skills-local/engineering/INDEX.md`, read it too.
