@echo off
rem The cheetah command, built from its sources the first time. Put this folder on the PATH, or call it by its path.
if exist "%~dp0.build\cheetah.exe" goto run
setlocal
if not exist "%~dp0.build" mkdir "%~dp0.build"
pushd "%~dp0"
set /p flags=<tool\flags.txt
odin build tool/cli -out:.build\cheetah.exe %flags% || (popd & exit /b 1)
popd
endlocal
:run
"%~dp0.build\cheetah.exe" %*
