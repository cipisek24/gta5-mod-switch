<#
.SYNOPSIS
    GTA V Mod Switch - turn all your GTA V mods OFF (for GTA Online) and back ON (for Story Mode).

.DESCRIPTION
    Finds the GTA V install (Steam, Epic or Rockstar Games Launcher, Legacy or Enhanced),
    detects mod files in the game folder and moves them into a backup folder next to the
    game folder ("_<game folder> MODS OFF"). Running it again with -Mode On moves them back.
    Nothing is ever deleted or overwritten.

.PARAMETER Mode
    Off    - move all mods out of the game folder
    On     - move them back
    Status - only show what is where
    Without -Mode an interactive menu is shown.

.PARAMETER GamePath
    Use this game folder instead of detecting it.

.PARAMETER DryRun
    Show what would be moved, but move nothing.

.PARAMETER NoPause
    Do not wait for Enter at the end (for use from other scripts).

.EXAMPLE
    .\GTA-Mod-Switch.ps1 -Mode Off -DryRun
#>
[CmdletBinding()]
param(
    [ValidateSet('Off', 'On', 'Status')] [string]$Mode,
    [string]$GamePath,
    [switch]$DryRun,
    [switch]$NoPause
)

$ErrorActionPreference = 'Stop'
$AppVersion = '1.0.0'
$ConfigFile = Join-Path $PSScriptRoot 'mods.txt'
$SavedPathFile = Join-Path $PSScriptRoot 'game-path.txt'

# ---------------------------------------------------------------------------
# What counts as a mod (top level of the game folder, wildcards allowed)
# ---------------------------------------------------------------------------
$DefaultModPatterns = @(
    # ASI plugins and ASI loaders / proxy DLLs (none of these ship with the game)
    '*.asi', 'dinput8.dll', 'xinput1_3.dll', 'xinput1_4.dll', 'xinput9_1_0.dll',
    'version.dll', 'dsound.dll', 'winmm.dll', 'winhttp.dll', 'dxgi.dll',
    'd3d9.dll', 'd3d11.dll', 'd3d12.dll', 'asiloader.log',
    # Script Hook V and Script Hook V .NET
    'ScriptHookV*', 'NativeTrainer*', 'scripts',
    # mods folder loaders (OpenIV.asi, OpenRPF.asi) and OpenIV install data
    'mods', 'OpenIV*', 'OpenRPF*', 'OIV_*',
    # ReShade and ENB
    'ReShade*', 'reshade-*', '*.addon', '*.addon32', '*.addon64', 'enb*',
    # RAGE Plugin Hook / LSPDFR
    'RAGEPluginHook*', 'RAGENativeUI*', 'plugins', 'lspdfr', 'LSPD First Response*',
    # Popular mods and loaders that use their own folders
    'onigiri', 'menyooStuff', 'lml', 'EnhancedNativeTrainer*', 'ent-config.xml',
    'TrainerV*', 'SimpleTrainer*'
)

# Files and folders of the game itself. These are never moved.
$GameFiles = @(
    'GTA5.exe', 'GTA5_BE.exe', 'GTA5_Enhanced.exe', 'GTA5_Enhanced_BE.exe',
    'PlayGTAV.exe', 'GTAVLauncher.exe', 'GTAVLanguageSelect.exe',
    '*.rpf', 'rpf.cache', 'update', 'x64', 'BattlEye', 'Redistributables',
    'Installers', 'D3D12-REDIST', 'ReadMe', '.egstore',
    'bink2w64.dll', 'steam_api64.dll', 'amd_ags_x64.dll', 'amd_fidelityfx_*.dll',
    'dstorage*.dll', 'fvad.dll', 'GFSDK_*.dll', 'libcurl.dll', 'libtox.dll',
    'nvngx_*.dll', 'oo2core_*.dll', 'opus*.dll', 'sl.*.dll', 'XCurl.dll', 'zlib1.dll',
    'GPUPerfAPIDX11-x64.dll', 'NvPmApi.Core.win64.dll', 'd3dcompiler_*.dll',
    'd3dcsx_*.dll', 'EOSSDK-*.dll', 'commandline.txt', 'version.txt', 'LICENSE',
    'installscript*.vdf', 'title.rgl', 'index.bin', 'steam_appid.txt', 'uninstall.exe'
)

