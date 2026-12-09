# Build instructions for Windows 64-bit

- [Prepare folder](#prepare-folder)
- [Install third party software](#install-third-party-software)
- [Initialize terminal](#initialize-terminal)
- [Clone source code and prepare libraries](#clone-source-code-and-prepare-libraries)
- [Build the project](#build-the-project)
- [Troubleshooting](#troubleshooting)
- [Building the Telegram Desktop 7.4.x update](#building-the-telegram-desktop-74x-update)

## Prepare folder

The build is done in **Visual Studio 2026** with **10.0.26100.0** SDK version.

Make sure you have these components installed with Visual Studio:

- MSVC v143 - VS 2022 C++ x64/x86 build tools (v14.44-17.14)
- C++ MFC v14.44 (x86 & x64)
- C++ ATL v14.44 (x86 & x64)
- Windows 11 SDK (10.0.26100.0)

Choose an empty folder for the future build, for example **D:\\TBuild**. It will be named ***BuildPath*** in the rest of this document. Create two folders there, ***BuildPath*\\ThirdParty** and ***BuildPath*\\Libraries**.

## Install third party software

* Download **Python 3.10** installer from [https://www.python.org/downloads/](https://www.python.org/downloads/) and install it with adding to PATH.
* Download **Git** installer from [https://git-scm.com/download/win](https://git-scm.com/download/win) and install it.

## Initialize terminal

Before preparing libraries and running build commands, initialize the Visual Studio environment for your target architecture.
The default modern toolset from Visual Studio 2026 (`v145`) does not support Windows 7, so for AyuGram Desktop you must use `-vcvars_ver=14.44` (`v144.4`, based on `v143` with Windows 7 support).

For Visual Studio installation:

    %comspec% /k "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat" -vcvars_ver=14.44

For Visual Studio Build Tools installation:

    %comspec% /k "C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools\VC\Auxiliary\Build\vcvars64.bat" -vcvars_ver=14.44

Run both `Clone source code and prepare libraries` and `Build the project` sections in the terminal initialized with one of the commands above.

## Clone source code and prepare libraries

In the initialized terminal, go to ***BuildPath*** and run

    git clone --recursive https://github.com/AyuGram/AyuGramDesktop.git tdesktop
    tdesktop\Telegram\build\prepare\win.bat

## Build the project

Go to ***BuildPath*\\tdesktop\\Telegram** and run

    configure.bat x64 -D TDESKTOP_API_ID=2040 -D TDESKTOP_API_HASH=b18441a1ff607e10a989891a5462e627

* Open ***BuildPath*\\tdesktop\\out\\Telegram.slnx** in Visual Studio 2026
* Select Telegram project and press Build > Build Telegram (Debug and Release configurations)
* The result AyuGram.exe will be located in **D:\TBuild\tdesktop\out\Debug** (and **Release**)

## Troubleshooting

### Error building libvpx

Downgrade NASM in msys64 to 3.01.

### PDB API call failed

From the `tdesktop` folder, run the following command in PowerShell:

```powershell
@'
diff --git a/options_win.cmake b/options_win.cmake
index dd86342..857d5b3 100644
--- a/options_win.cmake
+++ b/options_win.cmake
@@ -34,2 +34,3 @@ if (MSVC)
         /MP     # Enable multi process build.
+        /FS
         /EHSc   # Catch C++ exceptions only, extern C functions never throw a C++ exception.
diff --git a/variables.cmake b/variables.cmake
index a1e77b7..9f816cb 100644
--- a/variables.cmake
+++ b/variables.cmake
@@ -28,4 +28,4 @@ set(CMAKE_CXX_SCAN_FOR_MODULES OFF CACHE BOOL "")
 set(CMAKE_MSVC_DEBUG_INFORMATION_FORMAT
-    "$<$<CONFIG:Debug>:ProgramDatabase>$<$<NOT:$<CONFIG:Debug>>:Embedded>"
-    CACHE STRING "")
+    "$<$<CONFIG:Debug,RelWithDebInfo>:ProgramDatabase>$<$<CONFIG:Release,MinSizeRel>:Embedded>"
+    CACHE STRING "" FORCE)
 set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>" CACHE STRING "")
'@ | git -C cmake apply -
```

## Building the Telegram Desktop 7.4.x update

The `update/tdesktop-7.4.7` branch rebases AyuGram on top of Telegram
Desktop 7.4.7. Three of AyuGram's forked submodules (`lib_tl`, `codegen` and
`lib_ui`) are tracked at their upstream `desktop-app` commits and the AyuGram
changes are stored as patches in `scripts/ayu-submodule-patches/`. This is
because those forks cannot be moved to the newer upstream commits without
push access to the fork repositories.

Always apply the patches after cloning or updating submodules and before
configuring:

    python scripts\apply-ayu-submodule-patches.py

The script applies every `<name>.patch` to `Telegram/<name>`, is idempotent
and reports `already applied` when nothing is left to do. Without this step
the build fails because `lib_ui` is missing `ayu/ayu_ui_settings.*`, `codegen`
does not know about `ayu_` language keys, and `lib_tl` does not generate the
`is_ayuNoforwards()` / `is_ayuRestricted()` helpers.

A ready-to-use CI build is available in
`.github/workflows/build-windows.yml`; it applies the same patches in its own
step right after checkout. The workflow keeps the expensive third-party
libraries in a cache: it restores `Libraries` and `ThirdParty`, prepares them
in a separate step, saves the cache right away (also when a later compile
fails) and only then builds the application. The same steps can be reproduced
locally with:

    powershell -ExecutionPolicy Bypass -File scripts\ci\build-windows.ps1 -PrepareOnly
    powershell -ExecutionPolicy Bypass -File scripts\ci\build-windows.ps1 -SkipPrepare

The script finds Visual Studio with `vswhere`, prefers the 14.44 toolset
when present, prepares the third-party libraries, configures CMake, and
produces `out\Release\AyuGram.exe`.

### The yanked serde pin

`wallet-engine` pins serde to an exact crates.io version, and Cargo refuses
to resolve a version once crates.io yanks it (serde 1.0.229 was yanked when
1.0.230 shipped), which breaks the `tdesktop_rust` stage. `prepare.py` runs
`Telegram/build/prepare/wallet_engine_serde.py` right after the upstream
`wallet-engine.patch`: the helper turns `=1.0.229` into `1.0.229`, so Cargo
still requires the pinned version or newer but can pick the latest non-yanked
1.0.x. When `wallet-engine` is repinned, the helper keeps working because it
relaxes whatever exact serde pin it finds.

A detailed report about this update (migrated features, API adaptations,
submodule strategy, build and `tdata` safety) is in
`docs/ayugram-7.4.7-update.md`.
