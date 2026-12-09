<#
.SYNOPSIS
    Safe 5-minute automated Git backup and storage monitor for THE CAGE.
.DESCRIPTION
    Detects changes, checks for conflicts and secrets, commits non-empty updates
    with "Auto backup: YYYY-MM-DD HH-MM", pushes safely to origin/main (no force),
    retries failed pushes automatically, and writes a local storage report.
#>

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$BackupDir = Join-Path $RepoRoot ".backup"
$LogFile = Join-Path $BackupDir "backup.log"
$ReportFile = Join-Path $BackupDir "storage_report.txt"
$StateFile = Join-Path $BackupDir "state.json"

if (-not (Test-Path $BackupDir)) {
    New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
}

function Write-Log {
    param([string]$Level, [string]$Message)
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$ts] [$Level] $Message"
    Add-Content -Path $LogFile -Value $line -Encoding UTF8
    # Keep log bounded to last 1000 lines
    if ((Test-Path $LogFile) -and ((Get-Content $LogFile).Count -gt 1200)) {
        $tail = Get-Content $LogFile -Tail 1000
        Set-Content -Path $LogFile -Value $tail -Encoding UTF8
    }
}

function Sanitize-Message {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return "" }
    $scrubbed = $Text -replace '(gh[pou]_|github_pat_|AKIA|AIza|sk_live_)[A-Za-z0-9_\-]+', '[REDACTED_TOKEN]'
    $scrubbed = $scrubbed -replace 'https://[^:@\s]+:[^@\s]+@', 'https://[REDACTED]@'
    return $scrubbed.Trim()
}

function Format-Bytes {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return "{0:N2} GB" -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return "{0:N2} MB" -f ($Bytes / 1MB) }
    if ($Bytes -ge 1KB) { return "{0:N2} KB" -f ($Bytes / 1KB) }
    return "$Bytes B"
}

function Get-FolderBytes {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return 0L }
    $sum = (Get-ChildItem -Path $Path -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    if ($null -eq $sum) { return 0L }
    return [long]$sum
}

function Load-State {
    if (Test-Path $StateFile) {
        try {
            return (Get-Content -Raw $StateFile | ConvertFrom-Json)
        } catch {}
    }
    return [PSCustomObject]@{
        LastSuccessfulBackup = "Never"
        LastStatus           = "INIT"
        LastGitBytes         = 0
        LastTotalBytes       = 0
    }
}

function Save-State {
    param($State)
    $State | ConvertTo-Json | Set-Content -Path $StateFile -Encoding UTF8
}

function Update-StorageReport {
    param(
        [string]$Status,
        [string]$LastSuccess,
        [long]$PrevGitBytes,
        [string]$AlertNote = ""
    )

    $totalBytes = Get-FolderBytes -Path $RepoRoot
    $gitBytes = Get-FolderBytes -Path (Join-Path $RepoRoot ".git")
    $godotBytes = Get-FolderBytes -Path (Join-Path $RepoRoot ".godot")

    $trackedCount = 0
    try {
        $tracked = & git -C $RepoRoot ls-files 2>$null
        if ($LASTEXITCODE -eq 0 -and $tracked) {
            $trackedCount = @($tracked).Count
        }
    } catch {}

    $dirLines = Get-ChildItem -Path $RepoRoot -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $sz = Get-FolderBytes -Path $_.FullName
        [PSCustomObject]@{ Name = $_.Name; Bytes = $sz }
    } | Sort-Object Bytes -Descending | Select-Object -First 8

    $alerts = @()
    if (-not [string]::IsNullOrWhiteSpace($AlertNote)) { $alerts += $AlertNote }
    if ($totalBytes -gt 100MB) { $alerts += "ALERT: Total project folder exceeds 100 MB ($(Format-Bytes $totalBytes))." }
    if ($gitBytes -gt 50MB) { $alerts += "ALERT: .git repository exceeds 50 MB ($(Format-Bytes $gitBytes))." }
    if (($PrevGitBytes -gt 0) -and (($gitBytes - $PrevGitBytes) -gt 10MB)) {
        $alerts += "ALERT: .git grew by $(Format-Bytes ($gitBytes - $PrevGitBytes)) since last check."
    }

    $lines = @(
        "================================================================"
        "THE CAGE - STORAGE & BACKUP REPORT"
        "================================================================"
        "Checked At             : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
        "Last Successful Backup : $LastSuccess"
        "Last Backup Status     : $Status"
        "Tracked Files          : $trackedCount"
        "Total Project Size     : $(Format-Bytes $totalBytes) ($totalBytes bytes)"
        ".git Repository Size   : $(Format-Bytes $gitBytes) ($gitBytes bytes)"
        ".godot Cache Size      : $(Format-Bytes $godotBytes) ($godotBytes bytes, ignored)"
        ""
        "Largest Directories:"
    )
    foreach ($d in $dirLines) {
        $lines += ("  - {0,-18} {1}" -f $d.Name, (Format-Bytes $d.Bytes))
    }
    if ($alerts.Count -gt 0) {
        $lines += ""
        $lines += "Alerts:"
        foreach ($a in $alerts) {
            $lines += "  ! $a"
            Write-Log "WARN" $a
        }
    } else {
        $lines += ""
        $lines += "Alerts: None (storage within healthy limits)"
    }

    Set-Content -Path $ReportFile -Value $lines -Encoding UTF8
    return @{ TotalBytes = $totalBytes; GitBytes = $gitBytes }
}

