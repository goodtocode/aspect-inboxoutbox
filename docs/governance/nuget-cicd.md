# NuGet CI/CD release controls

The NuGet workflow separates validation from publication. The **CI** job runs in the `development` GitHub environment and is responsible for restore, vulnerability audit, formatting, warning-free build, tests, coverage, package/symbol packing, package validation, and real consumer restore/build checks. The current runtime gate installs .NET 8, .NET 10, and .NET 11, tests the shipped frameworks, and validates the generated NuGet and symbol packages before artifacts can be used by CD.

The **CD** job uses the protected `production` GitHub environment and declares `needs: ci`, so production publication can never start unless the same workflow run's CI job succeeds. A stable version is published after successful CI for a `main` push. A manual dispatch from any feature branch always uses a preview version; CD runs only when explicitly requested and still waits for production approval. Feature-branch dispatches never become stable releases.

Production must have at least one required reviewer. That approval is external GitHub environment configuration, not something YAML alone can enforce; the NuGet.org trusted-publishing policy is also external environment/service configuration. The bootstrap script reconciles the production reviewer IDs and an all-branches custom `*` deployment policy while retaining the review gate. The development environment has no required reviewers.

Publication authenticates with GitHub OpenID Connect (OIDC) through `NuGet/login` and uses the short-lived token returned for that run. Do not add or retain a long-lived NuGet API key in repository, organization, or workflow configuration.

Automatic `pull_request` and `push` triggers are intentionally path-scoped to package build and CI configuration inputs. A change limited to `docs/**` does not trigger the NuGet workflow. Use a manual dispatch when validation of documentation-only work is intentionally required.
