# Push and history safety

- You can push an unprotected branch without approval; this overrides a default of a push only on explicit request.
- A direct push to a protected branch (names from `starterkit-role --branches`) needs the owner's explicit request.
- Do not create, move, or delete a release tag: a tag that uses a release index or deploys to production. Only the owner creates release tags. You can create and push tags that deploy only to a stage or test environment and use no release index, as many as the tests need.
- A force-push and a rewrite of pushed history need explicit approval. The exceptions are an unprotected integration branch, and your own work branch whose pull request targets such a branch. Rewrite and force-push these without approval, and pin the lease (`--force-with-lease=<branch>:<pushed-tip>`).
- A fetch immediately before an unpinned `--force-with-lease` updates the local remote-tracking ref. The lease can then accept a remote commit that you did not see. For a destructive recovery, pin the expected remote value explicitly. Keep rescue refs and reflog evidence before you rewrite history.
