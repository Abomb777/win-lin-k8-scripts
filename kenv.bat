@echo off
setlocal enabledelayedexpansion

REM Prints Kubernetes Secret/ConfigMap key-value pairs.
REM Output format per key:
REM   [NS] (Name) key: value

set "NS=%~1"
if /i "%NS%"=="all" set "NS="

REM ---- Secrets ----
if "%NS%"=="" (
  for /f "tokens=1,2" %%A in ('kubectl get secrets -A --no-headers -o custom-columns=NS:.metadata.namespace,NAME:.metadata.name') do (
    call :printSecret "%%A" "%%B"
  )
) else (
  for /f "usebackq tokens=2 delims=/" %%A in (`kubectl get secrets -n "%NS%" -o name`) do (
    call :printSecret "%NS%" "%%A"
  )
)

REM ---- ConfigMaps ----
if "%NS%"=="" (
  for /f "tokens=1,2" %%A in ('kubectl get configmaps -A --no-headers -o custom-columns=NS:.metadata.namespace,NAME:.metadata.name') do (
    call :printConfigMap "%%A" "%%B"
  )
) else (
  for /f "usebackq tokens=2 delims=/" %%A in (`kubectl get configmaps -n "%NS%" -o name`) do (
    call :printConfigMap "%NS%" "%%A"
  )
)

goto :eof

:printSecret
set "sNS=%~1"
set "sNAME=%~2"

REM In-memory via kubectl json + jq.
set "CURKEY="
for /f "delims=" %%X in ('kubectl get secret -n "!sNS!" "!sNAME!" -o json 2^>nul ^| jq -r ".data // {} | to_entries[] | .key, .value"') do (
  if not defined CURKEY (
    set "CURKEY=%%X"
  ) else (
    set "PRINTED=0"
    set "VAL="
    for /f "delims=" %%V in ('echo(%%X ^| base64 -d 2^>nul') do (
      if "!PRINTED!"=="0" (
        set "VAL=%%V"
      ) else (
        set "VAL=!VAL!\n%%V"
      )
      set "PRINTED=1"
    )
    echo([!sNS!] ^(!sNAME!^) !CURKEY!^: !VAL!
    set "CURKEY="
  )
)

goto :eof

:printConfigMap
set "cNS=%~1"
set "cNAME=%~2"

REM In-memory via kubectl json + jq.
set "CURKEY="
for /f "delims=" %%X in ('kubectl get configmap -n "!cNS!" "!cNAME!" -o json 2^>nul ^| jq -r ".data // {} | to_entries[] | .key, (.value|@base64)"') do (
  if not defined CURKEY (
    set "CURKEY=%%X"
  ) else (
    set "PRINTED=0"
    set "VAL="
    for /f "delims=" %%V in ('echo(%%X ^| base64 -d 2^>nul') do (
      if "!PRINTED!"=="0" (
        set "VAL=%%V"
      ) else (
        set "VAL=!VAL!\n%%V"
      )
      set "PRINTED=1"
    )
    echo([!cNS!] ^(!cNAME!^) !CURKEY!^: !VAL!
    set "CURKEY="
  )
)

goto :eof

