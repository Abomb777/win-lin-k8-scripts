@echo off
setlocal enabledelayedexpansion



for /f "usebackq tokens=1,* delims==" %%A in (`type ".env"`) do (
    set "key=%%A"
    set "val=%%B"

    if not "!key!"=="" if not "!key:~0,1!"=="#" (
        set "!key!=!val!"
    )
)

echo API_KEY=!API_KEY!


REM get first pod that starts with "uforundeck"
for /f "tokens=1" %%i in ('kubectl get pods -n default --no-headers ^| findstr uforundeck') do (
    set "firstpod=%%i"
    goto :gotpod
)

echo No pod found
exit /b

:gotpod
REM get JSON containing token
for /f "delims=" %%i in ('kubectl exec -n default !firstpod! -- curl -s -H "Metadata-Flavor: Google" http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token') do (
    set "json=%%i"
)

REM extract access_token
for /f "tokens=2 delims=:," %%a in ("!json!") do (
    set "token=%%~a"
)

REM remove quotes
set "token=!token:"=!"
rem echo Token: !token!

REM ----------------------------
REM argument handling (replaces switch)
REM %1 is the first argument passed to the script
REM ----------------------------
if "%1"=="list" goto :list
if "%1"=="add" goto :add
if "%1"=="del" goto :del
if "%1"=="run" goto :run
if "%1"=="get" goto :get
if "%1"=="repo" goto :repolist

REM default case
echo info
goto :eof

:list
REM call triggers API once and process output
for /f "tokens=*" %%i in ('curl --silent --location "https://cloudbuild.googleapis.com/v1/projects/%PROJECTID%/locations/%ZONE%/triggers" --header "Content-Type: application/json" --header "Authorization: Bearer !token!"') do (
    set "line=%%i"
    REM check if line contains "name"
    echo !line! | findstr /C:"\"name\"" >nul
    if !errorlevel! == 0 (
        REM extract the value after colon
        for /f "tokens=2 delims=:" %%a in ("!line!") do (
            set "name=%%~a"
            REM remove quotes and spaces
            set "name=!name: =!"
            set "name=!name:"=!"
            echo Trigger Name: !name!
        )
    )
)

goto :eof

:get
if "%~2"=="" (
  echo Usage: kd.bat get ^<triggerId^>
  goto :eof
)
curl --silent --location "https://cloudbuild.googleapis.com/v1/projects/%PROJECTID%/locations/%ZONE%/triggers/%~2" --header "Content-Type: application/json" --header "Authorization: Bearer !token!"
goto :eof


:del
echo "DELETE %2"
goto :eof

:run
if "%~2"=="" (
  echo Usage: kd.bat run ^<triggerId^> [branchName]
  goto :eof
)
set "TRIGGERID=%~2"
set "BRANCHNAME=%~3"
if "%BRANCHNAME%"=="" (
  set payload={"projectId":"%PROJECTID%","triggerId":"%TRIGGERID%"}
) else (
  set payload={"projectId":"%PROJECTID%","triggerId":"%TRIGGERID%","source":{"branchName":"%BRANCHNAME%"}}
)
curl --silent --location --request POST "https://cloudbuild.googleapis.com/v1/projects/%PROJECTID%/locations/%ZONE%/triggers/%TRIGGERID%:run" --header "Content-Type: application/json" --header "Authorization: Bearer !token!" --data "%payload%"
goto :eof

:repolist
curl "https://cloudbuild.googleapis.com/v2/projects/%PROJECTID%/locations/%ZONE%/connections" ^
  --header "Authorization: Bearer !token!"

curl "https://cloudbuild.googleapis.com/v2/projects/%PROJECTID%/locations/%ZONE%/connections/ufo-rundeck/repositories" ^
  --header "Authorization: Bearer !token!"
goto :eof

:add
if "%~2"=="" (
  echo Usage: kd.bat add ^<githubrepo^> ^<branchName^> ^<filename^>
  goto :eof
)

set "GITHUBREPO=%~2"
for %%i in ("%GITHUBREPO%") do set "REPONAME=%%~ni"
if "%REPONAME%"=="" (
  echo Could not parse REPONAME from: "%GITHUBREPO%"
  goto :eof
)

if "%~3"=="" (set "BRANCHNAME=main") else (set "BRANCHNAME=%~3")
if "%~4"=="" (set "FILENAME=manifests/cloudbuild.yaml") else (set "FILENAME=%~4")

set "DESCRIPTION=%REPONAME%"
set "TRIGGERNAME=%REPONAME%"

set "SERVICEACCOUNT=projects/%PROJECTID%/serviceAccounts/%SERVICEACC%"


