Leaf of `core:dev-flow` (was skill `core:cli-github`). Covers: Connecting, checking identity, or accessing GitHub; Performing writes, publishing, merging, or other sensitive operations

# GitHub CLI access

- Prefer `gh` for GitHub operations. Use `gh api` for endpoints that the higher-level commands do not cover.
- If the repository, the host or the authenticated account is not known, find it before an operation. Use `gh repo view` or `git remote -v` for the repository and the host. Use `gh api user --jq .login` for the account.
- Do not print a token. Do not run `gh auth status`, `gh auth token` or `echo $GH_TOKEN`/`$GITHUB_TOKEN`, and do not `cat` `hosts.yml`: they can print token details. Do not put a token in command output, logs, or reports. If a check needs the token, pass it through the environment and show only the login that it gives.
- Authentication is not authorization. A token's scopes do not give permission for an action under `AGENTS.md`.
- Do not store access tokens, secrets, or machine-specific credentials in skill files. If authentication is missing, ask the owner only for the necessary action.

# GitHub operation permissions

- Follow `AGENTS.md` approval requirements. Posting under the user's identity to an external system (including issues, PRs, and review comments) requires prior authorization unless already explicitly authorized for that workflow.
- Operations that need authorization before they run: `gh pr merge`, `gh pr review` (approve, request changes, comment), `gh release create` (and edit/delete), `gh secret set`, `gh variable set`, `gh workflow run`, `gh repo edit`, `gh repo delete`, and any label or milestone change (`gh label`, `gh issue edit --milestone`, `gh api` calls that do the same). Reading is free; these change what other people see or what CI does.
- What counts as authorization: an explicit request in the current conversation that names the action (for example "merge the PR", "create the release"), a documented workflow the owner invoked for that repository (for example the GitHub issue delivery workflow in `references/github-delivery.md`, which authorizes exactly the steps it lists), or a standing rule of a loaded skill that grants the step (for example `references/pipeline.md`, "Branching, the standard model", which authorizes merging into the integration branch in a repository that runs that agreement). Merging a pull request into an unprotected integration branch needs no authorization in any repository; merging into the default branch stays the owner's decision (`starterkit-role --branches`). A general "go ahead", a plan that mentions the step, or a prior authorization for another repository is not authorization. An owner instruction to merge without handing the step back (for example "merge it yourself") also authorizes merging later pull requests in the same repository for the rest of the current conversation, once their required checks pass.
- Outside the GitHub issue delivery workflow, when a merge is the next step and no authorization covers it, ask the owner once per repository per conversation whether to merge later pull requests yourself, instead of handing over a merge command for each pull request. If the owner declines, hand off each later merge without asking again.
- In the GitHub issue delivery workflow, never self-merge a pull request whose base is not an unprotected integration branch.
- Do not treat GitHub API capabilities or token scopes as permission to delete repositories, alter access, or perform destructive actions.
- Confirm the target repository, issue/PR, and intended base before outward-facing changes.

If the Claude configuration directory has `skills-local/dev-flow/INDEX.md`, read it for the issue delivery workflow (`references/github-delivery.md`) and before any `gh` write to a repository it gates.
