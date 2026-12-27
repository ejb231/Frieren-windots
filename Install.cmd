@echo off
rem Opens the installer window. Run it again to repair or remove.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup\install.ps1"
if errorlevel 1 pause
