@echo off
rem PC-Tools - Erststart. Danach die Verknuepfung auf dem Desktop bzw. im Startmenue verwenden.
rem Windows 7/8/8.1 (Version 6.x): automatisch PC-Tools Classic starten
ver | findstr /r /c:"Version 6\." >nul && ( start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0PCToolsClassic.ps1" & goto :eof )
if exist "%SystemRoot%\System32\conhost.exe" (
  start "" "%SystemRoot%\System32\conhost.exe" --headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0PCPflege.ps1"
) else (
  start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0PCPflege.ps1"
)
