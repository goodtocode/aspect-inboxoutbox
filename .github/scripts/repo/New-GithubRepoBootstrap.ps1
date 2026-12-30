# ================================
# GitHub repo bootstrap (PowerShell)
# Creates repo, enables security, branch policy, environments
# Requires: GitHub CLI (gh) + authenticated session
# ================================
#
# Pre-requisites (auto-executed):
# - Installs GitHub CLI if not present
# - Prompts for GitHub authentication if not already authenticated
#
# Example usage (copy/paste):
#
#   .\New-GithubRepoBootstrap.ps1 -Owner goodtocode -Repo my-repo -Visibility private
#   .\New-GithubRepoBootstrap.ps1 -Owner goodtocode -Repo my-oss-repo -Oss
#
param(
  [Parameter(Mandatory = $true)][string]$Owner,
  [Parameter(Mandatory = $true)][string]$Repo,
  [ValidateSet('public', 'private')][string]$Visibility = 'private',
  [switch]$Oss, # if set, will use MIT license and public visibility
  [string[]]$ProductionReviewers = @('goodtocode'),
  [bool]$PreventProductionSelfReview = $false
)

# ---- 0) Create repository with README, .gitignore, license (if OSS)
$license = $Oss.IsPresent ? 'mit' : $null
$vis = $Oss.IsPresent ? 'public' : $Visibility

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
  Write-Host "GitHub CLI not found. Installing via winget..." -ForegroundColor Red
  winget install --id GitHub.cli -e --silent
  Write-Host "GitHub CLI installed. Please restart your terminal or PowerShell session, then re-run this script." -ForegroundColor Red
  exit
}

# Check authentication
$ghAuth = gh auth status 2>$null
if (-not $ghAuth) {
  Write-Host "GitHub CLI not authenticated. Please login." -ForegroundColor Red
  gh auth login
}

Write-Host "Checking if repo exists..."
$repoExists = gh repo view "$Owner/$Repo" 2>$null
if (-not $repoExists) {
  $createArgs = @(
    'repo', 'create', "$Owner/$Repo",
    "--$vis",
    '--add-readme',
    '--gitignore', 'VisualStudio'
  )
  if ($license) { $createArgs += @('--license', $license) }
  Write-Host "DEBUG: gh $($createArgs -join ' ')"
  gh @createArgs | Out-Null
  Write-Host "Created repo $Owner/$Repo"
  # Re-check repo existence after creation
  $repoExists = gh repo view "$Owner/$Repo" 2>$null
}
else {
  Write-Host "Repo $Owner/$Repo already exists. Skipping creation."
}

# ---- 1) Allow auto-merge (repo-level toggle)
# Enables future workflows to set --auto on PRs
if ($repoExists) {
  $autoMergeStatus = gh api "repos/$Owner/$Repo" | ConvertFrom-Json | Select-Object -ExpandProperty allow_auto_merge
  if (-not $autoMergeStatus) {
    gh api -X PATCH "repos/$Owner/$Repo" -f allow_auto_merge=true | Out-Null
    Write-Host "Enabled auto-merge."
  }
  else {
    Write-Host "Auto-merge already enabled."
  }
}

# ---- 2) Enable security & analysis: Secret Scanning + Push Protection (fixed payload)
if ($repoExists) {
  $repoJson = gh api "repos/$Owner/$Repo" | ConvertFrom-Json
  if ($repoJson.PSObject.Properties.Name -contains 'security_and_analysis') {
    $secStatus = $repoJson.security_and_analysis
    if ($secStatus.secret_scanning.status -ne "enabled" -or $secStatus.secret_scanning_push_protection.status -ne "enabled") {
      $ghArgs = @(
        'api',
        '-X', 'PATCH',
        "repos/$Owner/$Repo",
        '-f', 'secret_scanning.status=enabled',
        '-f', 'secret_scanning_push_protection.status=enabled'
      )
      $response = gh @ghArgs
      Write-Host "Enabled secret scanning and push protection."
    }
    else {
      Write-Host "Secret scanning and push protection already enabled."
    }
  } else {
    Write-Host "Warning: 'security_and_analysis' property not found in repo API response. Skipping secret scanning and push protection setup."
  }
}

