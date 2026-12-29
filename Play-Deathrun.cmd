@echo off
cd /d "%~dp0"
python -B check.py
if errorlevel 1 (
    echo Local server unavailable. Start Start-Deathrun.cmd first.
    pause
    exit /b 1
)
start "" "steam://run/4000//-novid -condebug +connect 127.0.0.4:27016/"
