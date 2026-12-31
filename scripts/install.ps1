# Installs the SingStar theme into every UltraStar Deluxe copy on this PC. Started by install.bat.
# For game folders that only an administrator may change, it starts itself again with -ProtectedFolders.
param([string]$ProtectedFolders)

$ErrorActionPreference = 'Stop'
$packageRoot = Split-Path -Parent $PSScriptRoot
$appData = Join-Path $env:APPDATA 'ultrastardx'

function Find-Game($shortcutFolder) {
    # The official installer is 32-bit, so its registry key and default folder are the x86 ones.
    $folders = @(
        $shortcutFolder
        foreach ($software in 'HKLM:\SOFTWARE\WOW6432Node', 'HKLM:\SOFTWARE') {
            $key = "$software\Microsoft\Windows\CurrentVersion\Uninstall\UltraStar Deluxe"
            (Get-ItemProperty $key -ErrorAction SilentlyContinue).InstallDir
        }
        $roots = @(
            ${env:ProgramFiles(x86)}, $env:ProgramFiles, $env:ProgramW6432,
            $env:APPDATA, $env:LOCALAPPDATA, (Join-Path $env:LOCALAPPDATA 'Programs')
        ) | Where-Object { $_ }
        Get-ChildItem $roots -Directory -Filter '*ultrastar*' -ErrorAction SilentlyContinue |
            ForEach-Object { $_.FullName }
    )
    $folders | Where-Object { $_ -and (Test-Game $_) } | ForEach-Object { $_.TrimEnd('\') } | Sort-Object -Unique
}

function Test-Game($folder) {
    [IO.File]::Exists("$folder\ultrastardx.exe")
}

function Copy-Theme($folder) {
    $themes = Join-Path $folder 'themes'
    [void][IO.Directory]::CreateDirectory($themes)
    Copy-Item -LiteralPath (Join-Path $packageRoot 'SingStar') -Destination $themes -Recurse -Force
    Copy-Item -LiteralPath (Join-Path $packageRoot 'SingStar.ini') -Destination $themes -Force
    Copy-Item -LiteralPath (Join-Path $packageRoot 'icon\icon.ico') -Destination (Join-Path $themes 'SingStar') -Force
}

function Copy-ThemeAsAdmin($folders) {
    $arguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -ProtectedFolders "{1}"' -f
        $PSCommandPath, ($folders -join '|')
    $process = Start-Process "$PSHOME\powershell.exe" $arguments -Verb RunAs -WindowStyle Hidden -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw 'The theme could not be copied.' }
}

function Select-Theme($folder) {
    $config = Join-Path $folder 'config.ini'
    $encoding = [Text.Encoding]::GetEncoding(28591) # maps every byte, so other settings stay untouched
    $text = ''
    if (Test-Path -LiteralPath $config) { $text = $encoding.GetString([IO.File]::ReadAllBytes($config)) }
    $text = [regex]::Replace($text, '(?ims)^\[Themes\].*?(?=^\[|\z)', '').TrimEnd()
    if ($text) { $text += "`r`n`r`n" }
    [IO.File]::WriteAllBytes($config, $encoding.GetBytes($text + "[Themes]`r`nTheme=SingStar`r`n"))
}

function Select-Game($games, $shortcutFolder) {
    if ($games.Count -eq 1) { return $games[0] }
    $default = 1
    Write-Host ''
    Write-Host 'Which copy should the desktop shortcut open?'
    for ($i = 0; $i -lt $games.Count; $i++) {
        if ($games[$i] -eq $shortcutFolder) { $default = $i + 1 }
        Write-Host "  $($i + 1)  $($games[$i])"
    }
    do {
        $answer = Read-Host "Number (Enter = $default)"
        $number = if ($answer) { $answer -as [int] } else { $default }
    } until ($number -ge 1 -and $number -le $games.Count)
    $games[$number - 1]
}

foreach ($file in 'SingStar.ini', 'SingStar\SingStar.ini', 'icon\icon.ico') {
    if (-not (Test-Path -LiteralPath (Join-Path $packageRoot $file))) {
        Write-Host 'Files are missing. Extract the whole ZIP first, then run install.bat again.'
        exit 1
    }
}

if ($ProtectedFolders) {
    foreach ($folder in $ProtectedFolders.Split('|')) { Copy-Theme $folder }
    exit 0
}

if (Get-Process ultrastardx -ErrorAction SilentlyContinue) {
    Write-Host 'UltraStar Deluxe is running. Close it, then run install.bat again.'
    exit 1
}

# Opens the existing shortcut, if there is one, so that its game copy is known and stays the default.
$shortcut = $null
$shortcutFolder = $null
try {
    $link = Join-Path ([Environment]::GetFolderPath('Desktop')) 'UltraStar Deluxe.lnk'
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
    if ($shortcut.TargetPath) { $shortcutFolder = Split-Path $shortcut.TargetPath }
} catch {
    Write-Host "The desktop shortcut is not available: $($_.Exception.Message)"
}

$games = @(Find-Game $shortcutFolder)
if (-not $games) {
    Write-Host 'UltraStar Deluxe was not found automatically.'
    $folder = (Read-Host 'Paste the folder that contains ultrastardx.exe').Trim(' "').TrimEnd('\')
    if (-not $folder -or -not (Test-Game $folder)) {
        Write-Host 'ultrastardx.exe was not found in that folder.'
        exit 1
    }
    $games = @($folder)
}

# Depending on its version and write access, the game reads themes and config.ini from its own
# folder or from AppData. Both get the theme, so it does not matter which one is used.
$failed = $false
$protected = @()
foreach ($folder in $games + $appData | Sort-Object -Unique) {
    try {
        Copy-Theme $folder
        Select-Theme $folder
        Write-Host "Installed: $folder"
    } catch {
        if ($folder -ne $appData -and $_.Exception.GetBaseException() -is [UnauthorizedAccessException]) {
            $protected += $folder
        } else {
            $failed = $true
            Write-Host "Failed:    $folder"
            Write-Host "           $($_.Exception.Message)"
        }
    }
}

# The game cannot write to a protected folder either, so it uses the config.ini in AppData.
if ($protected) {
    Write-Host 'Windows now asks for permission to copy the theme into the game folder.'
    try {
        Copy-ThemeAsAdmin $protected
        $protected | ForEach-Object { Write-Host "Installed: $_" }
    } catch {
        $protected | ForEach-Object { Write-Host "Skipped:   $_" }
        Write-Host '           UltraStar Deluxe 2026.10 and newer also reads the theme from AppData. If SingStar is'
        Write-Host '           missing in the game, run install.bat again and allow the change.'
    }
}

if ($failed) { exit 1 }

if ($shortcut) {
    try {
        $game = Select-Game $games $shortcutFolder
        $shortcut.TargetPath = Join-Path $game 'ultrastardx.exe'
        $shortcut.WorkingDirectory = $game
        $shortcut.IconLocation = (Join-Path $appData 'themes\SingStar\icon.ico') + ',0'
        $shortcut.Save()
        Write-Host ''
        Write-Host 'Done. Start the game with the UltraStar Deluxe shortcut on your desktop.'
        exit 0
    } catch {
        Write-Host "The desktop shortcut could not be created: $($_.Exception.Message)"
    }
}
Write-Host ''
Write-Host 'Done. Start the game as usual.'
