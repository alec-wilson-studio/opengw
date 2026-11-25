@echo off
rem opengw setup for Windows: per-user, no admin rights. Uses only what Windows ships (cmd, reg, Windows Script Host).
rem Installs opengw.exe to %LOCALAPPDATA%\Programs\opengw, adds a Start menu entry and an entry in Apps & features
rem (uninstall.cmd). Ships no game data: the first start finds the user's own game install (or asks for the folder).
rem Run from the unpacked folder that holds opengw.exe, install.cmd, uninstall.cmd and shortcut.js.
setlocal
set "SRC=%~dp0"
set "DEST=%LOCALAPPDATA%\Programs\opengw"
set "LNK=%APPDATA%\Microsoft\Windows\Start Menu\Programs\opengw.lnk"
set "KEY=HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\opengw"
if not exist "%SRC%opengw.exe" (
	echo opengw.exe is not next to install.cmd.
	exit /b 1
)
if not exist "%DEST%" mkdir "%DEST%"
for %%f in (opengw.exe uninstall.cmd shortcut.js) do (
	copy /y "%SRC%%%f" "%DEST%\%%f" >nul || (echo could not copy %%f & exit /b 1)
)
cscript //nologo "%DEST%\shortcut.js" create "%LNK%" "%DEST%\opengw.exe" "%DEST%" || (echo could not add the Start menu entry & exit /b 1)
reg add "%KEY%" /v DisplayName /d "opengw" /f >nul
reg add "%KEY%" /v UninstallString /d "\"%DEST%\uninstall.cmd\"" /f >nul
reg add "%KEY%" /v InstallLocation /d "%DEST%" /f >nul
reg add "%KEY%" /v DisplayIcon /d "%DEST%\opengw.exe" /f >nul
reg add "%KEY%" /v Publisher /d "opengw" /f >nul
reg add "%KEY%" /v NoModify /t REG_DWORD /d 1 /f >nul
reg add "%KEY%" /v NoRepair /t REG_DWORD /d 1 /f >nul
echo opengw is installed. Start it from the Start menu.
exit /b 0
