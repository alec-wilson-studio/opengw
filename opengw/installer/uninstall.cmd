@echo off
rem opengw uninstall (Apps & features runs this): removes the Start menu entry, the Apps & features entry and the
rem installed files. Keeps the user's settings, saves and converted cache in %APPDATA%\opengw (delete that folder by
rem hand to remove them too). Never touches the user's game install.
setlocal
set "DEST=%LOCALAPPDATA%\Programs\opengw"
set "LNK=%APPDATA%\Microsoft\Windows\Start Menu\Programs\opengw.lnk"
set "KEY=HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\opengw"
if exist "%DEST%\shortcut.js" cscript //nologo "%DEST%\shortcut.js" delete "%LNK%"
if exist "%LNK%" del /q "%LNK%"
reg delete "%KEY%" /f >nul 2>nul
del /q "%DEST%\opengw.exe" "%DEST%\shortcut.js" 2>nul
echo opengw removed. Your settings and saves stay in %APPDATA%\opengw.
rem Last: this script itself, then the folder if nothing else is in it.
(goto) 2>nul & del /q "%~f0" 2>nul & rd "%DEST%" 2>nul
