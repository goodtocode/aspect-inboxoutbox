# Copilot Instructions

- Preserve package IDs, versions, target frameworks, and public APIs unless a release task explicitly approves a change.
- Prefer focused C# and PowerShell changes; do not add JavaScript or Python tooling.
- Use `Directory.Build.props` and `Directory.Build.targets` for repository-wide build policy.
- Keep formatter commands explicit; builds must never mutate source files.
- Restore with `--locked-mode` and validate net8.0, net10.0, and net11.0.
- Package projects must remain SourceLink-enabled, deterministic, symbol-producing, XML-documented, and package-validating.
- Keep documentation and workflow triggers accurate for source, package, and policy changes.
- Never place secrets, credentials, tokens, private keys, customer data, or real personal data in source, tests, logs, workflows, or examples.
- Leave source-control publishing decisions, package publication, and version bumps to authorized maintainers.

## NuGet CI/CD release controls
- Treat the NuGet CI job (`development`) as the required validation gate; CD (`production`) must `need` CI and may publish only after protected-environment approval.
- Stable releases publish only after successful CI on `main`; manual feature-branch runs always produce preview versions and require explicit CD plus production approval.
- Keep OIDC trusted publishing through `NuGet/login`; never add a long-lived NuGet API key.
- Keep package, symbol, vulnerability, coverage, TFM, and real consumer restore/build validation gates intact. Documentation-only changes under `docs/**` do not trigger NuGet CI.
- GitHub production reviewers and NuGet.org trusted publishing approval are external environment configuration, not guarantees in workflow YAML.
