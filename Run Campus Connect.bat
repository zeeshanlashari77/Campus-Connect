
@echo off
title Campus Connect

cd /d "%~dp0"

echo =================================
echo       CAMPUS CONNECT
echo =================================
echo.

echo Getting dependencies...
flutter pub get

if errorlevel 1 (
    echo Flutter dependency error!
    pause
    exit /b 1
)

echo.
echo Starting Campus Connect in Chrome...
echo.

flutter run -d chrome --web-port 8080

pause
