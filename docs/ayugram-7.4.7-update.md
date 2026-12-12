# AyuGram Desktop 7.2.9 → Telegram Desktop 7.4.7

Status report for the `update/tdesktop-7.4.7` branch.

- Base: AyuGram `dev` (`0f2a31bb42`, upstream 7.2.9 = `fb2e3320`)
- Target: upstream tag `v7.4.7` (`85d55638`)
- Branch head: `370472cc2e` (pushed to the `fork` remote; CI green)
- Checkout used for this work: `C:\AyuGram\work\AyuGramDesktop`
- Original AyuGram is untouched on `ayu-original-dev` / `dev`; a full
  AyuGram-vs-7.2.9 diff backup exists outside the repository as
  `ayu-all-changes.patch`.

## What was done

The update was performed as 14 consecutive `git merge --no-ff --no-commit`
merges, one per upstream minor tag, on top of the AyuGram `dev` branch:

```
v7.3.0  v7.3.1  v7.3.2  v7.3.3  v7.3.4  v7.3.5
v7.4.0  v7.4.1  v7.4.2  v7.4.3  v7.4.4  v7.4.5  v7.4.6  v7.4.7
```

Merging step by step (instead of once) keeps every conflict small and makes
it possible to bisect a bad resolution later. `rerere` was enabled, so
repeated conflict shapes are resolved consistently.

Every conflict was resolved by keeping AyuGram behaviour and adapting it to
the new upstream code; nothing that implements an AyuGram feature was
dropped. Version and branding stay AyuGram:

- `AppVersion = 7004007`, `AppVersionStr = "7.4.7"`
- `AppId`, `AppName`, `AppFile` = `AyuGram` (unchanged)
- `Telegram/CMakeLists.txt` still produces `AyuGram.exe` and
  `docs/building-win.md` still documents the AyuGram build.

## Preserved AyuGram features (verified)

The complete AyuGram tree survived: 147 files under
`Telegram/SourceFiles/ayu/` in both `ayu-original-dev` and the update branch
(0 files added, 0 files deleted), 143 C++/Objective-C sources and headers,
3 `.style` files and the bundled SQLite. The `ayugram_files` list in
`Telegram/CMakeLists.txt` (145 entries) resolves completely, and the
AyuGram style files are still generated through `Telegram/cmake/td_ui.cmake`.

Feature areas checked one by one:

- Ghost Mode (read / online / typing / story toggles, global and per-chat)
- Anti-recall and local message history (`ayu/data`, SQLite + sqlite_orm,
  deleted/edited message storage, "edited" markers, edits history)
- Local Telegram Premium
- Streamer Mode for Windows, macOS and Linux
  (`ayu/features/streamer_mode/platform/*`)
- Message filters (list, editor, per-dialog exclusions, regex filters)
- Font and UI customization, theme selector, avatar corners
- Translator (Telegram / Google / Yandex / native providers)
- Context-menu extensions (copy ID, burn, filters, etc.)
- AyuGram settings UI (`ayu/ui/settings/*`), every section still reachable
- Sync / forward system, message shot, mark box, donate boxes, plugins
- AyuGram localization: all 411 `ayu_*` keys preserved with identical values

Static checks:

- no conflict markers anywhere in the superproject, `codegen` or `lib_ui`
- all `#include "ayu/..."` paths resolve (6 of them through `lib_ui`)
- all `tr::ayu_*` / `tr::lng_*` keys used by AyuGram exist in
  `Telegram/Resources/langs/lang.strings`
- all `st::*` style names used by AyuGram exist in the 7.4.7 style set

## Adaptations required by 7.3/7.4 API changes

