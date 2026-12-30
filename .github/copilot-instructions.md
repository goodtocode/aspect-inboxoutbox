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
