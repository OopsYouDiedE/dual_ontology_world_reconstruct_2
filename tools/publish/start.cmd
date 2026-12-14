@echo off
cd /d "%~dp0"
if not exist node_modules\playwright-core\package.json (
  call npm.cmd ci --ignore-scripts --no-audit --no-fund
  if errorlevel 1 goto failed
)
node run.mjs
if not errorlevel 1 exit /b
:failed
pause
