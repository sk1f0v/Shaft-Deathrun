@echo off
cd /d "%~dp0"
set /p MAP=<start-map.txt
if not exist "server\garrysmod\maps\%MAP%.bsp" goto error
if not exist "server\srcds.exe" goto error
if exist server\garrysmod\sv.db python -B backup_shaft.py --daily
cd server
python -B "..\relay.py" "%CD%\srcds.exe" -console -game garrysmod -ip 127.0.0.2 -port 27016 +clientport 27508 +mapcyclefile shaftcycle.txt +sv_hibernate_think 1 -maxplayers 16 -condebug -nocrashdialog -nohltv +sv_lan 1 +servercfgfile shaft.cfg +gamemode deathrun +map %MAP%
exit /b %errorlevel%
:error
echo Missing server or map. Run Repair.cmd
pause
exit /b 1


