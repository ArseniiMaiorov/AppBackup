@echo off
setlocal
cd /d "%~dp0"

set "IMAGES_ARCHIVE=images\agrosignal-offline-images.tar.gz"
set "IMAGES_PART_PATTERN=images\agrosignal-offline-images.tar.gz.*"
set "MERGED_IMAGES_ARCHIVE=%TEMP%\agrosignal-offline-images.tmp.tar.gz"

docker --version >nul 2>&1
if errorlevel 1 (
  echo Docker was not found. Install Docker Desktop and try again.
  goto :fail
)

docker info >nul 2>&1
if errorlevel 1 (
  echo Docker Desktop is not running. Start Docker Desktop and try again.
  goto :fail
)

docker compose version >nul 2>&1
if errorlevel 1 (
  echo Docker Compose was not found. Install Docker Desktop and try again.
  goto :fail
)

call :ensure_images_loaded
if errorlevel 1 goto :fail

echo Starting TerraINFO...
echo.
docker compose up -d --wait --remove-orphans
if errorlevel 1 goto :startup_failed

echo.
echo TerraINFO is ready.
echo Frontend: http://localhost:8080
echo API:      http://localhost:8000
echo Stop:     stop-windows.bat
echo.
echo The app keeps running in Docker after this window is closed.
start "" "http://localhost:8080"
echo.
pause
exit /b 0

:ensure_images_loaded
if exist "%IMAGES_ARCHIVE%" (
  echo Loading bundled Docker images from %IMAGES_ARCHIVE% ...
  docker load -i "%IMAGES_ARCHIVE%"
  if errorlevel 1 exit /b 1
  exit /b 0
)

dir /b "%IMAGES_PART_PATTERN%" >nul 2>&1
if not errorlevel 1 goto :load_split_images

set "MISSING="
docker image inspect "postgis/postgis:16-3.4" >nul 2>&1 || set "MISSING=1"
docker image inspect "redis:7-alpine" >nul 2>&1 || set "MISSING=1"
docker image inspect "agrosignal-backend:portable" >nul 2>&1 || set "MISSING=1"
docker image inspect "agrosignal-frontend:portable" >nul 2>&1 || set "MISSING=1"

if not defined MISSING (
  echo All required images are already loaded.
  exit /b 0
)

echo Image archive was not found: %IMAGES_ARCHIVE%
echo Split image archive was not found: %IMAGES_PART_PATTERN%
exit /b 1

:load_split_images
echo Merging split image archive into %MERGED_IMAGES_ARCHIVE% ...
if exist "%MERGED_IMAGES_ARCHIVE%" del /f /q "%MERGED_IMAGES_ARCHIVE%"
powershell -NoProfile -Command "$parts = Get-ChildItem -Path 'images' -Filter 'agrosignal-offline-images.tar.gz.*' | Sort-Object Name; $out = [System.IO.File]::Create('%MERGED_IMAGES_ARCHIVE%'); foreach ($part in $parts) { $in = [System.IO.File]::OpenRead($part.FullName); $in.CopyTo($out); $in.Dispose() }; $out.Dispose()"
if errorlevel 1 exit /b 1

echo Loading offline Docker images from split archive ...
docker load -i "%MERGED_IMAGES_ARCHIVE%"
set "LOAD_EXIT=%ERRORLEVEL%"
if exist "%MERGED_IMAGES_ARCHIVE%" del /f /q "%MERGED_IMAGES_ARCHIVE%"
if not "%LOAD_EXIT%"=="0" exit /b %LOAD_EXIT%
exit /b 0

:startup_failed
echo.
echo TerraINFO failed to start.
echo Current container status:
docker compose ps
echo.
echo Recent postgres logs:
docker compose logs --tail=40 postgres
echo.
echo Recent redis logs:
docker compose logs --tail=40 redis
echo.
echo Recent backend logs:
docker compose logs --tail=60 backend-api
goto :fail

:fail
echo.
pause
exit /b 1
