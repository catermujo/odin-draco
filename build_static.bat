@echo off

setlocal EnableDelayedExpansion

set "VENDOR_WINDOWS_ARCH=%VSCMD_ARG_TGT_ARCH%"
if not defined VENDOR_WINDOWS_ARCH set "VENDOR_WINDOWS_ARCH=%PROCESSOR_ARCHITECTURE%"
if /I "%VENDOR_WINDOWS_ARCH%"=="AMD64" set "VENDOR_WINDOWS_ARCH=x64"
if /I "%VENDOR_WINDOWS_ARCH%"=="ARM64" set "VENDOR_WINDOWS_ARCH=arm64"
if /I "%VENDOR_WINDOWS_ARCH%"=="X86" set "VENDOR_WINDOWS_ARCH=x64"
if /I not "%VENDOR_WINDOWS_ARCH%"=="x64" if /I not "%VENDOR_WINDOWS_ARCH%"=="arm64" (
    echo Unsupported Windows architecture: %VENDOR_WINDOWS_ARCH% 1>&2
    exit /b 1
)

set "BASE=%~dp0"
set "SOURCE_DIR=%BASE%draco"
set "REMOTE=https://github.com/google/draco.git"
set "REVISION=052a31124c75e64dfbf4f9bc0df066e626aeef41"
set "BUILD_DIR=%BASE%build_static_%VENDOR_WINDOWS_ARCH%"
set "OUTPUT_DIR=%BASE%windows_%VENDOR_WINDOWS_ARCH%"

if exist "%SOURCE_DIR%\.git\" goto source_ready
if exist "%SOURCE_DIR%" (
    echo Source path exists but is not a git checkout: %SOURCE_DIR% 1>&2
    exit /b 1
)
git clone --depth 1 --no-tags "%REMOTE%" "%SOURCE_DIR%"
if errorlevel 1 exit /b 1
git -C "%SOURCE_DIR%" checkout --detach %REVISION%
if errorlevel 1 (
    git -C "%SOURCE_DIR%" fetch origin %REVISION%
    if errorlevel 1 exit /b 1
    git -C "%SOURCE_DIR%" checkout --detach FETCH_HEAD
    if errorlevel 1 exit /b 1
)

:source_ready
echo Configuring static Draco C API...
cmake -S "%BASE%." -B "%BUILD_DIR%" -A %VENDOR_WINDOWS_ARCH% -DCMAKE_BUILD_TYPE=Release -DDRACO_C_SHARED=OFF
if errorlevel 1 exit /b 1

echo Building static Draco C API...
cmake --build "%BUILD_DIR%" --target draco_c --config Release --parallel %NUMBER_OF_PROCESSORS%
if errorlevel 1 exit /b 1

if not exist "%OUTPUT_DIR%" mkdir "%OUTPUT_DIR%"
set "DRACO_C_LIB="
set "DRACO_CORE_LIB="
for /r "%BUILD_DIR%" %%F in (draco_c.lib) do if exist "%%F" if not defined DRACO_C_LIB set "DRACO_C_LIB=%%F"
for /r "%BUILD_DIR%" %%F in (draco.lib) do if exist "%%F" if not defined DRACO_CORE_LIB set "DRACO_CORE_LIB=%%F"
if not defined DRACO_C_LIB (
    echo ERROR: static draco_c.lib not found 1>&2
    exit /b 1
)
if not defined DRACO_CORE_LIB (
    echo ERROR: static draco.lib not found 1>&2
    exit /b 1
)

lib.exe /nologo /OUT:"%OUTPUT_DIR%\draco_c_static.lib" "%DRACO_C_LIB%" "%DRACO_CORE_LIB%"
if errorlevel 1 exit /b 1

echo Static Draco build completed successfully!
