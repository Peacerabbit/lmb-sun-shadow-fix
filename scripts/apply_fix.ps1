param(
    [ValidateSet('install', 'uninstall')]
    [string]$Action = 'install'
)

$ErrorActionPreference = 'Stop'
$PkgRoot = Split-Path -Parent $PSScriptRoot

function Test-LmbDir {
    param([string]$Dir)
    if ([string]::IsNullOrWhiteSpace($Dir)) { return $false }
    try {
        return ([System.IO.Directory]::Exists($Dir) -and
                [System.IO.File]::Exists([System.IO.Path]::Combine($Dir, 'lmb.toml')) -and
                [System.IO.Directory]::Exists([System.IO.Path]::Combine($Dir, 'bin')))
    } catch {
        return $false
    }
}

function Find-LmbDir {
    $candidates = @(
        (Split-Path -Parent $PkgRoot),
        'C:\Games\LarpMoreBetter-0.8.1',
        'D:\games\LarpMoreBetter-0.8.1'
    )
    foreach ($c in $candidates) {
        if (Test-LmbDir $c) {
            return $c
        }
    }

    Write-Host 'Please select your LarpMoreBetter-0.8.1 folder in the popup window...' -ForegroundColor Cyan
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = 'Select your LarpMoreBetter-0.8.1 folder (the one containing lmb.toml and bin\)'
        $dlg.ShowNewFolderButton = $false
        $owner = New-Object System.Windows.Forms.Form
        $owner.TopMost = $true
        $owner.StartPosition = 'CenterScreen'
        $owner.Width = 1
        $owner.Height = 1
        $owner.Opacity = 0
        $owner.ShowInTaskbar = $false
        $res = $dlg.ShowDialog($owner)
        $owner.Dispose()
        if ($res -eq [System.Windows.Forms.DialogResult]::OK -and $dlg.SelectedPath) {
            $chosen = $dlg.SelectedPath
            if ((Split-Path -Leaf $chosen) -ieq 'bin') {
                $parent = Split-Path -Parent $chosen
                if (Test-LmbDir $parent) { return $parent }
            }
            return $chosen
        }
    } catch {}

    $entered = Read-Host 'Enter full path to your LarpMoreBetter-0.8.1 folder'
    $entered = $entered.Trim('"').Trim()
    if ($entered -and (Split-Path -Leaf $entered) -ieq 'bin') {
        $parent = Split-Path -Parent $entered
        if (Test-LmbDir $parent) { return $parent }
    }
    return $entered
}

function Set-TomlKey {
    param(
        [string]$Text,
        [string]$Section,
        [string]$Key,
        [string]$Value
    )
    $lines = [System.Collections.Generic.List[string]]::new()
    foreach ($l in ($Text -split "`r?`n")) { [void]$lines.Add($l) }

    $secHeader = "[$Section]"
    $secStart = -1
    $secEnd = $lines.Count
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $t = $lines[$i].Trim()
        if ($t -eq $secHeader) {
            $secStart = $i
            for ($j = $i + 1; $j -lt $lines.Count; $j++) {
                if ($lines[$j].Trim() -match '^\[.+\]$') {
                    $secEnd = $j
                    break
                }
            }
            break
        }
    }

    $entry = "$Key = $Value"
    if ($secStart -eq -1) {
        if ($lines.Count -gt 0 -and $lines[$lines.Count - 1].Trim() -ne '') {
            [void]$lines.Add('')
        }
        [void]$lines.Add($secHeader)
        [void]$lines.Add($entry)
        return ($lines -join "`r`n")
    }

    $pattern = "^\s*$([regex]::Escape($Key))\s*="
    for ($i = $secStart + 1; $i -lt $secEnd; $i++) {
        if ($lines[$i] -match $pattern) {
            $lines[$i] = $entry
            return ($lines -join "`r`n")
        }
    }

    $insertAt = $secEnd
    while ($insertAt -gt $secStart + 1 -and $lines[$insertAt - 1].Trim() -eq '') {
        $insertAt--
    }
    $lines.Insert($insertAt, $entry)
    return ($lines -join "`r`n")
}

function Remove-TomlKey {
    param(
        [string]$Text,
        [string]$Section,
        [string]$Key
    )
    $lines = [System.Collections.Generic.List[string]]::new()
    foreach ($l in ($Text -split "`r?`n")) { [void]$lines.Add($l) }

    $secHeader = "[$Section]"
    $secStart = -1
    $secEnd = $lines.Count
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Trim() -eq $secHeader) {
            $secStart = $i
            for ($j = $i + 1; $j -lt $lines.Count; $j++) {
                if ($lines[$j].Trim() -match '^\[.+\]$') {
                    $secEnd = $j
                    break
                }
            }
            break
        }
    }
    if ($secStart -eq -1) { return $Text }

    $pattern = "^\s*$([regex]::Escape($Key))\s*="
    for ($i = $secEnd - 1; $i -gt $secStart; $i--) {
        if ($lines[$i] -match $pattern) {
            $lines.RemoveAt($i)
        }
    }
    return ($lines -join "`r`n")
}

$LmbDir = Find-LmbDir
if (-not $LmbDir -or -not [System.IO.Directory]::Exists([System.IO.Path]::Combine($LmbDir, 'bin'))) {
    Write-Host "ERROR: Could not find a valid LarpMoreBetter folder (missing 'bin' subfolder)." -ForegroundColor Red
    exit 1
}

