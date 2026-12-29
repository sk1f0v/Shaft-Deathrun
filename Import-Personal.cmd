@echo off
cd /d "%~dp0"
python music_import.py --personal %*
