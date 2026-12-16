Leaf of `core:engineering` (was `common-contracts` `references/security.md`). Covers: Handling secrets, credentials, redaction, or sensitive output.

# Security

### Preserve redaction across refactors (R15)

A refactor, a constructor change, or a library replacement must keep the
secret-redaction guarantees and their regression tests. Do not assume
that a replacement library's errors contain no secrets. Verify it.

### Redaction must be total across every rendering path (R22)

After a value is withheld, no error wrapper, formatter, validator,
alternate branch, or helper may show it again.

Rules:

- Do not wrap an error that quotes the secret after you print a redacted form of the same value.
- Do not trust helpers such as URL redactors until you verify each credential-bearing component that they leave visible.
- A shape or regex validation proves the format, not the source. A token can look like a safe identifier or URL.
- Put the redaction mechanism and the decision to render a value in one central place.
- If call-site discipline failed repeatedly, prefer a secret type whose normal rendering is safe.
- For security enforcement, prefer a list of known-safe reveal sites to a denylist of known-bad sinks.
- Tests cover the success, failure and rendering branches, and assert that the raw secret is absent.

If a library error includes raw input, unwrap it to a safe reason or
replace it with a generic reason before you log it.
