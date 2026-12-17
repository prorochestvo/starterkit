Leaf of `core:engineering` (was `common-contracts` `references/src-release-linux.md`). Covers: Versioned-artifact, systemd, and release-channel deployment; CI deploy permissions, rollback, pruning, nginx naming.

# Release contract

A standard Linux service deployment uses immutable versioned artifacts
and named channel symlinks. The goals are an atomic switch, rollback
with one command, and a CI account that cannot read secrets or service
state.

## Layout

``` text
/opt/<app>/                      root:root
    .env                         root:root 0600
    *.sh                         root:root 0750
    logs/                        <svc>:<svc>
    artifacts/                   <ci>:<ci>
        <VERSION_ID>/            immutable release contents
    bin/                         <ci>:<ci>
        release -> ../artifacts/<VERSION_ID>
        stage   -> ../artifacts/<VERSION_ID>
        dev     -> ../artifacts/<VERSION_ID>
```

Mutable service state, such as SQLite databases, is outside the
CI-writable tree, usually under `/var/lib/<app>/`, and the runtime
account owns it. SQLite needs write access to the directory for its WAL,
SHM and journal files.

## Version IDs and channels

Use UTC sortable version IDs:

``` text
<YYYYMMDDhhmmss>-<TAG>
```

The tag starts with the channel or intent (`r`, `s`, `d`, or a
project-specific channel letter). Channel symlinks use relative targets
(`../artifacts/<VERSION_ID>`).

Deploy:

1. Upload a new immutable artifact directory.
2. Atomically repoint the channel symlink.
3. Restart.
4. Do a readiness check.
5. On failure, repoint to the previous version and restart.

Promotion uses the artifact that is already built. Do not build again
between stage and release.

Each channel is a full environment with its own service unit, config and
state. A shared artifact does not mean shared environment state.

## Permission boundary

The CI deploy user can write only the artifact store and channel
symlinks. It must not read `.env`, service state or privileged wrappers.

Keep the base, config and secrets root-owned. Where CI must restart the
service or read its status, grant only the minimum sudo for that.
Validate the sudoers syntax and scope. Do not give generic shell or root
access.

A leaked CI key must not be sufficient to reach secrets or mutable
state.

## Pruning

Do not delete:

- a version that a channel targets now;
- versions that the retention policy requires.

Prune by channel-aware artifact identity, not only by directory age.
Keep sufficient previous versions for rollback.

## systemd

Units execute binaries through the channel path. A deployment changes
the symlink and does not rewrite unit files. Environment files and state
paths stay outside the CI sandbox.

Runtime root is an accepted baseline where the project requires it. A
move to a dedicated runtime user is a separate hardening decision. Do
not mix it with CI deploy-user confinement.

## Edge naming

Use stable, service-oriented nginx and vhost names. Do not put an
ephemeral artifact version into the public edge identity.

## Migration

When you move an existing service:

1. Make an inventory of the current binaries, state, secrets, units, users, ports and rollback path.
2. Create the root-owned base and the CI-writable `artifacts/` + `bin/`.
3. Move mutable state outside the CI tree.
4. Put the current release into an immutable version directory.
5. Point the channel at it.
6. Update systemd to the channel path.
7. Constrain CI permissions and sudo.
8. Deploy one new version through the new path.
9. Do a readiness check and prove rollback.
10. Remove the legacy writable layout only after verification.
