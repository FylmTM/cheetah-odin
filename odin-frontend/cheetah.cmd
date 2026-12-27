@echo off
rem The cheetah command, built from its sources the first time. Put this folder on the PATH, or call it by its path.
if not exist "%~dp0.build\cheetah.exe" (
	if not exist "%~dp0.build" mkdir "%~dp0.build"
	pushd "%~dp0"
	odin build cli -out:.build\cheetah.exe -debug -collection:cheetah=cheetah -ignore-unknown-attributes -resource:native/utf8.res || (popd & exit /b 1)
	popd
)
"%~dp0.build\cheetah.exe" %*
