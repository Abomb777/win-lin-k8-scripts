@echo off
REM Persist this script's directory as WIN_LIN_K8_FILES (user environment).
REM Does not create folders; uses the directory that contains installer.bat.

set "WIN_LIN_K8_FILES=%~dp0"

echo Going to add the following to your user environment:
echo   %WIN_LIN_K8_FILES%
echo.
choice /C YN /M "Is this OK"
if errorlevel 2 (
  echo Cancelled.
  exit /b 0
)

setx WIN_LIN_K8_FILES "%WIN_LIN_K8_FILES%" >nul
if errorlevel 1 (
  echo Failed to update user environment. Try running as Administrator for machine-wide install.
  exit /b 1
)

echo.
echo Saved to your user environment. Open a new Command Prompt or terminal for other apps to see it.
echo This window already has WIN_LIN_K8_FILES set for the rest of this session.
echo.
echo To test, run: echo %WIN_LIN_K8_FILES%
echo.
echo To remove, run: setx WIN_LIN_K8_FILES "" /m
