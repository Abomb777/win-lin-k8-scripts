@echo off
setlocal

if "%~1"=="" (
    echo Usage: klogsx.bat ^<label-selector-value^>
    echo Example: klogsx.bat analyzer-testings
    exit /b 1
)

set "LABEL=%~1"

kubectl logs -f ^
  -l app=%LABEL% ^
  --all-containers ^
  --prefix ^
  --since=5s ^
  --max-log-requests=10

endlocal