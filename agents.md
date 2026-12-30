# Agent Guidance

Use the SDK pinned in `global.json`. Before editing, inspect the existing diff and preserve unrelated work. Create or retain a feature branch and never commit, push, publish a package, or open a pull request unless explicitly authorized.

Validate changes with locked restore, Release build, every supported test target framework, coverage generation with the enforced threshold, package validation, and consumer restore/build for every target framework. Do not edit package versions or public API as part of baseline maintenance.
