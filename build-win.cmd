@echo off
setlocal
set "host=powershell.exe"
where.exe pwsh.exe >nul 2>nul && set "host=pwsh.exe"
"%host%" -NoLogo -NoProfile -File "%~dp0build-win.ps1"
set "status=%errorlevel%"
if not "%status%"=="0" echo Build failed. See the error above.
pause
exit /b %status%
