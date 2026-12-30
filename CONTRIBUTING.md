# Contributing

## .NET support policy

- `.NET 11` is the primary/current development and validation target.
- Libraries publish compatibility assets for the current .NET release plus the two previous LTS releases supported by this policy. Today that is `net11.0`, `net10.0`, and `net8.0`.
- When the current .NET release is LTS, publish only the current LTS and the previous LTS.
- When support rolls forward, retire the oldest TFM in the next major package release after consumer-impact review and CI consumer validation.
- `net8.0` is retained as legacy LTS compatibility; it is no longer Microsoft-serviced, so new applications must not deploy on .NET 8.
- Package dependency groups are aligned to each TFM's Microsoft major version. Net10/Net8 consumers are never required to absorb .NET 11 dependencies merely because the package author develops with the current SDK.

Work on a feature branch. Keep the working tree uncommitted for maintainer review and do not publish packages from a local checkout.

## Requirements

- .NET 11 SDK pinned by `global.json`
- .NET 8, .NET 10, and .NET 11 targeting packs
- PowerShell 7 for repository scripts

## Validation

Run from the repository root:

```powershell
dotnet restore src --locked-mode
dotnet build src --configuration Release --no-restore
foreach ($framework in 'net8.0','net10.0','net11.0') {
  dotnet run --project src/Goodtocode.InboxOutbox.Tests/Goodtocode.InboxOutbox.Tests.csproj --framework $framework --configuration Release --no-build
}
```

Run the package validation script after packing. Keep package versions and public API stable unless the change is an explicitly approved release.

## Pull Requests

- Add tests for behavior changes and regressions.
- Preserve supported target frameworks and package metadata.
- Include documentation and CHANGELOG entries for user-visible changes.
- Do not run formatting as part of build targets or include generated artifacts in commits.
- Never include secrets, credentials, customer data, or real personal data in code, tests, logs, or examples.
