@echo off
cd /d "%~dp0"
python -c "import sys; sys.exit(sys.version_info < (3,10))" >nul 2>&1
if errorlevel 1 (
 echo Python 3.10+ is required. Install Python and enable Add Python to PATH.
 pause
 exit /b 1
)
python -B -X utf8 deploy.py %*
if errorlevel 1 (
 echo Installation failed. See the message above.
 pause
 exit /b 1
)
echo Start Start-Deathrun.cmd to play.
