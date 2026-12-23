<#
.SYNOPSIS
    Installs the fleet into a repo, or upgrades a 1.x, 2.x, or 3.x install.

.DESCRIPTION
    Shows what would change by default. Pass -Apply to make the changes. Never commits.

    A fleet file is replaced or removed only if its content matches a version this repo has shipped
    (ignoring line endings). Anything edited locally is left alone and listed for you to reconcile.
    fleet-config.instructions.md belongs to the target project and is never overwritten.

    -ShowEdits prints each locally edited file as a diff against the closest shipped version.

.EXAMPLE
    .\Install-Fleet.ps1 -Target C:\Code\my-repo -ShowEdits
    .\Install-Fleet.ps1 -Target C:\Code\my-repo -Apply
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Target,
    [switch]$Apply,
    [switch]$ShowEdits
)

$ErrorActionPreference = 'Stop'

$configFile = 'instructions/fleet-config.instructions.md'
$managed = @(
    'agents/validator.agent.md'
    'instructions/definition-of-done.instructions.md'
)
$retired = @(
    'agents/planner.agent.md'
    'agents/researcher.agent.md'
    'agents/critic.agent.md'
    'instructions/fleet.instructions.md'
    'instructions/fleet-capabilities.instructions.md'
    'instructions/plan.instructions.md'
    'instructions/quality-rubric.instructions.md'
    'instructions/quality-rubric.detail.instructions.md'
    'skills/fleet-loop/SKILL.md'
    'skills/plan-management/SKILL.md'
)
$digestReadme = 'plans/digests/README.md'
$retiredConfigKeys = 'COVERAGE_FLOOR', 'DIGEST_DIR', 'SPIKE_DIR'
$referencePattern = 'fleet-loop|plan-management|quality-rubric|fleet-capabilities|fleet\.instructions|' +
    '[^a-z-]plan\.instructions|@(planner|researcher|critic)([^a-z-]|$)|plans/digests|CEARFS'

function Get-NormalizedText([string]$Text) {
    $Text.TrimStart([char]0xFEFF).Replace("`r", '').TrimEnd()
}

function Get-FileText([string]$Path) {
    Get-NormalizedText ([IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8))
}

function Get-ShippedVersion([string]$SourcePath) {
    foreach ($commit in @(git -C $PSScriptRoot log --full-history --format=%H --diff-filter=AM -- $SourcePath)) {
        Get-NormalizedText ((git -C $PSScriptRoot show "${commit}:$SourcePath") -join "`n")
    }
}

function Test-Shipped([string]$SourcePath, [string]$Text) {
    @(Get-ShippedVersion $SourcePath) -ccontains $Text
}

function Show-LocalEdit([string]$SourcePath, [string]$Path) {
    $text = Get-FileText (Join-Path $Target $Path)
    $closest = Get-ShippedVersion $SourcePath |
        Sort-Object { @(Compare-Object ($_ -split "`n") ($text -split "`n")).Count } |
        Select-Object -First 1
    $temp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid())
    New-Item -ItemType Directory -Path $temp | Out-Null
    try {
        [IO.File]::WriteAllText((Join-Path $temp 'shipped'), "$closest`n")
        [IO.File]::WriteAllText((Join-Path $temp 'yours'), "$text`n")
        Write-Output "`n--- Your edits to $Path"
        git -C $temp -c core.autocrlf=false --no-pager diff --no-index --no-color -U1 -- shipped yours | Select-Object -Skip 4
    }
    finally { Remove-Item -LiteralPath $temp -Recurse -Force }
}

function Assert-RepoRoot([string]$Path, [string]$Label) {
    $prefix = git -C $Path rev-parse --show-prefix
    if ($LASTEXITCODE -ne 0 -or $prefix) { throw "$Label must be the root of a Git repo: $Path" }
}

$Target = (Resolve-Path -LiteralPath $Target).ProviderPath
Assert-RepoRoot $PSScriptRoot 'agent-fleet (run this from a clone, not a copied folder)'
Assert-RepoRoot $Target 'Target'
if ((git -C $PSScriptRoot rev-parse --is-shallow-repository) -eq 'true') {
    throw 'agent-fleet is a shallow clone. Run "git fetch --unshallow" so shipped versions can be compared.'
}
if (Test-Path -LiteralPath (Join-Path $Target 'payload/dot-github')) {
    throw 'Target is the agent-fleet repo itself.'
}

$plan = [Collections.Generic.List[object]]::new()
function Add-Step([string]$Action, [string]$Path, [string]$Source) {
    $plan.Add([pscustomobject]@{ Action = $Action; Path = $Path; Source = $Source })
}