| Area | Upstream change | AyuGram adaptation |
| --- | --- | --- |
| Settings | `Settings::Type` is now `std::shared_ptr<AbstractSectionFactory>`; `settings_common_session.cpp`, `HasMenu`, `AyuFiltersId()` removed | AyuGram sections use `Section<...>::Id()`; `AyuMain` is registered through `BuildHelper` with `parentId = MainId()`; filters are reached via `AyuFiltersList::Id()` |
| Profile actions | `DetailsFiller::makeInfo()` returns `BlockPart`, uses `Ui::VerticalBlocks` | AyuGram ID/registration blocks moved into the new `makeInfo()` / `_blocks.layout()` flow |
| Edit peer info | `_blocks->addAbout`, `Ui::VerticalBlocks` API | AyuGram fields added through `_blocks->add(...)` / `addAbout(...)` |
| Voice recording | `VoiceToSend` carries `videoSource` | AyuGram confirmation path sets `.video = _recordingVideo` and `.videoSource = _data.videoSource` |
| Send files | `SendFilesBoxDescriptor` gains fields; `cancelled2` text callback | AyuGram `SendMenu::Details()` + `_sendFilesBox` / cancelled-text logic preserved in scheduled section and shortcut messages |
| Contacts | `ContactsListController`/`SelectableContactRow` moved to `boxes/contacts_box.cpp` | AyuGram mutual-contact icon and toast moved with them (`st::ayuContactsMutualIcon`) |
| GIFs list | new `chooseBeforeLoad` option | kept together with AyuGram `requireConfirmation` |
| Tabbed selector | new story / inline-query / choose-before-load states | merged with AyuGram confirmation behaviour |
| Media overlay | rewritten overlay widget | ghost-mode disable on story close and screenshot-protection lifetime preserved |
| macOS launcher | new clang pragma block | merged with AyuGram `Core::UpdaterDisabled()` branch |
| Experimental settings | new `AddOptionRow`/`toggleOn` helpers | AyuGram `ResolveReferrer`/`OptionReferrer` merged in |
| Intro | `intro_start.cpp` deleted upstream | kept deleted (AyuGram "simplify intro") |
| Currency icons | `Ui::Earn::IconCurrencyColored` → `IconCurrencyTwoTone` | donation box updated |
| TTL icon | `st::menuIconTTLAny` → `st::menuIconTTL` | context-menu burn action updated |
| Lang keys | `lng_chat_link_copy`, `lng_translate_settings_subtitle` removed | replaced with `lng_group_invite_context_copy` and `lng_context_translate` |
| Updater | upstream switched to v2 updater | AyuGram keeps the v1 RSA path and the intentional `false && IsV2UpdateFile(...)` guard (AyuGram commit `672d071abf`); legacy helpers restored |

Upstream private CI workflows (`mac-gate`, `pr-evidence-check`, `private-ci`,
`win7-gate`) were deleted by AyuGram and stay deleted. `AGENTS.md` and
`README.md` remain the AyuGram versions.

## Submodules

All submodules were moved to the v7.4.7 pins. The AyuGram forks that cannot
be advanced without push access are represented as upstream pins plus patch
files:

| Submodule | State |
| --- | --- |
| `Telegram/lib_tl` | upstream `desktop-app` commit `29746d3124` (the v7.4.7 pin) + `scripts/ayu-submodule-patches/lib_tl.patch` — the “ignore restrictions” hook adding `is_ayuNoforwards`/`is_ayuRestricted` while forcing the upstream getters to `false`. The patch reproduces the old AyuGram fork commit `eb38efe144` byte-for-byte. |
| `Telegram/lib_icu` | AyuGram-only submodule (`ayugram::lib_icu` target), unchanged. |
| `Telegram/codegen` | upstream `desktop-app` commit (v7.4.7 pin) + `scripts/ayu-submodule-patches/codegen.patch` |
| `Telegram/lib_ui` | upstream `desktop-app` commit (v7.4.7 pin) + `scripts/ayu-submodule-patches/lib_ui.patch` |
| other 36 submodules | exact v7.4.7 upstream pins (including `Telegram/ThirdParty/widget-sandbox`) |

Because `lib_tl`, `codegen` and `lib_ui` are now upstream repositories, the
AyuGram changes are stored as patch files and applied before configure:

```
python scripts/apply-ayu-submodule-patches.py
```

The script is idempotent (`already applied` is a success). It must run after
`git submodule update --init --recursive` and before `configure.bat`.
`.gitmodules` documents this in a comment.

## Build

No C++ toolchain is installed on the machine where the merge was done, so the
build was not compiled locally. Two ways to build are prepared:

### GitHub Actions

`.github/workflows/build-windows.yml` (`Build Windows x64`):

