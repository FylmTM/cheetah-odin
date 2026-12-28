@echo off
rem The `cheetah` command for PowerShell and cmd.exe. The file `cheetah` beside this one is the same for bash.
rem
rem Odin builds it from command\ each time, so it's never older than its sources. Each run has a folder of its own, as
rem several can run at once.
rem
rem %~dp0 is the folder of this file, with a backslash at its end. So it can be called from anywhere.
rem Without delayed expansion a ! in an argument stays one.
setlocal DisableDelayedExpansion
if not exist "%~dp0.out\run" mkdir "%~dp0.out\run" 2>nul
:pick
set "own=%~dp0.out\run\%random%"
rem Only one can make it. The others take another number
mkdir "%own%" 2>nul && goto run
if exist "%own%" goto pick
echo cheetah: %own% can't be made 1>&2
exit /b 1
:run
odin run "%~dp0command" "-out:%own%\cheetah.exe" -o:none "-collection:cheetah=%~dp0packages" -ignore-unknown-attributes ^
	"-resource:%~dp0packages/native/utf8.rc" -- %*
set "code=%errorlevel%"
rmdir /s /q "%own%" 2>nul
exit /b %code%
