<#
.SYNOPSIS
Safely link repository skills into Windows global agent skill directories using NTFS Junctions.

.DESCRIPTION
Dev-only helper for Windows PowerShell 5.1+.
- Discovers all skills under <repo>\skills\*\*\SKILL.md.
- Safely distinguishes: absent path, valid Junction/Symlink, dangling Junction/Symlink, and normal directory/file.
- NEVER deletes existing normal directories or targets of Junctions.
- By default, skips existing normal directories/files with a CONFLICT warning (exit code 2).
- Use -Backup to rename existing normal directories to <name>.bak.<timestamp> before creating a Junction.
- Use -DryRun to preview actions without touching the filesystem.
#>
[CmdletBinding()]
param(
    [string[]]$TargetDirs = @(
        (Join-Path $HOME '.agents\skills'),
        (Join-Path $HOME '.gemini\config\skills')
    ),
    [switch]$Backup,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

function Normalize-PathString([string]$PathValue) {
    if ([string]::IsNullOrWhiteSpace($PathValue)) { return '' }
    $clean = $PathValue.Trim()
    if ($clean.StartsWith('\??\')) { $clean = $clean.Substring(4) }
    try {
        return [IO.Path]::GetFullPath($clean).TrimEnd('\', '/').ToUpperInvariant()
    } catch {
        return $clean.TrimEnd('\', '/').ToUpperInvariant()
    }
}

function Get-PathState([string]$PathValue) {
    $item = Get-Item -LiteralPath $PathValue -Force -ErrorAction SilentlyContinue
    if ($null -eq $item) {
        return @{ Kind = 'Absent'; LinkType = ''; Target = '' }
    }

    $isReparse = [bool]($item.Attributes -band [IO.FileAttributes]::ReparsePoint)
    $linkType = if ($item.LinkType) { [string]$item.LinkType } elseif ($isReparse) { 'ReparsePoint' } else { '' }
    $targetRaw = if ($item.Target) { (@($item.Target) | Select-Object -First 1) } else { '' }

    if ($isReparse -or $linkType) {
        $targetExists = $false
        if ($targetRaw) {
            $cleanTarget = if ($targetRaw.StartsWith('\??\')) { $targetRaw.Substring(4) } else { $targetRaw }
            $targetExists = Test-Path -LiteralPath $cleanTarget
        } else {
            $targetExists = Test-Path -LiteralPath $PathValue
        }
        if (-not $targetExists) {
            return @{ Kind = 'DanglingLink'; LinkType = $linkType; Target = $targetRaw }
        }
        return @{ Kind = 'ValidLink'; LinkType = $linkType; Target = $targetRaw }
    }

    if ($item.PSIsContainer) {
        return @{ Kind = 'NormalDir'; LinkType = ''; Target = '' }
    }
    return @{ Kind = 'NormalFile'; LinkType = ''; Target = '' }
}

function Get-UniqueBackupPath([string]$BaseTarget) {
    $stamp = Get-Date -Format 'yyyyMMddHHmmss'
    $baseBak = "$BaseTarget.bak.$stamp"
    if ($null -eq (Get-Item -LiteralPath $baseBak -Force -ErrorAction SilentlyContinue)) {
        return $baseBak
    }
    $i = 1
    while ($null -ne (Get-Item -LiteralPath "$baseBak.$i" -Force -ErrorAction SilentlyContinue)) {
        $i++
    }
    return "$baseBak.$i"
}

function Remove-LinkOnly([string]$LinkPath, [bool]$IsFileLink) {
    if ($IsFileLink) {
        [IO.File]::Delete($LinkPath)
    } else {
        # cmd rmdir removes only the Junction/reparse point and never deletes target contents.
        cmd /c "rmdir ""$LinkPath""" | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to remove link: $LinkPath (exit $LASTEXITCODE)"
        }
    }
}

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$repoNorm = Normalize-PathString $repoRoot
$skillsRoot = Join-Path $repoRoot 'skills'

$skillFiles = Get-ChildItem -LiteralPath $skillsRoot -Filter 'SKILL.md' -Recurse -File | Where-Object {
    $_.FullName -notmatch '\\(node_modules|deprecated)\\'
}

if (-not $skillFiles -or $skillFiles.Count -eq 0) {
    Write-Error "No SKILL.md files found under $skillsRoot"
    exit 1
}

$conflicts = 0

foreach ($dest in $TargetDirs) {
    $destState = Get-PathState $dest
    if ($destState.Kind -eq 'ValidLink' -or $destState.Kind -eq 'DanglingLink') {
        $destTargetNorm = Normalize-PathString $destState.Target
        if ($destTargetNorm -eq $repoNorm -or $destTargetNorm.StartsWith($repoNorm + '\')) {
            Write-Error "Refusing to write into $dest because it links into this repository ($($destState.Target))."
            exit 1
        }
    }

    if ($destState.Kind -eq 'Absent' -and -not $DryRun) {
        New-Item -ItemType Directory -Path $dest -Force | Out-Null
    }

    foreach ($skillFile in $skillFiles) {
        $srcDir = $skillFile.Directory.FullName
        $srcNorm = Normalize-PathString $srcDir
        $name = $skillFile.Directory.Name
        $targetPath = Join-Path $dest $name
        $state = Get-PathState $targetPath

        switch ($state.Kind) {
            'Absent' {
                if ($DryRun) {
                    Write-Host "[dry-run] CREATE Junction: $targetPath -> $srcDir"
                } else {
                    New-Item -ItemType Junction -Path $targetPath -Target $srcDir | Out-Null
                    Write-Host "LINKED: $targetPath -> $srcDir"
                }
            }
            'ValidLink' {
                $existingNorm = Normalize-PathString $state.Target
                if ($existingNorm -eq $srcNorm) {
                    Write-Host "UP-TO-DATE: $targetPath -> $srcDir"
                } else {
                    if ($DryRun) {
                        Write-Host "[dry-run] RELINK ($($state.LinkType)): $targetPath (was $($state.Target)) -> $srcDir"
                    } else {
                        $item = Get-Item -LiteralPath $targetPath -Force
                        Remove-LinkOnly -LinkPath $targetPath -IsFileLink (-not $item.PSIsContainer)
                        New-Item -ItemType Junction -Path $targetPath -Target $srcDir | Out-Null
                        Write-Host "RELINKED: $targetPath -> $srcDir (old target preserved: $($state.Target))"
                    }
                }
            }
            'DanglingLink' {
                if ($DryRun) {
                    Write-Host "[dry-run] REPAIR DanglingLink ($($state.LinkType)): $targetPath (was $($state.Target)) -> $srcDir"
                } else {
                    $item = Get-Item -LiteralPath $targetPath -Force
                    Remove-LinkOnly -LinkPath $targetPath -IsFileLink (-not $item.PSIsContainer)
                    New-Item -ItemType Junction -Path $targetPath -Target $srcDir | Out-Null
                    Write-Host "REPAIRED DANGLING LINK: $targetPath -> $srcDir"
                }
            }
            default {
                if ($Backup) {
                    $bakPath = Get-UniqueBackupPath $targetPath
                    if ($DryRun) {
                        Write-Host "[dry-run] BACKUP $($state.Kind): $targetPath -> $bakPath; CREATE Junction -> $srcDir"
                    } else {
                        Move-Item -LiteralPath $targetPath -Destination $bakPath
                        New-Item -ItemType Junction -Path $targetPath -Target $srcDir | Out-Null
                        Write-Host "BACKED UP: $targetPath -> $bakPath; LINKED -> $srcDir"
                    }
                } else {
                    Write-Warning "CONFLICT (skipped): $targetPath is an existing $($state.Kind). Re-run with -Backup to preserve and replace."
                    $conflicts++
                }
            }
        }
    }
}

if ($conflicts -gt 0) {
    Write-Warning "Completed with $conflicts conflict(s) skipped (no user files were deleted)."
    exit 2
}
exit 0
