@echo off
setlocal
rem Only this helper elevates. Never run the game as Administrator.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0offline\Repair-Isolation.ps1"
set "RESULT=%ERRORLEVEL%"
echo.
if not "%RESULT%"=="0" echo Repair did not complete. Read the error above; do not launch yet.
pause
exit /b %RESULT%