function Test-SecretScan {
    param([string[]]$ChangedPaths)

    # Git paths normally use forward slashes. Accept both slash styles.
    # Block sensitive filenames/directories even if the file is deleted or unreadable.
    $badNamePattern = '(^|[\\/])(\.env($|\.)|credentials($|[\\/])|secrets($|[\\/]))|(\.pem|\.key|\.p12|\.pfx|\.jks|\.keystore)$'

    $tokenPrefix1 = 'gh' + 'p_'
    $tokenPrefix2 = 'gh' + 'o_'
    $tokenPrefix3 = 'gh' + 's_'
    $tokenPrefix4 = 'AK' + 'IA'
    $tokenPrefix5 = 'AI' + 'za'
    $tokenPrefix6 = 'sk_' + 'live_'
    $privKeyHeader = '-----BEGIN ' + '.*PRIVATE KEY-----'
    $contentPattern = "($tokenPrefix1|$tokenPrefix2|$tokenPrefix3|$tokenPrefix4|$tokenPrefix5|$tokenPrefix6)[A-Za-z0-9_\-]{8,}|$privKeyHeader"

    foreach ($rel in $ChangedPaths) {
        if ([string]::IsNullOrWhiteSpace($rel)) { continue }

        $cleanRel = $rel.Trim('"').Replace('\', '/').TrimStart('./')

        if ($cleanRel -match $badNamePattern) {
            return "Blocked sensitive filename or path: $cleanRel"
        }

        $fullPath = Join-Path $RepoRoot $cleanRel
        if (-not (Test-Path -LiteralPath $fullPath)) {
            # A deleted file has no contents left to scan.
            continue
        }

        $filesToScan = @()
        $item = Get-Item -LiteralPath $fullPath -ErrorAction SilentlyContinue

        if ($null -eq $item) { continue }

        if ($item.PSIsContainer) {
            $filesToScan = @(Get-ChildItem -LiteralPath $fullPath -Recurse -File -Force -ErrorAction SilentlyContinue)
        } elseif ($item -is [System.IO.FileInfo]) {
            $filesToScan = @($item)
        }

        foreach ($file in $filesToScan) {
            # Avoid loading very large or binary assets into memory.
            if ($file.Length -ge 2MB) { continue }

            $raw = Get-Content -LiteralPath $file.FullName -Raw -ErrorAction SilentlyContinue
            if ($raw -and ($raw -match $contentPattern)) {
                $relativeFile = $file.FullName.Substring($RepoRoot.Length).TrimStart('\', '/').Replace('\', '/')
                return "Blocked potential secret/token pattern in: $relativeFile"
            }
        }
    }

    return $null
}

# Prevent overlapping scheduled runs
$mutexCreated = $false
$mutex = New-Object System.Threading.Mutex($true, "Local\THE_CAGE_AUTO_BACKUP_MUTEX", [ref]$mutexCreated)
if (-not $mutexCreated) {
    exit 0
}

try {
    Set-Location $RepoRoot
    $state = Load-State

    if (-not (Test-Path (Join-Path $RepoRoot ".git"))) {
        Write-Log "ERROR" "Git repository not initialized at $RepoRoot."
        $sizes = Update-StorageReport -Status "NO_GIT_REPO" -LastSuccess $state.LastSuccessfulBackup -PrevGitBytes $state.LastGitBytes -AlertNote "Git not initialized."
        $state.LastStatus = "NO_GIT_REPO"
        $state.LastGitBytes = $sizes.GitBytes
        $state.LastTotalBytes = $sizes.TotalBytes
        Save-State $state
        exit 1
    }

    # Safety check: active merge/rebase or index.lock
    $gitDir = Join-Path $RepoRoot ".git"
    if ((Test-Path (Join-Path $gitDir "MERGE_HEAD")) -or (Test-Path (Join-Path $gitDir "rebase-merge")) -or (Test-Path (Join-Path $gitDir "rebase-apply"))) {
        $msg = "Merge or rebase in progress. Resolve conflicts manually before resuming auto-backup."
        Write-Log "ALERT" $msg
        $sizes = Update-StorageReport -Status "CONFLICT_STOPPED" -LastSuccess $state.LastSuccessfulBackup -PrevGitBytes $state.LastGitBytes -AlertNote $msg
        $state.LastStatus = "CONFLICT_STOPPED"
        Save-State $state
        exit 0
    }

    if (Test-Path (Join-Path $gitDir "index.lock")) {
        Write-Log "WARN" "Git index.lock present; skipping cycle safely."
        exit 0
    }

    $porcelain = @(& git status --porcelain --untracked-files=all 2>&1)
    if ($LASTEXITCODE -ne 0) {
        Write-Log "ERROR" "git status failed: $(Sanitize-Message ($porcelain -join ' '))"
        exit 1
    }

    # Check conflict status markers
    foreach ($line in $porcelain) {
        if ($line -match '^(UU|AA|DD|AU|UA|DU|UD)\s') {
            $msg = "Unresolved merge conflict detected ($line). Auto-backup paused."
            Write-Log "ALERT" $msg
            $sizes = Update-StorageReport -Status "CONFLICT_STOPPED" -LastSuccess $state.LastSuccessfulBackup -PrevGitBytes $state.LastGitBytes -AlertNote $msg
            $state.LastStatus = "CONFLICT_STOPPED"
            Save-State $state
            exit 0
        }
    }

    $committedNew = $false
    if ($porcelain.Count -gt 0) {
        $candidatePaths = @()
        foreach ($entry in $porcelain) {
            if ($entry.Length -gt 3) {
                $p = $entry.Substring(3).Trim()
                if ($p -match ' -> (.+)$') { $p = $Matches[1] }
                $candidatePaths += $p
            }
        }

        $secretHit = Test-SecretScan -ChangedPaths $candidatePaths
        if ($secretHit) {
            Write-Log "ALERT" $secretHit
            $sizes = Update-StorageReport -Status "SECRET_BLOCKED" -LastSuccess $state.LastSuccessfulBackup -PrevGitBytes $state.LastGitBytes -AlertNote $secretHit
            $state.LastStatus = "SECRET_BLOCKED"
            Save-State $state
            exit 0
        }

        & git add -A 2>&1 | Out-Null
        $staged = @(& git diff --cached --name-only 2>$null)
        if ($staged.Count -gt 0) {
            $commitMsg = "Auto backup: $(Get-Date -Format 'yyyy-MM-dd HH-mm')"
            $commitOut = & git commit -m $commitMsg 2>&1
            if ($LASTEXITCODE -ne 0) {
                Write-Log "ERROR" "Commit failed: $(Sanitize-Message ($commitOut -join ' '))"
                $sizes = Update-StorageReport -Status "COMMIT_FAILED" -LastSuccess $state.LastSuccessfulBackup -PrevGitBytes $state.LastGitBytes
                $state.LastStatus = "COMMIT_FAILED"
                Save-State $state
                exit 1
            }
            $committedNew = $true
            Write-Log "INFO" "Created commit '$commitMsg' ($($staged.Count) file(s))."
        }
    }

    # Check if remote origin exists and needs push (including retrying prior unpushed commits)
    $remoteUrl = (& git remote get-url origin 2>$null)
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($remoteUrl)) {
        $msg = "No 'origin' remote configured. Local commit saved; skipping push."
        Write-Log "WARN" $msg
        $sizes = Update-StorageReport -Status "NO_REMOTE" -LastSuccess $state.LastSuccessfulBackup -PrevGitBytes $state.LastGitBytes -AlertNote $msg
        $state.LastStatus = "NO_REMOTE"
        $state.LastGitBytes = $sizes.GitBytes
        $state.LastTotalBytes = $sizes.TotalBytes
        Save-State $state
        exit 0
    }

    $hasHead = $false
    & git rev-parse --verify HEAD 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $hasHead = $true }

    $needsPush = $false
    if ($hasHead) {
        & git rev-parse --verify origin/main 2>$null | Out-Null
        if ($LASTEXITCODE -ne 0) {
            $needsPush = $true
        } else {
            $ahead = (& git rev-list --count origin/main..HEAD 2>$null)
            if ([int]$ahead -gt 0) { $needsPush = $true }
        }
    }

    $statusText = "NO_CHANGES"
    $alertNote = ""
    if ($needsPush) {
        $pushOut = & git push -u origin main 2>&1
        if ($LASTEXITCODE -eq 0) {
            $nowStr = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
            $state.LastSuccessfulBackup = $nowStr
            $statusText = "SUCCESS"
            Write-Log "INFO" "Push to origin/main succeeded."
        } else {
            $errMsg = Sanitize-Message ($pushOut -join " ")
            $statusText = "PUSH_FAILED_WILL_RETRY"
            $alertNote = "Push failed (will retry next cycle): $errMsg"
            Write-Log "ERROR" $alertNote
        }
    } elseif ($committedNew) {
        $statusText = "SUCCESS"
    }

    $sizes = Update-StorageReport -Status $statusText -LastSuccess $state.LastSuccessfulBackup -PrevGitBytes $state.LastGitBytes -AlertNote $alertNote
    $state.LastStatus = $statusText
    $state.LastGitBytes = $sizes.GitBytes
    $state.LastTotalBytes = $sizes.TotalBytes
    Save-State $state
}
finally {
    if ($mutex) {
        try { $mutex.ReleaseMutex() } catch {}
        $mutex.Dispose()
    }
}