- runs on `windows-2022` (VS 2022 v143 toolset, MSVC 14.44, Python 3.10)
- checks the sources out into the `tdesktop` subfolder, so the sibling
  `Libraries` and `ThirdParty` folders stay inside the workspace (that is
  what allows caching them at all: `actions/cache` rejects paths with `..`)
- applies the AyuGram submodule patches
- restores `Libraries` and `ThirdParty` with `actions/cache/restore`, then
  prepares them in a separate step (with one retry, because the msys2 package
  mirrors occasionally time out) and saves the cache with
  `actions/cache/save` guarded by `always()`: a successful prepare writes the
  stable key, a failed one writes a run-unique `win64-deps-partial-*` key, so
  the libraries that did build survive both a compile error and a failed
  library stage, while a later successful run can still write the stable key
- builds `out/Release/AyuGram.exe`
- uploads `AyuGram-win64-<sha>` and, when produced,
  `AyuGram-updater-win64-<sha>`
- triggers on pushes to `update/tdesktop-7.4.7`, tags `ayu-*`, or manually
  via *Run workflow*

No repository secrets are required: `actions/checkout` and
`actions/upload-artifact` use the automatic `GITHUB_TOKEN`, and the build
compiles the public AyuGram API credentials (`2040` /
`b18441a1ff607e10a989891a5462e627`) unless optional `TDESKTOP_API_ID` and
`TDESKTOP_API_HASH` secrets override them. If a fork ever makes its
submodules private, add a `SUBMODULES_TOKEN` PAT and pass
`token: ${{ secrets.SUBMODULES_TOKEN }}` to `actions/checkout`.

The branch is pushed to the fork `iladisoa-svg/AyuGramDesktop`, where Actions
are enabled. The first runs were used to shake out toolchain issues:

- run `48280618258` built all 35 third-party libraries, then failed in
  `tdesktop_rust` because crates.io yanked the exact `serde = "=1.0.229"` pin.
  `wallet_engine_serde.py` now relaxes the pin after the upstream patch.
- run `48378793063` rebuilt the libraries (the cache step was silently doing
  nothing, see below) and then failed on two leftovers of the merge: a stale
  `#include <ada.h>` (upstream 7.4.5 replaced `ada` with `QUrl` IDN
  conversion) and `BottomInfo::Data::Flag` values that no longer fit into
  `uint16`. Both are fixed.
- run `48565885969` confirmed why there was no cache: `actions/cache`
  rejects the sibling paths (`../Libraries`) and every save failed. The
  checkout now lives in the `tdesktop` subfolder, so `Libraries` and
  `ThirdParty` are inside the workspace and are cached normally; the prepare
  step also retries once after a transient msys2 mirror timeout.
- run `48568452932` validated that layout and then failed at the last
  library (`wallet-engine`): prepare.py located `wallet_engine_serde.py`
  through `ROOT_DIR`, which is the parent of the checkout, not the checkout
  itself. `REPO_DIR` now points at the repository for such files.
- once the first run saves the cache, later runs only pay for configuring
  and compiling the application itself.

### Locally (Windows)

```bat
git clone --recursive <your-fork> tdesktop
cd tdesktop
python scripts\apply-ayu-submodule-patches.py
powershell -ExecutionPolicy Bypass -File scripts\ci\build-windows.ps1
```

The script finds Visual Studio with `vswhere`, prefers the 14.44 toolset,
prepares the libraries, configures CMake and builds `out\Release\AyuGram.exe`.
The manual steps from `docs/building-win.md` work as well.

## Running next to the installed AyuGram (tdata safety)

1. Back up the existing `tdata` directory (and the old `AyuGram.exe`).
2. Never overwrite the installed executable or its `tdata`.
3. Put the new `AyuGram.exe` into a new empty folder and start it with an
   explicit working directory:

```
AyuGram.exe -workdir C:\AyuGram\data-7.4.7
```

This creates a separate `tdata` there; the installed copy and its sessions
are not touched. To test with a copy of the existing account, copy the
`tdata` folder into that directory while the old client is closed.

`-workdir` is the same switch the portable build uses
(`core/launcher.cpp`, `KeyFormat::OneValue`).

## Updating to the next upstream release (7.4.8+)

