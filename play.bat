@echo off
rem Starts the server on port 5600 (if it is not running) and then the game.
set "GODOT=%USERPROFILE%\bin\godot\Godot_v4.8-stable_win64.exe"
curl -s -f -m 2 http://localhost:5600/health >nul 2>nul
if not errorlevel 1 goto game
start "WHO BROKE YOU server" /d "%~dp0server" cmd /k go run .
set tries=0
:wait
ping -n 2 127.0.0.1 >nul
curl -s -f -m 2 http://localhost:5600/health >nul 2>nul
if not errorlevel 1 goto game
set /a tries+=1
if %tries% lss 60 goto wait
echo The server did not start. Look at the server window for the reason.
pause
exit /b 1
:game
if not exist "%GODOT%" (
  echo Godot was not found at %GODOT%
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0game"
