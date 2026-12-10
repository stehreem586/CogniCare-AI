@echo off
rem Double-click to start the emotion service and the app in Chrome.
rem Extra options are passed through, e.g.  run_dev.cmd -Device phone
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_dev.ps1" %*
pause
