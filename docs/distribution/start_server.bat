@echo off
setlocal
cd /d "%~dp0"
if not exist "%APPDATA%\IndustriusNature\persist" mkdir "%APPDATA%\IndustriusNature\persist"
IndustriusNatureServer.exe --headless --server --port 7777 --persist-dir "%APPDATA%\IndustriusNature\persist"
