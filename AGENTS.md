# Agent entry point

Start with README.md and `python -m esys_cli capabilities`; for `diag`, read docs/diagnostics.md.
CI enforces tests and the source/wheel allowlist (`tools/check_release.py`).

- Develop against the fake vehicle boundary, never a live vehicle.
- Fault clearing and programming need an operator attestation (stationary / power). Never infer or invent one.
- A code-4 result is an unverified write: inspect the evidence; never auto-retry or delete the lock.
- Simulator acceptance is not a live-vehicle compatibility claim.
