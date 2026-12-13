# Builds AyuGram for Windows x64 the same way docs/building-win.md describes,
# but with automatic Visual Studio detection so it also works on CI runners.
#
# Usage (from anywhere):
#   powershell -ExecutionPolicy Bypass -File scripts/ci/build-windows.ps1
#
# Optional parameters:
#   -ApiId / -ApiHash  Telegram API credentials compiled into the app.
#   -Configuration     CMake configuration to build (Release by default).
#   -SkipPrepare       Reuse the existing Libraries/ThirdParty folders.
#   -PrepareOnly       Only download/build Libraries/ThirdParty, do not configure.

param(
    [string]$ApiId = "2040",
    [string]$ApiHash = "b18441a1ff607e10a989891a5462e627",
    [string]$Configuration = "Release",
    [switch]$SkipPrepare,
    [switch]$PrepareOnly
)

$ErrorActionPreference = "Stop"

$root = (Get-Item $PSCommandPath).Directory.Parent.Parent.FullName
Push-Location $root

function Fail([string]$Message) {
    Write-Host "[error] $Message" -ForegroundColor Red
    Pop-Location
    exit 1
}

function Run-InEnv([string]$EnvBat, [string]$Command, [string]$Label) {
    Write-Host "[..] $Label"
    cmd /d /c "call `"$EnvBat`" >nul 2>&1 && $Command"
    if ($LASTEXITCODE -ne 0) {
        Fail "$Label failed with exit code $LASTEXITCODE"
    }
    Write-Host "[ok] $Label"
}

# Same as Run-InEnv but returns the exit code instead of failing, so the build
# can be retried with a different level of parallelism. Output is sent straight
# to the host so it does not end up in the returned value.
function Invoke-InEnv([string]$EnvBat, [string]$Command) {
    cmd /d /c "call `"$EnvBat`" >nul 2>&1 && $Command" | Out-Host
    $code = $LASTEXITCODE
    return $code
}

try {
    if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
        Fail "Python is not available in PATH."
    }

    # 1. Bring the vendored submodules to the AyuGram state.
    & python scripts\apply-ayu-submodule-patches.py
    if ($LASTEXITCODE -ne 0) {
        Fail "Applying AyuGram submodule patches failed."
    }

    # 2. Locate Visual Studio.
    $vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
    if (-not (Test-Path $vswhere)) {
        Fail "vswhere.exe not found; install Visual Studio with C++ build tools."
    }
    $vsPath = (& $vswhere -latest -products * `
        -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 `
        -property installationPath) | Select-Object -First 1
    if (-not $vsPath) {
        Fail "No Visual Studio installation with C++ tools found."
    }
    $vcvars = Join-Path $vsPath "VC\Auxiliary\Build\vcvars64.bat"
    if (-not (Test-Path $vcvars)) {
        Fail "vcvars64.bat not found at $vcvars"
    }

    # AyuGram targets Windows 7 and therefore prefers the v144.4 (14.44)
    # toolset when the installed Visual Studio provides it.
    $toolset1444 = Get-ChildItem (Join-Path $vsPath "VC\Tools\MSVC") `
        -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like "14.44*" } |
        Select-Object -First 1
    $vcvarsArgs = if ($toolset1444) { "-vcvars_ver=14.44" } else { "" }
    Write-Host "[..] Visual Studio: $vsPath (toolset: $(if ($toolset1444) { '14.44' } else { 'default' }))"

    # gyp (used by prepare.py for some dependencies) needs to know which
    # Visual Studio it should generate projects for.
    $env:GYP_MSVS_OVERRIDE_PATH = $vsPath + "\"
    $gypVersion = if ($vsPath -match "2022") { "2022" } else { "2026" }
    $env:GYP_MSVS_VERSION = $gypVersion

    $envBat = Join-Path $env:TEMP "ayugram-vcvars64.cmd"
    @(
        "@echo off",
        "call `"$vcvars`" $vcvarsArgs",
        "if errorlevel 1 exit /b 1",
        "set CL_MPCount=1",
        "set _CL_=/MP1"
    ) | Set-Content -Path $envBat -Encoding ASCII

    # prepare.py builds some libraries (libvpx, etc.) through nmake/msbuild
    # makefiles that pass _CL_ straight to cl.exe; /MP1 there is treated as a
    # source file named "MP1" and breaks the build. Keep the /MP workaround
    # for the main CMake build only.
    $baseEnvBat = Join-Path $env:TEMP "ayugram-vcvars64-base.cmd"
    @(
        "@echo off",
        "call `"$vcvars`" $vcvarsArgs",
        "if errorlevel 1 exit /b 1"
    ) | Set-Content -Path $baseEnvBat -Encoding ASCII

    # 3. Download / build third-party libraries (Qt, FFmpeg, etc.).
    if (-not $SkipPrepare) {
        Run-InEnv $baseEnvBat `
            "`"$root\Telegram\build\prepare\win.bat`" silent" `
            "Preparing third-party libraries"
    } else {
        Write-Host "[skip] Third-party library preparation"
    }

    if ($PrepareOnly) {
        Write-Host "[ok] Third-party libraries are ready"
        return
    }

    # 4. Configure CMake.
    $configureArgs = "x64 -D TDESKTOP_API_ID=$ApiId -D TDESKTOP_API_HASH=$ApiHash"
    Run-InEnv $envBat `
        "cd /d `"$root\Telegram`" && configure.bat $configureArgs" `
        "Configuring CMake"

    # 5. Build.
    # Keep the number of concurrent compiler processes low enough to avoid
    # C1060/C1076/C3859 heap exhaustion on CI runners (mainwidget.cpp and
    # apiwrap.cpp are the largest translation units and failed when compiled
    # together). Project-level parallelism is capped at two and CL's own /MP
    # fan-out is forced to one process via _CL_, so at most two compilers share
    # the runner's memory. /MP is controlled by MSBuild, not by the vcxproj, so
    # the same flags are passed explicitly as properties to be safe.
    $jobs = [Math]::Max(1, [Math]::Min(2, [Environment]::ProcessorCount))
    $buildCommand = "cmake --build `"$root\out`" --config $Configuration --target Telegram --parallel $jobs"
    Write-Host "[..] Building $Configuration with $jobs parallel job(s)"
    $buildExit = Invoke-InEnv $envBat $buildCommand
    if ($buildExit -ne 0) {
        # A C1060 kills only the translation units that were compiling, so the
        # object files produced so far are kept. Retrying serially recompiles
        # just the failures and the link, which costs minutes instead of hours.
        Write-Host "::warning::Parallel build failed with exit code $buildExit; retrying with a single serial compiler"
        $serialCommand = "cmake --build `"$root\out`" --config $Configuration --target Telegram --parallel 1 -- -p:MultiProcessorCompilation=false -p:CL_MPCount=1"
        $buildExit = Invoke-InEnv $envBat $serialCommand
    }
    if ($buildExit -ne 0) {
        Fail "Building $Configuration failed with exit code $buildExit"
    }
    Write-Host "[ok] Built $Configuration"

    $exe = Join-Path $root "out\$Configuration\AyuGram.exe"
    if (-not (Test-Path $exe)) {
        Fail "Build finished but $exe was not produced."
    }
    Write-Host "[ok] Built $exe"
}
finally {
    Pop-Location
}