REM link repository source from github via 2nd gen (no gcloud)
REM Args extension for kd.bat add:
REM   %~5 = remoteUri override (optional)
REM   %~6 = connectionId override (optional)
set "CONNECTIONID="
if not "%~6"=="" (
  set "CONNECTIONID=%~6"
) else (
  for /f "delims=" %%L in ('
    curl --silent --location "https://cloudbuild.googleapis.com/v2/projects/%PROJECTID%/locations/%ZONE%/connections" --header "Authorization: Bearer !token!" ^| findstr /i "connections/"
  ') do (
    set "LINE=%%L"
    REM extract text after "connections/" then trim to before comma
    set "TMP=!LINE:*connections/=!"
    set "TMP=!TMP:"=!"
    for /f "tokens=1 delims=," %%A in ("!TMP!") do set "EXTRACTED=%%A"
    if not "!EXTRACTED!"=="" (
      echo %%L | findstr /i "Seocean" >nul && (set "CONNECTIONID=!EXTRACTED!" & goto :conn_done)
      echo %%L | findstr /i "rundeck" >nul && if not defined CONNECTIONID set "CONNECTIONID=!EXTRACTED!"
      if not defined CONNECTIONID set "CONNECTIONID=!EXTRACTED!"
    )
  )
)

:conn_done
if "%CONNECTIONID%"=="" (
  echo "Error! cannot get CONNECTIONID"
  goto :eof
)



REM link repository source from github via 2nd gen (2nd-gen repos)
set "CONNECTIONNAME=projects/%PROJECTID%/locations/%ZONE%/connections/%CONNECTIONID%"
set "REPOSITORYNAME=projects/%PROJECTID%/locations/%ZONE%/connections/%CONNECTIONID%/repositories/%REPONAME%"
REM Create repository resource inside the connection (async operation)

echo "GITHUBREPO:%GITHUBREPO%"
echo "REPONAME:%REPONAME%"
echo "BRANCHNAME:%BRANCHNAME%"
echo "FILENAME:%FILENAME%"
echo "DESCRIPTION:%DESCRIPTION%"
echo "TRIGGERNAME:%TRIGGERNAME%"
echo "SERVICEACCOUNT:%SERVICEACCOUNT%"
echo "CONNECTIONID:%CONNECTIONID%"
echo "CONNECTIONNAME:%CONNECTIONNAME%"
echo "REPOSITORYNAME:%REPOSITORYNAME%"
echo "CHECKURL:https://cloudbuild.googleapis.com/v2/%REPOSITORYNAME%"
echo "token:%token%"


set "NEEDCREATE=1"
for /f "delims=" %%h in ('
  curl --silent --output NUL --write-out "%%{http_code}" --header "Authorization: Bearer !token!"
    "https://cloudbuild.googleapis.com/v2/%REPOSITORYNAME%"
') do set "HTTP=%%h"

if "!HTTP!"=="200" set "NEEDCREATE=0"
if "!NEEDCREATE!"=="1" (
echo "create repo"
exit 1
goto :eof
curl --silent --location --request POST "https://cloudbuild.googleapis.com/v2/%CONNECTIONNAME%/repositories?repositoryId=%REPONAME%" --header "Content-Type: application/json" --header "Authorization: Bearer !token!" --data "{^"remoteUri^":^"%GITHUBREPO%^"}"

)
exit 1
goto :eof


REM Wait briefly for repository to become available (best-effort)
set "REPOREADY=0"
for /L %%n in (1,1,10) do (
  for /f "delims=" %%h in ('curl --silent --output NUL --write-out "%%{http_code}" --header "Authorization: Bearer !token!" "https://cloudbuild.googleapis.com/v2/%REPOSITORYNAME%"') do set "HTTP=%%h"
  if "!HTTP!"=="200" set "REPOREADY=1"
  if "!REPOREADY!"=="1" goto :repo_ready
  timeout /t 2 /nobreak >NUL
)
:repo_ready
if "!REPOREADY!"=="0" echo Warning: repository may not be ready yet.





REM Convert branch "main" -> "^main$" for Cloud Build trigger regex
set "BRANCHREGEX=^^%BRANCHNAME%$"
set "payload={^"name^":^"%TRIGGERNAME%^",^"filename^":^"%FILENAME%^",^"description^":^"%DESCRIPTION%^",^"substitutions^":{^"_CLUSTER_NAME^":^"%CLUSTER_NAME%^"},^"tags^":[^"ufo^",^"%TRIGGERNAME%^",^"rundeck^"],^"serviceAccount^":^"%SERVICEACCOUNT%^",^"repositoryEventConfig^":{^"repository^":^"projects/%PROJECTID%/locations/%ZONE%/connections/Seocean-repo/repositories/%REPONAME%^",^"repositoryType^":^"GITHUB^",^"push^":{^"branch^":^"%BRANCHREGEX%^"}}}"
curl --silent --location --request POST "https://cloudbuild.googleapis.com/v1/projects/%PROJECTID%/locations/%ZONE%/triggers" --header "Content-Type: application/json" --header "Authorization: Bearer !token!" --data "%payload%"
goto :eof

:eof
echo "done"