@echo off
rem The `cheetah` command for PowerShell and cmd.exe. The file `cheetah` beside this one is the same for bash.
rem
rem It runs .build\cheetah.exe, and builds that from its sources the first time. From then on the program itself
rem notices when its sources have changed, and builds itself again (command\update.odin).
rem
rem %~dp0 is the folder of this file, with a backslash at its end. So it can be called from anywhere.
setlocal
set "root=%~dp0"
set "program=%root%.build\cheetah.exe"
set "needed=dev-2026-12"

if exist "%program%" goto run


rem Another Odin would stop with pages of errors. `odin version` prints: odin version dev-2026-12:0cb00f8
set "found="
for /f "tokens=3" %%v in ('odin version 2^>nul') do set "found=%%v"
if not defined found (
	echo cheetah: Odin isn't on the PATH. It needs %needed% or newer. 1>&2
	exit /b 1
)
rem The first 11 characters, dev-2026-12, compare as text in the order of their dates
if "%found:~0,11%" LSS "%needed%" (
	echo cheetah: Odin %found% is on the PATH. It needs %needed% or newer. 1>&2
	exit /b 1
)

if not exist "%root%.build" mkdir "%root%.build"
rem Odin takes these paths from the current folder
pushd "%root%"
odin build command ^
	-out:.build/cheetah.exe ^
	-o:none ^
	-collection:cheetah=packages ^
	-ignore-unknown-attributes ^
	-resource:packages/native/utf8.rc
set "failed=%errorlevel%"
popd
if not "%failed%"=="0" exit /b %failed%


:run
"%program%" %*
exit /b %errorlevel%
