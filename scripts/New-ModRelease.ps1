[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$')][string]$Version,
    [Parameter(Mandatory)][string]$Branch,
    [ValidatePattern('^[a-f0-9]{40}$')][string]$Commit,
    [Parameter(Mandatory)][string]$Game,
    [Parameter(Mandatory)][string]$Extractor,
    [Parameter(Mandatory)][string]$Compiler,
    [string]$Python = 'python',
    [switch]$BuildOnly
)

$ErrorActionPreference = 'Stop'

function Invoke-Checked {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program failed (exit $LASTEXITCODE)." }
}

$root = Split-Path -Parent $PSScriptRoot
$gamePath = (Resolve-Path -LiteralPath $Game).Path
$extractorPath = (Resolve-Path -LiteralPath $Extractor).Path
$compilerPath = (Resolve-Path -LiteralPath $Compiler).Path

Push-Location -LiteralPath $root
try {
    $repo = Invoke-Checked gh @('repo', 'view', '--json', 'nameWithOwner,defaultBranchRef') | ConvertFrom-Json
    $defaultBranch = $repo.defaultBranchRef.name
    Invoke-Checked git @('check-ref-format', "refs/heads/$Branch")
    Invoke-Checked git @('fetch', '--no-tags', 'origin', "refs/heads/$Branch")
    $branchHead = Invoke-Checked git @('rev-parse', '--verify', 'FETCH_HEAD^{commit}')
    if ($Commit) {
        Invoke-Checked git @('merge-base', '--is-ancestor', $Commit, $branchHead)
    } else {
        $Commit = $branchHead
    }
    $beta = $Branch -cne $defaultBranch
    $tag = "v$Version"
    if ($beta) { $tag += "-beta.$($commit.Substring(0, 12))" }

    $output = Join-Path $root ".local/release-builds/$tag-$($commit.Substring(0, 12))"
    $scratch = Join-Path ([IO.Path]::GetTempPath()) ("camera-enhancements-" + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $scratch | Out-Null
    try {
        $sourceZip = Join-Path $scratch 'source.zip'
        $source = Join-Path $scratch 'source'
        Invoke-Checked git @('archive', '--format=zip', "--output=$sourceZip", $commit)
        Expand-Archive -LiteralPath $sourceZip -DestinationPath $source
        $builder = Join-Path $source 'scripts/build.py'
        Invoke-Checked $Python @($builder, '--game', $gamePath, '--extractor', $extractorPath,
            '--compiler', $compilerPath, '--output', $output)
    } finally {
        $scratchRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd([IO.Path]::DirectorySeparatorChar)
        $resolvedScratch = (Resolve-Path -LiteralPath $scratch).Path
        if ((Split-Path -Parent $resolvedScratch) -eq $scratchRoot -and
            (Split-Path -Leaf $resolvedScratch) -match '^camera-enhancements-[0-9a-f]{32}$' -and
            -not ((Get-Item -LiteralPath $resolvedScratch).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            Remove-Item -LiteralPath $resolvedScratch -Recurse -Force
        }
    }

    Write-Output "Built $tag from $Branch at $commit"
    Write-Output "Packages: $output"
    if ($BuildOnly) { return }

    # Never silently replace a release or reuse an unrelated tag.
    $remoteTags = Invoke-Checked git @('ls-remote', 'origin', "refs/tags/$tag", "refs/tags/$tag^{}")
    if ($remoteTags) {
        $tagCommit = (($remoteTags | Select-Object -Last 1) -split '\t')[0]
        if ($tagCommit -ne $commit) { throw "Tag $tag points to a different commit." }
    }
    $existing = & gh release list --repo $repo.nameWithOwner --limit 100 --json tagName --jq '.[].tagName'
    if ($LASTEXITCODE -ne 0) { throw 'Could not verify existing releases.' }
    if ($tag -in $existing) { throw "Release $tag already exists." }
    $notes = "Built from $Branch at $commit. Camera data and package checks passed. In-game testing is tracked separately."
    $files = @('nms-camera-enhancements-vehicles.zip', 'nms-camera-enhancements-third-person.zip', 'SHA256SUMS.txt') |
        ForEach-Object { Join-Path $output $_ }
    $arguments = @('release', 'create', $tag) + $files + @('--repo', $repo.nameWithOwner,
        '--target', $commit, '--title', "Camera Enhancements $tag", '--notes', $notes)
    if ($beta) { $arguments += @('--prerelease', '--latest=false') }
    else { $arguments += '--latest' }
    Invoke-Checked gh $arguments
} finally {
    Pop-Location
}
