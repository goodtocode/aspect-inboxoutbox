# Support

## .NET support policy

- `.NET 11` is the primary/current development and validation target.
- Libraries publish compatibility assets for the current .NET release plus the two previous LTS releases supported by this policy. Today that is `net11.0`, `net10.0`, and `net8.0`.
- When the current .NET release is LTS, publish only the current LTS and the previous LTS.
- When support rolls forward, retire the oldest TFM in the next major package release after consumer-impact review and CI consumer validation.
- `net8.0` is retained as legacy LTS compatibility; it is no longer Microsoft-serviced, so new applications must not deploy on .NET 8.
- Package dependency groups are aligned to each TFM's Microsoft major version. Net10/Net8 consumers are never required to absorb .NET 11 dependencies merely because the package author develops with the current SDK.

This project publishes one compatibility package line for the latest current .NET release plus the two previous LTS targets. Today the package priority is:

1. `net11.0` — primary/current STS target and the development toolchain.
2. `net10.0` — previous LTS compatibility target.
3. `net8.0` — older LTS compatibility target; retain for adoption only because Microsoft no longer services this runtime. New applications should not deploy on .NET 8.

Only the latest published package version receives fixes. .NET 11 applications use the native `net11.0` asset; net8/net10 consumers continue to use matching assets without being forced to upgrade.

When the current release is itself LTS, the support window becomes the current LTS plus the previous LTS. A new major TFM replaces the oldest compatibility target after the release policy and consumer smoke tests are reviewed.

Use GitHub issues for reproducible package defects, documentation problems, and feature requests. Include the package version, target framework, SDK/runtime version, operating system, minimal reproduction, expected behavior, and actual behavior.

Security vulnerabilities must follow `SECURITY.md` and must not be reported in a public issue. No SLA is provided for unsupported runtimes, prerelease SDKs, forks, or modified package graphs.