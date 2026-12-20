@echo off
setlocal
set "GODOT_EXE=C:\Users\xyz\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe"
if exist "%GODOT_EXE%" (
  start "" "%GODOT_EXE%" --path "%~dp0."
) else (
  start "" Godot_v4.8-stable_win64.exe --path "%~dp0."
)