# ---- 3) Enable Dependabot alerts & security updates (and add version updates file)
# Alerts / Security updates are repository settings endpoints.
# (If your org enforces these by default, you can skip.)
# List/enable endpoints are under Repositories API group. 
# Add dependabot.yml (version updates) if you want scheduled updates:
$dependabotYml = @"
version: 2
updates:
  - package-ecosystem: "nuget"
    directory: "/"
    schedule:
      interval: "weekly"
  - package-ecosystem: "github-actions"
    directory: "/"
    schedule:
      interval: "weekly"
"@

$tmp = New-TemporaryFile
$dependabotYml | Set-Content -NoNewline -Path $tmp
if ($repoExists) {
  $fileExists = gh api "/repos/$Owner/$Repo/contents/.github/dependabot.yml" 2>$null
  if (-not $fileExists) {
    gh api --method PUT "/repos/$Owner/$Repo/contents/.github/dependabot.yml" `
      -f message="chore: add dependabot version updates" `
      -f content="$( [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes((Get-Content $tmp -Raw))) )" `
      -f branch="main" | Out-Null
    Write-Host "Added dependabot.yml."
  }
  else {
    Write-Host "dependabot.yml already exists. Skipping."
  }
}
Remove-Item $tmp -Force

# ---- 4) (Option A) Add Advanced CodeQL workflow file for full automation
# Or Advanced setup is workflow-based & fully automatable. [8](https://graphite.com/guides/github-merge-queue)
$codeqlYml = @"
name: CodeQL
on:
  push:
    branches: [ main, dev ]
  pull_request:
    branches: [ main, dev ]
  schedule:
    - cron: '0 6 * * 1'
permissions:
  contents: read
  security-events: write
jobs:
  analyze:
    runs-on: ubuntu-latest
    strategy:
      matrix:
        language: [ 'csharp' ]
    steps:
      - uses: actions/checkout@v4
      - uses: github/codeql-action/init@v4
        with:
          languages: '`${{ matrix.language }}'
      - uses: github/codeql-action/autobuild@v3
      - uses: github/codeql-action/analyze@v3
"@

$tmp = New-TemporaryFile
$codeqlYml | Set-Content -NoNewline -Path $tmp
if ($repoExists) {
  $fileExists = gh api "/repos/$Owner/$Repo/contents/.github/workflows/codeql-analysis.yml" 2>$null
  if (-not $fileExists) {
    gh api --method PUT "/repos/$Owner/$Repo/contents/.github/workflows/codeql-analysis.yml" `
      -f message="ci: add CodeQL advanced workflow" `
      -f content="$( [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes((Get-Content $tmp -Raw))) )" `
      -f branch="main" | Out-Null
    Write-Host "Added CodeQL workflow."
  }
  else {
    Write-Host "CodeQL workflow already exists. Skipping."
  }
}
Remove-Item $tmp -Force

# ---- 5) Create a new ruleset called 'main-ruleset' (modern GitHub Ruleset API)
# This is the new recommended way to enforce branch policies.
if ($repoExists) {
  Write-Host "Creating 'main-ruleset' for branch 'main'..."
  $rulesetBodyObj = @{
    name        = "main-ruleset"
    target      = "branch"
    enforcement = "active"
    conditions  = @{
      ref_name = @{
        include = @("refs/heads/main")
        exclude = @()
      }
    }
    rules       = @(
        # Require PR before merging
        @{ type = "pull_request" },
        # Require linear history
        @{ type = "required_linear_history" }
    )
    # Note: To allow force-push for emergencies, add a bypass_actors array with your user/team and bypass_mode="always".
    # Example: bypass_actors = @(@{ actor_id = 123456; actor_type = "User"; bypass_mode = "always" })
  }
  $rulesetBody = $rulesetBodyObj | ConvertTo-Json -Compress -Depth 5

  $existingRulesets = gh api "/repos/$Owner/$Repo/rulesets" | ConvertFrom-Json
  $mainRuleset = $existingRulesets | Where-Object { $_.name -eq "main-ruleset" }
  if (-not $mainRuleset) {
    $response = $rulesetBody | gh api -X POST "/repos/$Owner/$Repo/rulesets" --input - -H "Accept: application/vnd.github+json"
    Write-Host "'main-ruleset' created."
  }
  else {
    Write-Host "'main-ruleset' already exists. Skipping creation."
  }
}
# Ref: https://docs.github.com/en/rest/branches/rulesets?apiVersion=2022-11-28

# ---- 6) Create Environments: development & production
# The production approval gate is external environment configuration and is reconciled on every run.
# development has no required reviewers; production requires the configured reviewer users.
if ($repoExists) {
  $developmentBody = @{
    wait_timer = 0
    prevent_self_review = $false
    reviewers = @()
    deployment_branch_policy = @{
      protected_branches = $false
      custom_branch_policies = $false
    }
  } | ConvertTo-Json -Compress -Depth 5

  Write-Host "Reconciling development environment without reviewers..."
  $developmentBody | gh api -X PUT "repos/$Owner/$Repo/environments/development" --input - -H "Accept: application/vnd.github+json" | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "Failed to reconcile the development environment." }
  Write-Host "Development environment reconciled."

  $normalizedReviewers = @($ProductionReviewers | ForEach-Object { $_.Trim().TrimStart('@') } | Where-Object { $_ } | Select-Object -Unique)
  if ($normalizedReviewers.Count -eq 0) { throw "At least one production reviewer username is required." }
  if ($normalizedReviewers.Count -gt 6) { throw "GitHub environments support at most six production reviewers." }

  $productionReviewerRules = @()
  foreach ($reviewerName in $normalizedReviewers) {
    $reviewerJson = gh api "users/$reviewerName" -H "Accept: application/vnd.github+json"
    if ($LASTEXITCODE -ne 0) { throw "Unable to resolve production reviewer '$reviewerName'." }
    $reviewer = $reviewerJson | ConvertFrom-Json
    if ($null -eq $reviewer.id) { throw "Production reviewer '$reviewerName' did not return a GitHub user ID." }
    $productionReviewerRules += @{
      type = 'User'
      id = [int64]$reviewer.id
    }
  }

  $productionBody = @{
    wait_timer = 0
    prevent_self_review = $PreventProductionSelfReview
    reviewers = $productionReviewerRules
    deployment_branch_policy = @{
      protected_branches = $false
      custom_branch_policies = $true
    }
  } | ConvertTo-Json -Compress -Depth 5

  Write-Host "Reconciling protected production environment and required reviewers..."
  $productionBody | gh api -X PUT "repos/$Owner/$Repo/environments/production" --input - -H "Accept: application/vnd.github+json" | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "Failed to reconcile the production environment." }

  $policiesEndpoint = "repos/$Owner/$Repo/environments/production/deployment-branch-policies"
  $policiesJson = gh api $policiesEndpoint -H "Accept: application/vnd.github+json"
  if ($LASTEXITCODE -ne 0) { throw "Unable to read production deployment branch policies." }
  $policies = @((($policiesJson | ConvertFrom-Json).branch_policies))
  $allBranchesPolicies = @($policies | Where-Object { $_.name -eq '*' })

  foreach ($policy in @($policies | Where-Object { $_.name -ne '*' })) {
    gh api -X DELETE "$policiesEndpoint/$($policy.id)" -H "Accept: application/vnd.github+json" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Failed to remove obsolete production branch policy '$($policy.name)'." }
  }
  if ($allBranchesPolicies.Count -gt 1) {
    foreach ($duplicatePolicy in @($allBranchesPolicies | Select-Object -Skip 1)) {
      gh api -X DELETE "$policiesEndpoint/$($duplicatePolicy.id)" -H "Accept: application/vnd.github+json" | Out-Null
      if ($LASTEXITCODE -ne 0) { throw "Failed to remove duplicate production all-branches policy." }
    }
  }
  if ($allBranchesPolicies.Count -eq 0) {
    @{ name = '*' } | ConvertTo-Json -Compress | gh api -X POST $policiesEndpoint --input - -H "Accept: application/vnd.github+json" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Failed to allow all branches through the production custom branch policy." }
  }

  Write-Host "Production environment reconciled with required reviewers and an all-branches policy."
}
Write-Host "✅ Bootstrap completed for $Owner/$Repo"
