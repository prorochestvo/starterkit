Leaf of `core:engineering` (was `common-contracts` `references/src-configuration.md`). Covers: Service settings, startup validation, or shipped configuration.

# Src Configuration

### Centralize environment variable names (R4)

Environment variable names are application policy constants, not inline
literals in many places in the code. Define each name once in the shared
root constants package. Use the constant in all other places.

### Consumers receive decoded settings, not raw DSNs (R5)

A constructor that needs settings accepts the typed data-source value of
the settings library chosen under R8, or an already decoded value
object. It does not accept a raw DSN string or implement its own parser.
Keep env and config decoding at the composition boundary.

### Fail fast on required startup configuration (R6)

Parse and validate required configuration before the service starts
normal work. A missing or malformed required setting is a startup
failure, not a failure at run time.

### Inject external identity from the composition root (R7)

`main` or bootstrap supplies service names, notification hashtags and
prefixes, user-agent strings and other app identity. Reusable packages
do not hardcode one application's identity.

### Non-secret settings come from the service's config file (R51)

A service reads non-secret settings (ports, timeouts, directories,
verbosity, limits) from its own config file, for example
`<service>.toml`. The composition root loads the file through one config
package. Code defaults stay in the constants package (R20, R27). Build
metadata injected with `-ldflags` (version, time, hash) is in that
config package, not in package-level vars in `cmd/*/main.go`.

Only secrets come from the environment: keys, passwords, tokens, and
database, broker and external-service addresses (DSNs). The config
package decodes into plain structs. The composition root validates them
(R6, R48). Application code receives the structs and does not read the
environment or flags.

The config package parses credentials (for example, a service-account
token or sender identity) into plain values and imports no provider SDK.
The provider client is built from those values outside that package.

## Shipped settings

### Every shipped settings file is complete (R42)

Each environment settings file lists every key that the loader
understands, including values equal to code defaults. Ship a local
settings file with the environment files for workstation use. Do not
deploy it.

Committed secrets stay empty or are placeholders. Add a test that
decodes each shipped file, rejects unknown keys, and fails when a loader
field is missing from a file.
