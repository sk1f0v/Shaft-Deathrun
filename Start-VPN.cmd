@echo off
setlocal
cd /d "%~dp0"
set "SHAFT_VPN=1"
call Start-Deathrun.cmd
if errorlevel 1 pause