$GameProcesses = 'GTA5', 'GTA5_BE', 'GTA5_Enhanced', 'GTA5_Enhanced_BE', 'PlayGTAV', 'GTAVLauncher'

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
function Write-Line([string]$Text = '', [string]$Color = 'Gray') { Write-Host $Text -ForegroundColor $Color }

function Exit-Script([int]$Code) {
    if (-not $NoPause) { Write-Line; Read-Host 'Press Enter to close' | Out-Null }
    exit $Code
}

function Test-Like([string]$Name, $Patterns) {
    foreach ($p in $Patterns) { if ($Name -like $p) { return $true } }
    return $false
}

function Read-Config {
    $extra = @(); $never = @()
    if (Test-Path -LiteralPath $ConfigFile) {
        foreach ($raw in Get-Content -LiteralPath $ConfigFile) {
            $line = $raw.Trim()
            if (-not $line -or $line.StartsWith('#')) { continue }
            if ($line.StartsWith('!')) { $never += $line.Substring(1).Trim() } else { $extra += $line }
        }
    }
    [pscustomobject]@{
        Patterns = $DefaultModPatterns + $extra
        Protect  = $GameFiles + $never
    }
}

function Get-Edition([string]$Dir) {
    if (Test-Path -LiteralPath (Join-Path $Dir 'GTA5_Enhanced.exe')) { return 'Enhanced' }
    if (Test-Path -LiteralPath (Join-Path $Dir 'GTA5.exe')) { return 'Legacy' }
    return $null
}

