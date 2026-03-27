@echo off
setlocal

set TARGET=%~1
if "%TARGET%"=="" set TARGET=192.168.101.11:5555

set APK=%LOCALAPPDATA%\HatiCart-build\app\outputs\flutter-apk\app-debug.apk

adb connect %TARGET%
if errorlevel 1 exit /b 1

adb -s %TARGET% install -r "%APK%"
if errorlevel 1 exit /b 1

adb -s %TARGET% shell am start -n com.haticart.hati_cart/com.haticart.hati_cart.MainActivity
if errorlevel 1 exit /b 1

echo.
echo HatiCart launched on %TARGET%
