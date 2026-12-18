# Helper for the Handoff skill.
# The handoff lives in the directory where the work is done:
#   <work dir>\HANDOFF.md                                   (active handoff)
#   <work dir>\handoff-archive\HANDOFF--<timestamp>.md      (earlier iterations)
# Work dir = the git repo root when inside a repo, otherwise the given/current directory.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('path', 'archive', 'list')]
    [string]$Action,

    [string]$WorkPath = (Get-Location).Path
)

function Get-WorkDir {
    param([string]$WorkPath)

    if (-not (Test-Path $WorkPath)) {
        throw "Work path not found: $WorkPath"
    }

    Push-Location $WorkPath
    try {
        $repoRoot = & git rev-parse --show-toplevel 2>$null
        if ($LASTEXITCODE -eq 0 -and $repoRoot) {
            return (Resolve-Path $repoRoot).Path
        }
        return (Resolve-Path $WorkPath).Path
    } finally {
        Pop-Location
    }
}

$WorkDir     = Get-WorkDir -WorkPath $WorkPath
$HandoffPath = Join-Path $WorkDir 'HANDOFF.md'
$ArchiveDir  = Join-Path $WorkDir 'handoff-archive'

switch ($Action) {
    'path' {
        $HandoffPath
    }

    'archive' {
        if (-not (Test-Path $HandoffPath)) {
            Write-Output 'No existing handoff to archive.'
            return
        }
        if (-not (Test-Path $ArchiveDir)) {
            New-Item -ItemType Directory -Path $ArchiveDir -Force | Out-Null
        }
        $timestamp = Get-Date -Format 'yyyy-MM-dd-HHmmss'
        $archived  = Join-Path $ArchiveDir "HANDOFF--$timestamp.md"
        Copy-Item -Path $HandoffPath -Destination $archived
        Write-Output "Archived to: $archived"
    }

    'list' {
        if (Test-Path $HandoffPath) {
            '{0,-70} {1:yyyy-MM-dd HH:mm}' -f $HandoffPath, (Get-Item $HandoffPath).LastWriteTime
        } else {
            Write-Output "No handoff in $WorkDir"
        }
        if (Test-Path $ArchiveDir) {
            Get-ChildItem -Path $ArchiveDir -Filter 'HANDOFF--*.md' -File |
                Sort-Object LastWriteTime -Descending |
                ForEach-Object { '  archive: {0,-60} {1:yyyy-MM-dd HH:mm}' -f $_.Name, $_.LastWriteTime }
        }
    }
}
