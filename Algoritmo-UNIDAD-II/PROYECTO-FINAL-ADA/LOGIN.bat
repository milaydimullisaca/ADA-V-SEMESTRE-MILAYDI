@echo off
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File configurar_login.ps1 || goto fin
call flutter pub add firebase_core firebase_auth || goto fin
call flutter run
:fin
pause
