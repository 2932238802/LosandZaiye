@echo off
setlocal
cd /d "%~dp0"

set "GODOT=D:\SOFT\Godot\Godot_v4.7.2-stable_win64.exe"

if not exist "%GODOT%" (
  echo [ERROR] Godot executable not found:
  echo         %GODOT%
  echo.
  echo Edit this .bat and set GODOT to your Godot 4.7.2 executable path.
  pause
  exit /b 1
)

rem Forward extra arguments, e.g. run_game.bat --headless --quit
if "%~1"=="" goto launch_gui
"%GODOT%" --path "." %*
exit /b %errorlevel%

:launch_gui
start "LosandZaiye" "%GODOT%" --path "."
exit /b 0