$previousEncoding = [Console]::OutputEncoding
try {
    # Git writes UTF-8; without this, Windows PowerShell misreads shipped files and calls them edited.
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)

    foreach ($file in $managed) {
        $source = "payload/dot-github/$file"
        $path = Join-Path $Target ".github/$file"
        if (-not (Test-Path -LiteralPath $path)) { Add-Step 'add' ".github/$file" $source; continue }
        $text = Get-FileText $path
        if ($text -ceq (Get-FileText (Join-Path $PSScriptRoot $source))) { Add-Step 'current' ".github/$file" $source }
        elseif (Test-Shipped $source $text) { Add-Step 'update' ".github/$file" $source }
        else { Add-Step 'reconcile' ".github/$file" $source }
    }

    if (Test-Path -LiteralPath (Join-Path $Target ".github/$configFile")) { Add-Step 'keep' ".github/$configFile" }
    else { Add-Step 'add' ".github/$configFile" "payload/dot-github/$configFile" }

    $retiredPaths = @($retired | ForEach-Object { @{ Path = ".github/$_"; Source = "payload/dot-github/$_" } })
    $retiredPaths += @{ Path = $digestReadme; Source = "payload/$digestReadme" }
    foreach ($item in $retiredPaths) {
        $path = Join-Path $Target $item.Path
        if (-not (Test-Path -LiteralPath $path)) { continue }
        if (Test-Shipped $item.Source (Get-FileText $path)) { Add-Step 'remove' $item.Path $item.Source }
        else { Add-Step 'reconcile' $item.Path $item.Source }
    }

    $changes = @($plan | Where-Object { $_.Action -in 'add', 'update', 'remove' })
    if ($Apply -and $changes) {
        $dirty = @(git -C $Target status --porcelain -- $changes.Path)
        if ($dirty) { throw "Commit or stash these files in the target first:`n$($dirty -join "`n")" }

        foreach ($step in $changes) {
            $path = Join-Path $Target $step.Path
            if ($step.Action -eq 'remove') {
                Remove-Item -LiteralPath $path
                $parent = Split-Path $path
                if (-not (Get-ChildItem -LiteralPath $parent -Force)) { Remove-Item -LiteralPath $parent }
            }
            else {
                New-Item -ItemType Directory -Force -Path (Split-Path $path) | Out-Null
                Copy-Item -LiteralPath (Join-Path $PSScriptRoot $step.Source) -Destination $path -Force
            }
        }
    }

    $labels = [ordered]@{
        add       = 'Add'
        update    = 'Update (no local edits)'
        remove    = 'Remove (retired, no local edits)'
        current   = 'Already current'
        keep      = 'Keep (owned by this project)'
        reconcile = 'RECONCILE BY HAND (has local edits, left alone)'
    }
    Write-Output $(if ($Apply) { "Applied to $Target" } else { "Preview for $Target (nothing changed)" })
    foreach ($action in $labels.Keys) {
        $steps = @($plan | Where-Object Action -EQ $action)
        if ($steps) {
            Write-Output "`n$($labels[$action])"
            $steps | ForEach-Object { Write-Output "  $($_.Path)" }
        }
    }

    $configPath = Join-Path $Target ".github/$configFile"
    if (Test-Path -LiteralPath $configPath) {
        $configText = Get-FileText $configPath
        $oldKeys = @($retiredConfigKeys | Where-Object { $configText -match "(?m)^\|\s*``$_``" })
        if ($oldKeys) { Write-Output "`nRetired settings still in fleet-config`n  $($oldKeys -join ', ')" }
    }

    $excluded = @($retiredPaths.Path + ($managed | ForEach-Object { ".github/$_" }) + 'plans') |
        ForEach-Object { ":(exclude)$_" }
    $references = @(git -C $Target grep -InE $referencePattern -- . $excluded)
    if ($references) {
        Write-Output "`nOther files that mention retired fleet parts"
        $references | ForEach-Object { $p = $_ -split ':', 3; [pscustomobject]@{ File = $p[0]; Line = $p[1] } } |
            Group-Object File |
            ForEach-Object { Write-Output "  $($_.Name): line $($_.Group.Line -join ', ')" }
    }

    $digests = @(Get-ChildItem -Path (Join-Path $Target 'plans/digests') -Filter *.json -File -ErrorAction SilentlyContinue)
    if ($digests) { Write-Output "`nOld research digests, left alone`n  $($digests.Count) file(s) in plans/digests" }

    if ($ShowEdits) {
        $plan | Where-Object Action -EQ 'reconcile' | ForEach-Object { Show-LocalEdit $_.Source $_.Path }
    }

    Write-Output $(if ($Apply) { "`nNext: finish the steps in SETUP.md, then review the diff and commit." }
        elseif ($changes) { "`nRun again with -Apply to make the changes. SETUP.md covers what to do by hand." }
        else { "`nNothing to add, update, or remove." })
}
finally {
    [Console]::OutputEncoding = $previousEncoding
}
exit 0
