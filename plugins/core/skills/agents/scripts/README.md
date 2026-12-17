# cli-openrouter

This skill is part of the `core` plugin. Catalog aliases from `models.toml` need Python
3.11+ (`tomllib`). Explicit IDs and the `model-id` aliases in `../models/openrouter.json` work on older
Python.

- `openrouter-cli -m muse "..."` resolves the curated alias.
- `openrouter-cli -m provider/model "..."` uses any explicit model ID.
- `openrouter-cli models QUERY` checks the live catalog.
- Fill empty IDs in `models.toml` only after you check the live catalog.
- The cost and quality values in `models.toml` are curated estimates, not API prices.
- There is no `codex-openrouter` script: Claude Code does the agentic execution.