```
git checkout update/tdesktop-7.4.7
git fetch upstream --tags
git merge --no-ff --no-commit v7.4.8
# resolve conflicts by keeping AyuGram logic and adapting to the new APIs
git commit
python scripts/apply-ayu-submodule-patches.py   # or regenerate patches
```

If a merged submodule (`lib_tl`, `codegen`, `lib_ui`) moves to a new upstream
base, regenerate the patches against that base:

```
git -C Telegram/lib_tl diff > scripts/ayu-submodule-patches/lib_tl.patch
git -C Telegram/lib_ui diff > scripts/ayu-submodule-patches/lib_ui.patch
git -C Telegram/codegen diff > scripts/ayu-submodule-patches/codegen.patch
```

(do this with the old AyuGram submodule state applied to the new base, then
`git -C Telegram/lib_tl checkout .` etc. before committing the superproject so
the patch stays reproduced by the script).

Then bump `AppVersion`/`AppVersionStr` in `Telegram/SourceFiles/core/version.h`,
push the branch and let the workflow verify the build.

## Compile fixes after the first full CI build (run 48603039322)

The prepare stage produced all 35 libraries and populated the dependency
cache; the first complete Telegram compile then exposed seven real merge
regressions (plus `C1060`/`C1076`/`C3859` memory cascades caused by too many
concurrent `cl.exe` processes). All of them are fixed without dropping any
AyuGram logic:

| File | Problem | Fix |
| --- | --- | --- |
| `history/history_item_text.cpp` | a merge dropped the `TextParts` / `AppendParts` / `PrependText` / `AddImageSlot` / `AppendExtraCopyText(HistorySelectedTextParts&&)` helper block | restored the block from upstream v7.4.7 between `AppendExtraCopyText(TextForMimeData&&)` and the AyuGram `ShownSummaryText` |
| `info/saved/info_saved_music_common.h` | forward declarations of `Ui::VerticalLayout` and `Info::Controller` were lost while keeping AyuGram's `SetupSavedMusic` | declarations restored (the AyuGram `rpl::producer<bool>` version is kept) |
| `window/window_session_controller_link_info.h` | upstream header uses `ChatAdminRights` by value without including its definition, which only worked through the upstream include order | added `base/flags.h` + `data/data_chat_participant_status.h`, making the header self-contained |
| `intro/intro_widget.cpp` | the upstream `intro_start.h` include came back, but AyuGram's “simplify intro” deleted that file | include removed; the AyuGram `EnterPoint::Qr` flow is unchanged |
| `ayu/ui/message_history/history_inner.h/.cpp` | `HistoryView::ElementDelegate` gained the pure virtual `elementGramReadLine()` | AyuGram's `MessageHistory::InnerWidget` overrides it and returns `nullptr`, like upstream's default delegate |
| `history/history_widget.cpp`, `history/view/controls/history_view_compose_controls.cpp` | `_botMenu` is now `std::unique_ptr<BotMenuButton>`; stale `.button` accesses remained | changed to `_botMenu` / `_botMenu->width()` |
| `ayu/utils/telegram_helpers.cpp` | the 7.4 scheme added `botInlineMessageWidget`, so two `match` chains became incomplete | added `MTPDbotInlineMessageWidget` handlers returning an empty `QString` |
| `apiwrap.cpp` | `ApiWrap::forwardMessages` now returns `FullMsgId` in 7.4, while AyuGram's async full/intelligent forward branches still did a bare `return;` | both branches return `{}` (the async AyuGram path has no local message id yet; callers already ignore it) |
| `data/data_types.h`, `history/history_item.cpp` | AyuGram renamed upstream's `MessageFlag::NoForwards` (bit 17) to `AyuNoForwards`, so the two uses that upstream v7.4.7 added in `HistoryItem::applySentMessage` produced `C2838`/`C2065` | the two uses now go through `MessageFlag::AyuNoForwards`, and the upstream name is kept as an alias of the same bit for code merged later |

Build parallelism is now bounded in `scripts/ci/build-windows.ps1`: at most
two project-level jobs, `CL_MPCount=1` and `_CL_=/MP1`, so `cl.exe` no longer
fans out into per-core `/MP` processes. The second full CI compile
(`48779938236`) failed only on the two missing `apiwrap.cpp` returns and on a
`C1060` in `mainwidget.cpp` at `--parallel 3`, which this limit addresses. The
dependency cache key only hashes the prepare scripts, so these source/script
changes still reuse the existing `win64-deps-<hash>` cache.

