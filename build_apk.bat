@echo off
echo =========================================
echo Starting APK Build Process... (Flutter build apk)
echo =========================================
echo.

cd /d "%~dp0"

echo [1/3] Running flutter clean...
call flutter clean
if %ERRORLEVEL% NEQ 0 goto error

echo.
echo [2/3] Running flutter pub get...
call flutter pub get
if %ERRORLEVEL% NEQ 0 goto error

echo.
echo [3/3] Building release APK... (This may take a while)
call flutter build apk --release
if %ERRORLEVEL% NEQ 0 goto error

echo.
echo =========================================
echo Build Success! Extracting APK file...
echo =========================================

if not exist "releases" mkdir "releases"
copy /Y "build\app\outputs\flutter-apk\app-release.apk" "releases\app-release.apk" > nul

echo.
echo [DONE] APK file has been saved to:
echo %~dp0releases\app-release.apk
echo.
pause
exit /b 0

:error
echo.
echo =========================================
echo [ERROR] Build process failed. Please check the error logs above.
echo =========================================
pause
exit /b 1
