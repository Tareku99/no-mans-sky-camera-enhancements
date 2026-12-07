[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Game,
    [Parameter(Mandatory)][string]$Extractor,
    [Parameter(Mandatory)][string]$Compiler,
    [Parameter(Mandatory)][string]$Python,
    [string]$PythonPackages,
    [switch]$Once
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$repository = 'Tareku99/no-mans-sky-camera-enhancements'
$buildScript = Join-Path $PSScriptRoot 'New-ModRelease.ps1'
$log = Join-Path $root '.local/release-worker.log'
if ($PythonPackages) { $env:PYTHONPATH = (Resolve-Path -LiteralPath $PythonPackages).Path }

function Invoke-Checked {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program failed (exit $LASTEXITCODE)." }
}

function Write-Log {
    param([string]$Text)
    Add-Content -LiteralPath $log -Value "$(Get-Date -Format o) $Text"
}

function Set-BuildStatus {
    param($Run, [string]$State, [string]$Description, [string]$Target)
    $context = "camera-release/$($Run.id)/$($Run.run_attempt)"
    Invoke-Checked gh @('api', '--method', 'POST', "repos/$repository/statuses/$($Run.head_sha)",
        '-f', "state=$State", '-f', "context=$context", '-f', "description=$Description",
        '-f', "target_url=$Target", '--silent')
}

function Invoke-BuildRequest {
    param($Run)
    if ($Run.head_repository.full_name -ne $repository -or
        $Run.head_sha -cnotmatch '^[a-f0-9]{40}$' -or
        ($Run.event -ne 'push' -and $Run.event -ne 'workflow_dispatch')) { return }
    if ($Run.actor.login -ne 'Tareku99' -or $Run.triggering_actor.login -ne 'Tareku99') { return }
    if ($Run.event -eq 'push' -and $Run.head_branch -cne 'main') { return }
    $jobs = Invoke-Checked gh @('api', "repos/$repository/actions/runs/$($Run.id)/attempts/$($Run.run_attempt)/jobs") | ConvertFrom-Json
    if (-not ($jobs.jobs | Where-Object { $_.name -eq 'validate' -and $_.conclusion -eq 'success' })) { return }

    $context = "camera-release/$($Run.id)/$($Run.run_attempt)"
    $statuses = Invoke-Checked gh @('api', "repos/$repository/commits/$($Run.head_sha)/statuses?per_page=100") | ConvertFrom-Json
    $previous = $statuses | Where-Object context -CEQ $context | Select-Object -First 1
    if ($previous.state -in @('success','failure','error')) { return }

    Set-BuildStatus $Run 'pending' 'Building both mod variants on Windows' $Run.html_url
    try {
        Invoke-Checked git @('check-ref-format', "refs/heads/$($Run.head_branch)") | Out-Null
        Invoke-Checked git @('fetch', '--no-tags', 'origin', "refs/heads/$($Run.head_branch)") | Out-Null
        $version = Invoke-Checked git @('show', "$($Run.head_sha):VERSION")
        if ($version -cnotmatch '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$') {
            throw 'VERSION must have the form X.Y.Z.'
        }
        $tag = "v$version"
        if ($Run.head_branch -cne 'main') { $tag += "-beta.$($Run.head_sha.Substring(0, 12))" }
        $existing = & gh release view $tag --repo $repository --json url,isPrerelease,isDraft 2>$null
        $hasRelease = $LASTEXITCODE -eq 0
        $buildArgs = @{
            Version = $version; Branch = $Run.head_branch; Commit = $Run.head_sha
            Game = $Game; Extractor = $Extractor; Compiler = $Compiler; Python = $Python
            BuildOnly = $hasRelease
        }
        if ($Run.head_branch -ceq 'main' -and -not $hasRelease) {
            $latest = Invoke-Checked gh @('release','view','--repo',$repository,'--json','tagName','--jq','.tagName')
            if ($latest -match '^v(\d+\.\d+\.\d+)$' -and [version]$version -le [version]$Matches[1]) {
                throw 'The stable release version must increase.'
            }
        }
        & $buildScript @buildArgs *>&1 | ForEach-Object { Write-Log ([string]$_) }
        if ($hasRelease) {
            $published = $existing | ConvertFrom-Json
            if ($published.isDraft) { throw "Release $tag is still a draft." }
            Set-BuildStatus $Run 'success' "Built successfully; $tag already exists" $published.url
        } else {
            $url = Invoke-Checked gh @('release','view',$tag,'--repo',$repository,'--json','url','--jq','.url')
            Set-BuildStatus $Run 'success' "Published GitHub release $tag" $url
        }
    } catch {
        Write-Log "Run $($Run.id) failed: $_"
        Set-BuildStatus $Run 'failure' 'See the Windows build agent log for details' $Run.html_url
    }
}

Push-Location -LiteralPath $root
try {
    do {
        try {
            $runs = Invoke-Checked gh @('api', "repos/$repository/actions/workflows/build-release.yml/runs?status=in_progress&per_page=30") | ConvertFrom-Json
            foreach ($run in ($runs.workflow_runs | Sort-Object created_at)) { Invoke-BuildRequest $run }
        } catch {
            Write-Log "Poll failed: $_"
            if ($Once) { throw }
        }
        if (-not $Once) { Start-Sleep -Seconds 15 }
    } while (-not $Once)
} finally { Pop-Location }
