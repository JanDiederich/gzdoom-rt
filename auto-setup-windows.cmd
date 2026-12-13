@echo off
goto aftercopyright

**
** auto-setup-windows.cmd
** Automatic (easy) setup and build script for Windows
**
** Note that this script assumes you have both 'git' and 'cmake' installed properly and in your PATH!
** This script also assumes you have installed a build system that cmake can automatically detect.
** Such as Visual Studio Community. Requires appropriate SDK installed too!
** Without these items, this script will FAIL! So make sure you have your build environment properly
** set up in order for this script to succeed.
**
** The purpose of this script is to get someone easily going with a full working compile of GZDoom.
** This allows anyone to make simple changes or tweaks to the engine as they see fit and easily
** compile their own copy without having to follow complex instructions to get it working.
** Every build environment is different, and every computer system is different - this should work
** in most typical systems under Windows but it may fail under certain types of systems or conditions.
** Not guaranteed to work and your mileage will vary.
**
**---------------------------------------------------------------------------
** Copyright 2023 Rachael Alexanderson and the GZDoom team
** All rights reserved.
**
** Redistribution and use in source and binary forms, with or without
** modification, are permitted provided that the following conditions
** are met:
**
** 1. Redistributions of source code must retain the above copyright
**    notice, this list of conditions and the following disclaimer.
** 2. Redistributions in binary form must reproduce the above copyright
**    notice, this list of conditions and the following disclaimer in the
**    documentation and/or other materials provided with the distribution.
** 3. The name of the author may not be used to endorse or promote products
**    derived from this software without specific prior written permission.
**
** THIS SOFTWARE IS PROVIDED BY THE AUTHOR ``AS IS'' AND ANY EXPRESS OR
** IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES
** OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED.
** IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY DIRECT, INDIRECT,
** INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT
** NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
** DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
** THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
** (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF
** THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
**---------------------------------------------------------------------------
**

:aftercopyright


setlocal

set "AUTO_RTGL_SDK="
if not defined RTGL1_SDK_PATH (
	set "RTGL1_SDK_PATH=%~dp0build\rtgl-sdk"
	set "AUTO_RTGL_SDK=1"
)

if not exist "%~dp0build" mkdir "%~dp0build"
if not exist "%RTGL1_SDK_PATH%\Include\RTGL1\RTGL1.h" if defined AUTO_RTGL_SDK (
	git clone --depth 1 https://github.com/vs-shirokii/RTGL.git "%RTGL1_SDK_PATH%"
	if errorlevel 1 exit /b 1
)
if exist "%RTGL1_SDK_PATH%\.git" (
	set "RTGL_SAFE_DIR=%RTGL1_SDK_PATH%"
	set "RTGL_SAFE_DIR=%RTGL_SAFE_DIR:\=/%"
	git -c safe.directory=%RTGL_SAFE_DIR% -C "%RTGL1_SDK_PATH%" pull --ff-only
	if errorlevel 1 exit /b 1
)
if not exist "%RTGL1_SDK_PATH%\Include\RTGL1\RTGL1.h" (
	echo ERROR: RTGL1_SDK_PATH does not contain Include\RTGL1\RTGL1.h:
	echo        %RTGL1_SDK_PATH%
	exit /b 1
)
findstr /C:"RgInterface" "%RTGL1_SDK_PATH%\Include\RTGL1\RTGL1.h" >nul
if errorlevel 1 (
	echo ERROR: The configured RTGL1 SDK is incompatible with this GZDoom revision.
	echo        %RTGL1_SDK_PATH%\Include\RTGL1\RTGL1.h does not declare RgInterface.
	exit /b 1
)

git -C "%~dp0." submodule sync --recursive
if errorlevel 1 exit /b 1
git -C "%~dp0." submodule update --init --recursive
if errorlevel 1 exit /b 1

rem -- Always operate within the build folder
pushd "%~dp0build"

set "VCPKG_SAFE_DIR=%CD%\vcpkg"
set "VCPKG_SAFE_DIR=%VCPKG_SAFE_DIR:\=/%"
set "ZMUSIC_SAFE_DIR=%CD%\zmusic"
set "ZMUSIC_SAFE_DIR=%ZMUSIC_SAFE_DIR:\=/%"

if not exist vcpkg git clone https://github.com/microsoft/vcpkg
if errorlevel 1 goto failed
if exist vcpkg\.git git -c safe.directory=%VCPKG_SAFE_DIR% -C vcpkg pull --ff-only
if errorlevel 1 goto failed

if not exist zmusic git clone https://github.com/zdoom/zmusic
if errorlevel 1 goto failed
if exist zmusic\.git git -c safe.directory=%ZMUSIC_SAFE_DIR% -C zmusic pull --ff-only
if errorlevel 1 goto failed

if not exist "zmusic\build" mkdir "zmusic\build"
if not exist "vcpkg_installed" mkdir "vcpkg_installed"

rem -- ZMusic pins an older YASM baseline port; use the updated port checked out above.
if not exist "vcpkg-overlays\yasm" mkdir "vcpkg-overlays\yasm"
xcopy /E /I /Y "vcpkg\ports\yasm\*" "vcpkg-overlays\yasm" >nul
if errorlevel 1 goto failed

cmake -A x64 -S ./zmusic -B ./zmusic/build ^
	-DCMAKE_TOOLCHAIN_FILE=../vcpkg/scripts/buildsystems/vcpkg.cmake ^
	-DVCPKG_OVERLAY_PORTS=%CD%/vcpkg-overlays ^
	-DVCPKG_LIBSNDFILE=1 ^
	-DVCPKG_INSTALLED_DIR=%CD%/vcpkg_installed
if errorlevel 1 goto failed

cmake --build ./zmusic/build --config Release -- -maxcpucount -verbosity:minimal
if errorlevel 1 goto failed

cmake -A x64 -S .. -B . ^
	-DCMAKE_TOOLCHAIN_FILE=./vcpkg/scripts/buildsystems/vcpkg.cmake ^
	-DVCPKG_OVERLAY_PORTS=%CD%/vcpkg-overlays ^
	-DZMUSIC_INCLUDE_DIR=./zmusic/include ^
	-DZMUSIC_LIBRARIES=./zmusic/build/source/Release/zmusic.lib ^
	-DVCPKG_INSTALLED_DIR=%CD%/vcpkg_installed ^
	-DHAVE_RT=ON
if errorlevel 1 goto failed

cmake --build . --config RelWithDebInfo -- -maxcpucount -verbosity:minimal
if errorlevel 1 goto failed

rem -- If successful, show the build
if exist RelWithDebInfo\gzdoom.exe explorer.exe RelWithDebInfo
popd
exit /b 0

:failed
popd
exit /b 1

