@echo off
cd /d "%~dp0"
if not exist "setup\python\python.exe" (
  echo Put this file in the game's folder, beside its .exe.
  pause
  exit /b 1
)
"setup\python\python.exe" -I make_ios.py
pause