The third full compile (`48805782997`, job `150055613541`) went through all
2804 sources with **no source errors at all**. It failed at 17:51, roughly
three hours in and only minutes before the link, with exactly two `C1060`
diagnostics:

```
base/match_method.h(22,3): error C1060: compiler is out of heap space
  (compiling source file '../../Telegram/SourceFiles/apiwrap.cpp')
memory(2912,75): error C1060: compiler is out of heap space
  (compiling source file '../../Telegram/SourceFiles/mainwidget.cpp')
```

The two largest translation units simply got scheduled together in the last
`Compiling...` batch and exhausted the runner's commit limit (16 GB RAM, small
default pagefile). The next run (`48841676415`) tried to enlarge the pagefile
with `al-cheb/configure-pagefile-action@v1.2` but the action reported

```
Exception calling "SetPageFileSize" with "3" argument(s):
"The operation completed successfully"
```

while still being marked successful (the step has `continue-on-error`), so the
pagefile stayed at its stock 3 GB on `D:` and the same two `C1060` errors
returned at the very end of the build. That exception is the action's way of
reporting a non-zero `NTSTATUS` from `NtCreatePagingFile` with a zero
`GetLastWin32Error` (its own issue #18); which drive letter works varies by
runner image, and on this image it can also reject a request transiently.

A standalone probe workflow on the `ci/pagefile-probe` branch (2 minutes,
`windows-2022`, the same image) showed that on the current image all three
requests succeed:

| Request | Result |
| --- | --- |
| `C:` 16/24 GB (action v1.5) | `PageFile: 17179869184 / 25769803776` |
| `D:` 16/24 GB (action v1.5) | `PageFile: 17179869184 / 25769803776` |
| `C:` 24/24 GB (action v1.2) | `PageFile: 25769803776 / 25769803776` |

and `TotalVirtualMemorySize` grew from 19.8 GB to 58.7 GB, with
`Win32_PageFileUsage` listing both `D:` (16 GB) and `C:` (24 GB).

The workflow therefore grows the pagefile on **both** drives with action
`v1.5`, logs the resulting `Win32_PageFileUsage`, and keeps the step
`continue-on-error`. As a second line of defence `scripts/ci/build-windows.ps1`
retries a failed build with `--parallel 1` and
`-p:MultiProcessorCompilation=false -p:CL_MPCount=1`: a `C1060` only kills the
translation units that were compiling, so the retry recompiles just those
files and the link, which costs minutes rather than another three hours.
`--parallel 2` stays for the first attempt: a two-job build takes under three
hours, well inside the 350-minute job timeout, while a single-job build would
risk exceeding it.

The fourth full compile (`48875998253`, job `150304744745`) confirmed the
pagefile fix: `C1060` disappeared completely, `apiwrap.cpp` and `mainwidget.cpp`
compiled, and both the parallel build and the serial retry got past them only
to stop on two real source errors:

```
history/history_item.cpp(2891,26): error C2838: 'NoForwards': illegal qualified name in member declaration
history/history_item.cpp(2891,26): error C2065: 'NoForwards': undeclared identifier
history/history_item.cpp(2893,27): error C2838: 'NoForwards': illegal qualified name in member declaration
history/history_item.cpp(2893,27): error C2065: 'NoForwards': undeclared identifier
```

AyuGram renamed upstream's `MessageFlag::NoForwards` to
`MessageFlag::AyuNoForwards` and stores the server `noforwards` bit there (see
`history_item_helpers.cpp` and `ayu/features/forward/ayu_forward.cpp`).
Upstream v7.4.7 added a block to `HistoryItem::applySentMessage` that sets
`MessageFlag::NoForwards` from `data.is_noforwards()`; the merge adapted the
other three upstream uses (`ephemeral_messages.cpp`, `forbidsForward()`,
`isAyuNoForwards()`) but not these two. `NoForwards` is now an alias of the
same bit and the two lines use `AyuNoForwards`, so both names are understood.

The fifth run (`48945227595`, job `150539341392`) compiled the whole project
from the first attempt, without any `C1060`, and reached the final link of
`AyuGram.exe`. It failed only on four Qt 6.12 imports:

```
Qt6Network.lib(qdnslookup_win.cpp.obj) : error LNK2019: unresolved external symbol DnsFree
Qt6Network.lib(qdnslookup_win.cpp.obj) : error LNK2019: unresolved external symbol DnsQuery_W
Qt6Network.lib(qdnslookup_win.cpp.obj) : error LNK2019: unresolved external symbol DnsWriteQuestionToBuffer_W
Qt6Network.lib(qdnslookup_win.cpp.obj) : error LNK2019: unresolved external symbol DnsExtractRecordsFromMessage_W
fatal error LNK1120: 4 unresolved externals
```

Qt 6.12 implements `QDnsLookup` (`qdnslookup_win.cpp`) on top of the native
Windows DNS API. Both upstream v7.4.7 and the `desktop-app/cmake_helpers`
submodule (`58ed1ba`, the same pin as v7.4.7) contain no `dnsapi` reference:
their packaged builds link the `Qt::Network` target, which exports the private
dependency, while a source build lists the Qt `.lib` files directly and loses
it. The source build additionally selects `DESKTOP_APP_WIN7_BASELINE`
(`cmake/external/qt/package.cmake`), which links `ncrypt Secur32 WinHttp
runtimeobject` instead of `WindowsApp`, so nothing else pulls the symbols in.

`Telegram/CMakeLists.txt` now links `dnsapi` next to `delayimp` and adds
`/DELAYLOAD:dnsapi.dll`: `DnsFree` and the message-buffer helpers are Windows
8+ exports, and the delay-load keeps them out of the load-time import table so
baseline builds still start on Windows 7.

## Result

The sixth run (`48958728695`, job `150582717850`, head `370472cc2e`) completed
successfully in 183 minutes: the dependency cache was restored, all 2804
translation units compiled with **0 errors** (21 warnings, all pre-existing:
`nova_vm` lints, `sqlite_orm`'s deprecated `codecvt`, one unused local), the
link succeeded, and the artifact step uploaded the result:

```
Telegram.vcxproj -> tdesktop\out\Release\AyuGram.exe
Artifact AyuGram-win64-370472cc2e... finalized, 91531888 bytes
```

The uploaded `AyuGram.exe` is 280,103,424 bytes with file/product version
`7.4.7.0` and description `AyuGram Desktop`. `dnsapi.dll` is delay-loaded, so
the import table stays compatible with the Windows 7 baseline.

The artifact ZIP contains only `AyuGram.exe`: an official AyuGram release also
ships `Updater.exe`, `TelegramHelpers/TelegramWidgetHelper.exe` and
`modules/x64/d3d/d3dcompiler_47.dll`. Those are produced by an official-target
configure; this CI configure leaves `DESKTOP_APP_SPECIAL_TARGET` empty, so
`DESKTOP_APP_DISABLE_AUTOUPDATE`/`DESKTOP_APP_DISABLE_CRASH_REPORTS` default to
on, the `Updater` target is not created, and the upload step only lists the
exe. `Telegram/CMakeLists.txt` still copies `d3dcompiler_47.dll` into
`out/Release/modules/x64/d3d/`; the upload path is what needs widening.

## Known limitations

- No local compiler: the merge and the API adaptations were verified
  statically (symbols, includes, lang keys, styles) and through the fork CI,
  not by a local build.
- The sixth full compile (`48958728695`) is the first complete build: no
  `C1060`, no source errors, successful link and artifact upload. The earlier
  runs found and fixed stale `<ada.h>`, the `uint16` flag overflow, lost
  copy-text helpers and forward declarations, the deleted `intro_start`
  include, the new `elementGramReadLine` delegate method, the `BotMenuButton`
  ownership change, the new `botInlineMessageWidget` scheme type, the
  `MessageFlag::NoForwards` rename and the missing `dnsapi` link.
- `windows-2022` provides MSVC 14.44 and a recent Windows SDK, matching the
  documented requirements; if GitHub removes 14.44 from the image, switch the
  job to an image with Visual Studio 2026 and keep `-vcvars_ver=14.44`.
