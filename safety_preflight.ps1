$ProjectRoot = 'C:\Users\EDUKULLA DEEKSHITH\AntigravityProjects\hi'
$BackupRoot = 'C:\Users\EDUKULLA DEEKSHITH\THE_CAGE_BACKUP_PRE_MCP'
$SavePath = Join-Path $env:APPDATA 'Godot\app_userdata\THE CAGE\the_cage_save.json'
$HashPath = Join-Path $BackupRoot 'pre_mcp_hashes.csv'

Write-Output '=== STEP 1: Verify critical paths ==='
$projectExists = Test-Path $ProjectRoot
$saveCandidates = @(
    $SavePath,
    "$env:APPDATA\Godot\app_userdata\THE CAGE\the_cage_save.json",
    "$env:LOCALAPPDATA\Godot\app_userdata\THE CAGE\the_cage_save.json",
    "$env:USERPROFILE\AppData\Roaming\Godot\app_userdata\THE CAGE\the_cage_save.json"
) | Select-Object -Unique
Write-Output "ProjectRoot exists: $projectExists"
Write-Output 'Save candidates checked (presence only):'
$foundSave = $null
foreach ($cand in $saveCandidates) {
    $exists = Test-Path $cand
    Write-Output "  $cand -> $exists"
    if ($exists -and -not $foundSave) { $foundSave = $cand }
}
if ($foundSave) { $SavePath = $foundSave }
Write-Output "Selected save path: $SavePath exists=$(Test-Path $SavePath)"

Write-Output ''
Write-Output '=== STEP 2: Record original SHA-256 hashes ==='
if (Test-Path $SavePath) {
    $saveHash = (Get-FileHash -Algorithm SHA256 -Path $SavePath).Hash
    Write-Output "SAVE_SHA256 $saveHash"
} else {
    Write-Output 'SAVE_FILE_NOT_FOUND'
    $saveHash = 'NOT_FOUND'
}

$filesToHash = @(
    'project.godot',
    'Scripts/Core/GameState.gd',
    'Game/Cage01/Cage01.gd',
    'addons/godot_mcp/plugin.cfg',
    'addons/godot_mcp/plugin.gd',
    'addons/godot_mcp/handlers/server_handler.gd',
    'addons/godot_mcp/handlers/input_handler.gd'
)

Write-Output 'PROJECT_FILE_HASHES (relative path -> SHA256):'
foreach ($rel in $filesToHash) {
    $full = Join-Path $ProjectRoot $rel
    if (Test-Path $full) {
        $h = (Get-FileHash -Algorithm SHA256 -Path $full).Hash
        Write-Output "$rel $h"
    } else {
        Write-Output "$rel MISSING"
    }
}

Write-Output ''
Write-Output '=== STEP 3: Create verified backup ==='
Write-Output "BackupRoot: $BackupRoot"
if (Test-Path $BackupRoot) {
    Write-Output 'BackupRoot already exists - listing top level only:'
    Get-ChildItem $BackupRoot | Select-Object Name, Length, LastWriteTime | Format-Table -AutoSize | Out-String | Write-Output
} else {
    New-Item -ItemType Directory -Path $BackupRoot -Force | Out-Null
    Write-Output 'Created BackupRoot'
}

# Copy project (excluding .godot cache rebuildable? - include everything to be safe)
$destProject = Join-Path $BackupRoot 'project_snapshot'
if (Test-Path $destProject) {
    Write-Output 'Snapshot already exists at $destProject - will verify identity first'
    $snapshotHash = (Get-FileHash -Algorithm SHA256 -Path $destProject).Hash
    Write-Output "Snapshot hash: $writeHash"
    Write-Output "Identity check: $($hash == (Get-FileHash -Algorithm SHA256 -Path $destProject).Hash)"
} else {
    New-Item -ItemType Directory -Path $destProject -Force | Out-Null
    Write-Output 'Created project_snapshot directory'
    # Copy everything, including .git
    robocopy $ProjectRoot $destProject /E /R:1 /W:1 /NFL /NDL /NJH /NJS | Out-Null
    $rc = $LASTEXITCODE
    Write-Output "robocopy exit code: $rc (0-7 = success)"
    if ($rc -ne 0) { Write-Output "robocopy failed - aborting backup" }
    Write-Output 'Snapshot created: ' + (Test-Path $destProject)

Write-Output ''
Write-Output '=== STEP 4: Verify backup ==='
# Verify project files
foreach ($rel in $filesToHash) {
    $orig = Join-Path $ProjectRoot $rel
    $copy = Join-Path $destProject $rel
    if (Test-Path $orig -and Test-Path $copy) {
        $ho = (Get-FileHash -Algorithm SHA256 -Path $orig).Hash
        $hc = (Get-FileHash -Algorithm SHA256 -Path $copy).Hash
        Write-Output "$rel MATCH=$($ho -eq $hc) $ho == $hc"
    } else {
        Write-Output "$rel VERIFY_SKIPPED orig=$(Test-Path $orig) copy=$(Test-Path $copy)"
    }
}

Write-Output '=== STEP 5: Record hashes CSV ==='
$rows = @()
$rows += [PSCustomObject]@{ Item='SAVE'; RelativePath=$SavePath; SHA256=$saveHash }
foreach ($rel in $filesToHash) {
    $full = Join-Path $ProjectRoot $rel
    $h = if (Test-Path $full) { (Get-FileHash -Algorithm SHA256 -Path $full).Hash } else { 'MISSING' }
    $rows += [PSCustomObject]@{ Item='FILE'; RelativePath=$rel; SHA256=$h }
}
$rows | Export-Csv -Path $HashPath -NoTypeInformation
Write-Output 'Hashes written to: ' + $HashPath
Write-Output 'PREFLIGHT_COMPLETE'