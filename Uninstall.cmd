@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install.ps1" -Uninstall -PromptForGameDir %*
set "result=%errorlevel%"
echo.
pause
exit /b %result%