$TomlPath = [System.IO.Path]::Combine($LmbDir, 'lmb.toml')
$RunningPath = [System.IO.Path]::Combine($LmbDir, 'lmb.toml.running')
if ([System.IO.File]::Exists($RunningPath)) {
    Write-Host 'ERROR: GTA VI / LarpMoreBetter is currently running (lmb.toml.running exists).' -ForegroundColor Red
    Write-Host 'Please close the game completely and run this script again.' -ForegroundColor Yellow
    exit 1
}

$BinDir = [System.IO.Path]::Combine($LmbDir, 'bin')

if ($Action -eq 'uninstall') {
    Write-Host "Restoring original LMB files in: $LmbDir" -ForegroundColor Cyan
    foreach ($exe in @('larp.exe', 'larp-znver5.exe')) {
        $bak = [System.IO.Path]::Combine($BinDir, "$exe.orig.bak")
        $dst = [System.IO.Path]::Combine($BinDir, $exe)
        if ([System.IO.File]::Exists($bak)) {
            Copy-Item -LiteralPath $bak -Destination $dst -Force
            Write-Host "  Restored bin\$exe from .orig.bak" -ForegroundColor Green
        }
    }
    $tomlBak = [System.IO.Path]::Combine($LmbDir, 'lmb.toml.before-shadow-fix.bak')
    if ([System.IO.File]::Exists($tomlBak)) {
        Copy-Item -LiteralPath $tomlBak -Destination $TomlPath -Force
        Write-Host '  Restored lmb.toml from lmb.toml.before-shadow-fix.bak' -ForegroundColor Green
    }
    Write-Host 'Done! Stock files restored.' -ForegroundColor Green
    exit 0
}

Write-Host "Installing Sun Shadow Fix into: $LmbDir" -ForegroundColor Cyan

foreach ($exe in @('larp.exe', 'larp-znver5.exe')) {
    $src = [System.IO.Path]::Combine([System.IO.Path]::Combine($PkgRoot, 'bin'), $exe)
    $dst = [System.IO.Path]::Combine($BinDir, $exe)
    $bak = [System.IO.Path]::Combine($BinDir, "$exe.orig.bak")
    if ([System.IO.File]::Exists($src)) {
        if ([System.IO.File]::Exists($dst) -and -not [System.IO.File]::Exists($bak)) {
            Copy-Item -LiteralPath $dst -Destination $bak -Force
            Write-Host "  Backed up original bin\$exe -> bin\$exe.orig.bak" -ForegroundColor DarkGray
        }
        Copy-Item -LiteralPath $src -Destination $dst -Force
        Write-Host "  Installed patched bin\$exe" -ForegroundColor Green
    }
}

if (-not [System.IO.File]::Exists($TomlPath)) {
    Write-Host "WARNING: lmb.toml not found in $LmbDir yet." -ForegroundColor Yellow
    Write-Host 'Run LMB Launcher once to complete initial setup, then run install_shadow_fix.bat again.' -ForegroundColor Yellow
    exit 0
}

$tomlBak = [System.IO.Path]::Combine($LmbDir, 'lmb.toml.before-shadow-fix.bak')
if (-not [System.IO.File]::Exists($tomlBak)) {
    Copy-Item -LiteralPath $TomlPath -Destination $tomlBak -Force
    Write-Host '  Backed up lmb.toml -> lmb.toml.before-shadow-fix.bak' -ForegroundColor DarkGray
}

$content = Get-Content -LiteralPath $TomlPath -Raw -Encoding UTF8
$content = Remove-TomlKey $content 'overrides' 'LARP_OCCLUSION_AVX512'
$content = Remove-TomlKey $content 'overrides' 'LARP_LOCAL_NO_BUBBLE'
$content = Set-TomlKey $content 'graphics'  'directional_shadow_quality'  '"high"'
$content = Set-TomlKey $content 'graphics'  'soft_shadows'                '"low"'
$content = Set-TomlKey $content 'raw_block' 'rt_directional_shadows'      '"low"'
$content = Set-TomlKey $content 'raw_block' 'shadow_alpha_shadow_quality' '"high"'
$content = Set-TomlKey $content 'overrides' 'LARP_ALLOW_CUSTOM_EXE'       '"1"'
$content = Set-TomlKey $content 'overrides' 'LARP_CSM_FULL_FRUSTUM'       '"1"'
$content = Set-TomlKey $content 'overrides' 'LARP_CSM_LAMBDA'             '"0.78"'
$content = Set-TomlKey $content 'overrides' 'LARP_CSM_NO_HALFRES'         '"1"'
$content = Set-TomlKey $content 'overrides' 'LARP_CSM_RES'                '"3072"'
$content = Set-TomlKey $content 'overrides' 'LARP_LOCAL_BUBBLE_SCALE'     '"2.50"'
$content = Set-TomlKey $content 'overrides' 'LARP_LOCAL_NO_DEMOTE'        '"1"'
$content = Set-TomlKey $content 'overrides' 'LARP_LOCAL_RES'              '"1024"'
$content = Set-TomlKey $content 'overrides' 'LARP_LOCAL_TIER_BOOST'       '"2.5"'
$content = Set-TomlKey $content 'overrides' 'LARP_RR_FIREFLY_CLAMP'       '"2.0"'

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($TomlPath, $content, $utf8NoBom)
Write-Host '  Updated lmb.toml shadow settings & [overrides]' -ForegroundColor Green
Write-Host ''
Write-Host 'SUCCESS! Sun Shadow Fix installed. You can now launch GTA VI via LMB Launcher.' -ForegroundColor Green
