@echo off
setlocal
title SingStar Theme Installer
set "SRC=%~dp0"
set "GAME="

if not exist "%SRC%SingStar.ini" goto notextracted
if not exist "%SRC%SingStar\SingStar.ini" goto notextracted
if not exist "%SRC%icon\icon.ico" goto notextracted

rem Default folders of the official installer.
if exist "%ProgramFiles%\UltraStar Deluxe\ultrastardx.exe" set "GAME=%ProgramFiles%\UltraStar Deluxe"
if exist "%ProgramFiles(x86)%\UltraStar Deluxe\ultrastardx.exe" set "GAME=%ProgramFiles(x86)%\UltraStar Deluxe"
if defined GAME goto found

echo UltraStar Deluxe was not found in the default folder.
echo Paste the folder that contains ultrastardx.exe and press Enter.
set /p "GAME=Folder: "
if not defined GAME goto nogame
set "GAME=%GAME:"=%"
if not exist "%GAME%\ultrastardx.exe" goto nogame

:found
rem Installed copies also read themes from AppData, portable copies only from their own folder.
set "THEMES=%GAME%\themes"
if exist "%GAME%\Uninstall.exe" set "THEMES=%APPDATA%\ultrastardx\themes"
if exist "%GAME%\Update.exe" set "THEMES=%APPDATA%\ultrastardx\themes"

robocopy "%SRC%SingStar" "%THEMES%\SingStar" /E /NJH /NJS /NFL /NDL /NP >nul
if errorlevel 8 goto copyfailed
copy /y "%SRC%SingStar.ini" "%THEMES%\SingStar.ini" >nul || goto copyfailed
copy /y "%SRC%icon\icon.ico" "%THEMES%\SingStar\icon.ico" >nul || goto copyfailed

rem Select SingStar in the config.ini the game uses: its own folder if writable, otherwise AppData.
powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $c=Join-Path $env:GAME 'config.ini'; try { [IO.File]::Open($c,'OpenOrCreate','ReadWrite').Close() } catch { $d=Join-Path $env:APPDATA 'ultrastardx'; [void][IO.Directory]::CreateDirectory($d); $c=Join-Path $d 'config.ini' }; $e=[Text.Encoding]::GetEncoding(28591); $t=''; if ([IO.File]::Exists($c)) { $t=$e.GetString([IO.File]::ReadAllBytes($c)) }; $t=[regex]::Replace($t,'(?ims)^\[Themes\].*?(?=^\[|\z)','').TrimEnd(); $n=[Environment]::NewLine; if ($t) { $t+=$n+$n }; [IO.File]::WriteAllBytes($c,$e.GetBytes($t+'[Themes]'+$n+'Theme=SingStar'+$n))"
if errorlevel 1 echo SingStar could not be selected. Choose it in the game under Options - Themes.

powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $w=New-Object -ComObject WScript.Shell; $s=$w.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'UltraStar Deluxe.lnk')); $s.TargetPath=Join-Path $env:GAME 'ultrastardx.exe'; $s.WorkingDirectory=$env:GAME; $s.IconLocation=(Join-Path $env:THEMES 'SingStar\icon.ico')+',0'; $s.Save()"
if errorlevel 1 echo The theme is installed, but the desktop shortcut could not be created.

echo.
echo Done. Start the game with the UltraStar Deluxe shortcut on your desktop.
pause
exit /b 0

:notextracted
echo Files are missing. Extract the whole ZIP first, then run install.bat again.
goto failed

:nogame
echo ultrastardx.exe was not found in that folder.
goto failed

:copyfailed
echo The theme could not be copied to "%THEMES%".

:failed
pause
exit /b 1
