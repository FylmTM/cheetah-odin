@echo off
rem The cheetah command, built from its sources the first time. Put this folder on the PATH, or call it by its path.
if exist "%~dp0.build\cheetah.exe" goto run
setlocal
set found=0, no odin at all
for /f "tokens=3" %%v in ('odin version 2^>nul') do set found=%%v
if "%found:~0,11%" LSS "dev-2026-12" (echo cheetah needs Odin dev-2026-12 or newer on the PATH, and found: %found% 1>&2 & exit /b 1)
endlocal
if not exist "%~dp0.build" mkdir "%~dp0.build"
pushd "%~dp0"
odin build command -out:.build\cheetah.exe -debug -collection:cheetah=cheetah -ignore-unknown-attributes -resource:cheetah/native/utf8.rc || (popd & exit /b 1)
popd
:run
"%~dp0.build\cheetah.exe" %*