function Find-GameInstalls {
    $found = New-Object System.Collections.Generic.List[object]
    $add = {
        param($Path, $Store)
        if (-not $Path) { return }
        $Path = "$Path".Trim().Trim('"').TrimEnd('\')
        if (-not (Test-Path -LiteralPath $Path -PathType Container)) { return }
        $full = (Get-Item -LiteralPath $Path).FullName.TrimEnd('\')
        $edition = Get-Edition $full
        if (-not $edition) { return }
        foreach ($f in $found) { if ($f.Path -eq $full) { return } }
        $found.Add([pscustomobject]@{ Path = $full; Edition = $edition; Store = $Store })
    }

    # Steam: every library folder listed in libraryfolders.vdf
    $steamRoots = @()
    foreach ($key in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam') {
        $v = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
        if ($v -and $v.SteamPath) { $steamRoots += ($v.SteamPath -replace '/', '\') }
        if ($v -and $v.InstallPath) { $steamRoots += $v.InstallPath }
    }
    $libraries = @()
    foreach ($root in ($steamRoots | Select-Object -Unique)) {
        $libraries += $root
        $vdf = Join-Path $root 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            $text = Get-Content -LiteralPath $vdf -Raw
            foreach ($m in [regex]::Matches($text, '"path"\s+"([^"]+)"')) { $libraries += ($m.Groups[1].Value -replace '\\\\', '\') }
        }
    }
    foreach ($lib in ($libraries | Select-Object -Unique)) {
        $common = Join-Path $lib 'steamapps\common'
        if (Test-Path -LiteralPath $common) {
            Get-ChildItem -LiteralPath $common -Directory -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -like 'Grand Theft Auto V*' } |
                ForEach-Object { & $add $_.FullName 'Steam' }
        }
    }

    # Epic Games Launcher manifests
    $manifests = Join-Path $env:ProgramData 'Epic\EpicGamesLauncher\Data\Manifests'
    if (Test-Path -LiteralPath $manifests) {
        Get-ChildItem -LiteralPath $manifests -Filter '*.item' -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                $j = Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json
                if ("$($j.DisplayName)" -like '*Grand Theft Auto V*') { & $add $j.InstallLocation 'Epic' }
            } catch { }
        }
    }

    # Rockstar Games Launcher (registry)
    foreach ($base in 'HKLM:\SOFTWARE\WOW6432Node\Rockstar Games', 'HKLM:\SOFTWARE\Rockstar Games') {
        if (Test-Path $base) {
            Get-ChildItem $base -ErrorAction SilentlyContinue | ForEach-Object {
                $p = (Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue).InstallFolder
                & $add $p 'Rockstar'
            }
        }
    }

    # Default install folders as a last resort
    foreach ($p in @(
            "$env:ProgramFiles\Rockstar Games\Grand Theft Auto V",
            "$env:ProgramFiles\Rockstar Games\Grand Theft Auto V Enhanced",
            "$env:ProgramFiles\Epic Games\GTAV",
            "$env:ProgramFiles\Epic Games\GTAVEnhanced")) { & $add $p 'Default folder' }

    return $found.ToArray()
}

function Resolve-Game {
    if ($GamePath) {
        if (-not (Get-Edition $GamePath)) { Write-Line "No GTA5.exe or GTA5_Enhanced.exe in: $GamePath" Red; Exit-Script 1 }
        return (Get-Item -LiteralPath $GamePath).FullName.TrimEnd('\')
    }
    if (Test-Path -LiteralPath $SavedPathFile) {
        $saved = (Get-Content -LiteralPath $SavedPathFile -Raw).Trim()
        if ($saved -and (Get-Edition $saved)) { return $saved }
    }

    $installs = @(Find-GameInstalls)
    if ($installs.Count -eq 1) { return $installs[0].Path }

    if ($installs.Count -gt 1) {
        Write-Line 'More than one GTA V install was found:' Cyan
        for ($i = 0; $i -lt $installs.Count; $i++) {
            Write-Line ("  [{0}] {1}  ({2}, {3})" -f ($i + 1), $installs[$i].Path, $installs[$i].Edition, $installs[$i].Store)
        }
        while ($true) {
            $answer = Read-Host 'Which one? (number)'
            $n = 0
            if ([int]::TryParse($answer, [ref]$n) -and $n -ge 1 -and $n -le $installs.Count) {
                $choice = $installs[$n - 1].Path
                Set-Content -LiteralPath $SavedPathFile -Value $choice -Encoding UTF8
                Write-Line "Saved to game-path.txt. Delete that file to choose again." DarkGray
                return $choice
            }
        }
    }

    Write-Line 'GTA V was not found automatically.' Yellow
    while ($true) {
        $answer = (Read-Host 'Paste the game folder (the one with GTA5.exe or GTA5_Enhanced.exe), or Q to quit').Trim().Trim('"')
        if ($answer -eq 'q') { Exit-Script 1 }
        if ($answer -and (Get-Edition $answer)) {
            $choice = (Get-Item -LiteralPath $answer).FullName.TrimEnd('\')
            Set-Content -LiteralPath $SavedPathFile -Value $choice -Encoding UTF8
            return $choice
        }
        Write-Line 'That folder has no GTA5.exe or GTA5_Enhanced.exe.' Red
    }
}

function Get-ModItems([string]$Dir, $Config) {
    $entries = @(Get-ChildItem -LiteralPath $Dir -Force -ErrorAction SilentlyContinue)
    $mods = @{}
    foreach ($e in $entries) {
        if (Test-Like $e.Name $Config.Protect) { continue }
        if (Test-Like $e.Name $Config.Patterns) { $mods[$e.Name.ToLower()] = $e }
    }
    # Companion files: NVE.asi also takes NVE.ini, NVE.bin, an "NVE" folder, ...
    $bases = @($mods.Values | Where-Object { -not $_.PSIsContainer -and @('.asi', '.dll') -contains $_.Extension } |
            ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_.Name) })
    foreach ($e in $entries) {
        if ($mods.ContainsKey($e.Name.ToLower()) -or (Test-Like $e.Name $Config.Protect)) { continue }
        $base = if ($e.PSIsContainer) { $e.Name } else { [IO.Path]::GetFileNameWithoutExtension($e.Name) }
        if ($bases -contains $base) { $mods[$e.Name.ToLower()] = $e }
    }
    return @($mods.Values | Sort-Object Name)
}

function Get-UnknownItems([string]$Dir, $Config, $ModItems) {
    $modNames = @($ModItems | ForEach-Object { $_.Name })
    return @(Get-ChildItem -LiteralPath $Dir -Force -ErrorAction SilentlyContinue | Where-Object {
            ($modNames -notcontains $_.Name) -and -not (Test-Like $_.Name $Config.Protect)
        } | Sort-Object Name)
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-Writable([string]$Dir) {
    try {
        $probe = Join-Path $Dir ('.modswitch-' + [guid]::NewGuid().ToString('N'))
        [IO.File]::WriteAllText($probe, 'x')
        Remove-Item -LiteralPath $probe -Force
        return $true
    } catch { return $false }
}

function Restart-Elevated([string]$Game) {
    Write-Line 'This folder needs administrator rights. Asking Windows for them...' Yellow
    $argList = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Mode $Mode -GamePath `"$Game`""
    if ($DryRun) { $argList += ' -DryRun' }
    try { Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList }
    catch { Write-Line 'Administrator rights were refused. Nothing was moved.' Red; Exit-Script 1 }
    exit 0
}

function Move-Items($Items, [string]$To) {
    $moved = 0; $problems = 0
    foreach ($item in $Items) {
        $dst = Join-Path $To $item.Name
        if (Test-Path -LiteralPath $dst) {
            Write-Line "  SKIPPED $($item.Name) - it is in both places, sort it out by hand." Yellow
            $problems++; continue
        }
        if ($DryRun) { Write-Line "  would move $($item.Name)"; $moved++; continue }
        try {
            Move-Item -LiteralPath $item.FullName -Destination $dst -ErrorAction Stop
            Write-Line "  moved $($item.Name)"; $moved++
        } catch {
            Write-Line "  FAILED $($item.Name) - $($_.Exception.Message)" Red; $problems++
        }
    }
    return [pscustomobject]@{ Moved = $moved; Problems = $problems }
}

function Show-Unknown($Unknown) {
    if ($Unknown.Count -eq 0) { return }
    Write-Line
    Write-Line 'Left in the game folder because they are not known mod or game files:' DarkYellow
    foreach ($u in $Unknown) { Write-Line "  $($u.Name)" DarkYellow }
    Write-Line 'If any of these belong to a mod, add their names to mods.txt.' DarkYellow
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
$config = Read-Config
$game = Resolve-Game
$edition = Get-Edition $game
$stash = Join-Path (Split-Path $game -Parent) ('_' + (Split-Path $game -Leaf) + ' MODS OFF')

$modItems = @(Get-ModItems $game $config)
$stashItems = @()
if (Test-Path -LiteralPath $stash) { $stashItems = @(Get-ChildItem -LiteralPath $stash -Force) }

if ($modItems.Count -gt 0 -and $stashItems.Count -eq 0) { $state = 'ON'; $stateColor = 'Green' }
elseif ($modItems.Count -eq 0 -and $stashItems.Count -gt 0) { $state = 'OFF'; $stateColor = 'Cyan' }
elseif ($modItems.Count -eq 0) { $state = 'no mods found'; $stateColor = 'Gray' }
else { $state = 'MIXED (mods in both places)'; $stateColor = 'Yellow' }

Write-Line "GTA V Mod Switch $AppVersion" White
Write-Line "Game:    $game ($edition)"
Write-Line "Backup:  $stash"
Write-Line "Mods:    $state  -  $($modItems.Count) in game folder, $($stashItems.Count) in backup" $stateColor
Write-Line

if (-not $Mode) {
    Write-Line '  [1] Mods OFF  (for GTA Online)'
    Write-Line '  [2] Mods ON   (Story Mode with mods)'
    Write-Line '  [3] Preview Mods OFF (moves nothing)'
    Write-Line '  [4] Show details'
    Write-Line '  [Q] Quit'
    while (-not $Mode) {
        switch ((Read-Host 'Choose').Trim().ToLower()) {
            '1' { $Mode = 'Off' }
            '2' { $Mode = 'On' }
            '3' { $Mode = 'Off'; $DryRun = $true }
            '4' { $Mode = 'Status' }
            'q' { exit 0 }
        }
    }
    Write-Line
}

if ($Mode -eq 'Status') {
    Write-Line 'Mods in the game folder:' White
    if ($modItems.Count) { $modItems | ForEach-Object { Write-Line "  $($_.Name)" } } else { Write-Line '  (none)' }
    Write-Line 'In the backup folder:' White
    if ($stashItems.Count) { $stashItems | ForEach-Object { Write-Line "  $($_.Name)" } } else { Write-Line '  (none)' }
    Show-Unknown (Get-UnknownItems $game $config $modItems)
    Exit-Script 0
}

if (Get-Process -Name $GameProcesses -ErrorAction SilentlyContinue) {
    Write-Line 'GTA V or its launcher is running. Close it first, then run this again.' Red
    Exit-Script 1
}

if ($Mode -eq 'Off') {
    Write-Line '=== MODS OFF (for GTA Online) ===' Cyan
    $items = $modItems; $from = $game; $to = $stash
} else {
    Write-Line '=== MODS ON (Story Mode with mods) ===' Cyan
    $items = $stashItems; $from = $stash; $to = $game
}
if ($DryRun) { Write-Line '(preview - nothing is moved)' Yellow }

if ($items.Count -eq 0) {
    if ($Mode -eq 'Off') { Write-Line 'No mods found in the game folder - they already seem to be OFF.' Green }
    else { Write-Line 'The backup folder is empty - mods already seem to be ON.' Green }
} else {
    if (-not $DryRun) {
        $parent = Split-Path $game -Parent
        if (-not ((Test-Writable $game) -and (Test-Writable $parent))) {
            if (-not (Test-Admin)) { Restart-Elevated $game }
            Write-Line 'Cannot write to the game folder, even as administrator. Nothing was moved.' Red
            Exit-Script 1
        }
        if (-not (Test-Path -LiteralPath $to)) { New-Item -ItemType Directory -Path $to | Out-Null }
    }

    $result = Move-Items $items $to
    if ($Mode -eq 'On' -and -not $DryRun -and (Test-Path -LiteralPath $stash) -and
        -not (Get-ChildItem -LiteralPath $stash -Force)) {
        Remove-Item -LiteralPath $stash -Force
    }

    Write-Line
    $verb = if ($DryRun) { 'would be moved' } else { 'moved' }
    $color = if ($result.Problems) { 'Yellow' } else { 'Green' }
    Write-Line "$($result.Moved) item(s) $verb, $($result.Problems) problem(s)." $color
}

if ($Mode -eq 'Off') {
    Show-Unknown (Get-UnknownItems $game $config $modItems)
    Write-Line
    Write-Line 'Before playing GTA Online:' Cyan
    Write-Line '  - remove -nobattleye from the launch options if you added it'
    Write-Line '  - if a mod ever changed the ORIGINAL game files (not the mods folder),'
    Write-Line '    verify the game files in Steam / Epic / Rockstar Launcher first'
} else {
    Write-Line
    Write-Line 'Start Story Mode with BattlEye off (-nobattleye in the launch options).' Cyan
}

if ($result -and $result.Problems) { Exit-Script 1 }
Exit-Script 0
