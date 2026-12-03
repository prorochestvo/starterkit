# GitHub CLI access

- Prefer `gh` for GitHub operations. Use `gh api` for endpoints that the higher-level commands do not cover.
- If the repository, the host or the authenticated account is not known, find it before an operation. Use `gh repo view` or `git remote -v` for the repository and the host. Use `gh api user --jq .login` for the account.
- Do not print a token. Do not run `gh auth status`, `gh auth token` or `echo $GH_TOKEN`/`$GITHUB_TOKEN`, and do not `cat` `hosts.yml`: they can print token details. Do not put a token in command output, logs, or reports. If a check needs the token, pass it through the environment and show only the login that it gives.
- Authentication is not authorization. A token's scopes do not give permission for an action under `AGENTS.md`.
- Do not store access tokens, secrets, or machine-specific credentials in skill files. If authentication is missing, ask the owner only for the necessary action.
