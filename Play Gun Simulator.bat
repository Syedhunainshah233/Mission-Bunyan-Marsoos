@echo off
cd /d "%~dp0"
set "GODOT=%~dp0..\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=%~dp0Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot_v4.7.2-stable_win64.exe was not found.
  echo Put this folder next to the Godot exe, or copy the Godot exe into this folder.
  pause
  exit /b
)
echo Preparing guns and sounds (first start takes a while, later starts are quick)...
"%GODOT%" --headless --path "%~dp0." --import
start "" "%GODOT%" --path "%~dp0."
