# SkiaNotes technology stack

SkiaNotes is a local-first desktop notebook. Flutter draws the editor, Dart implements pages and blocks, and SQLite stores the workspace on the device. This inventory covers the tools and dependency versions used for the **0.1.0 unstable prerelease**. [Release downloads](https://github.com/shubhamxpawar/SkiaNotes/releases/tag/pre-release) · [Install and usage guide](INSTALL.md)

[Application](#application) · [Native desktop toolchains](#native-desktop-toolchains) · [Packaging by platform](#packaging-by-platform) · [Build and publication](#build-and-publication) · [Development and verification](#development-and-verification) · [Dependency inventory](#dependency-inventory)

## Application

| Layer | Technology | Role in SkiaNotes |
| --- | --- | --- |
| Language | **Dart 3.14.2** | Page and block models, editor operations, Markdown conversion, and persistence code |
| Desktop framework | **Flutter 3.50.2** | Native window embeddings and the shared UI, including editable text, keyboard shortcuts, focus, layout, and rendering |
| Widgets and theme | **`material_ui` 1.12.0** | Material controls, menus, dialogs, and the dark theme |
| Storage engine | **SQLite** | One local `notes.db` workspace with transactional saves and schema migrations. The Linux prerelease bundles SQLite 3.54.1. |
| Database bindings | **`sqlite3` 3.9.2** | Dart FFI access to SQLite and its bundled native library |
| Workspace location | **`path_provider` 2.1.6** | Finds the operating system’s application-support directory |
| Icons and typography | **Material Icons**, system emoji, system fonts, and the project’s SVG, PNG, and ICO artwork | Page symbols, UI controls, sans-serif/serif/monospace appearance, and launcher branding |

The editor uses Flutter text input and project-owned Dart logic for blocks, Markdown, autosave, and undo. The Dart standard libraries used by the app include `dart:async` for save timers, `dart:convert` for JSON block payloads, `dart:io` for filesystem access, and `dart:math` for local IDs and layout calculations. Flutter’s `dart:ui` API supplies the application exit response.

The core model and Markdown conversion live in [`lib/core/`](lib/core/). SQLite and workspace paths live in [`lib/data/`](lib/data/), and desktop widgets live in [`lib/ui/`](lib/ui/). The installed app opens an offline workspace without an account. [Declared dependencies](pubspec.yaml) · [Third-party notices](packaging/THIRD_PARTY_NOTICES.md)

## Native desktop toolchains

| Platform | Native runner | Build tools and host |
| --- | --- | --- |
| Linux x86-64 | C++ with Flutter’s Linux embedding and **GTK 3** | **Clang**, **CMake**, **Ninja**, **pkg-config** or **pkgconf**, and C++ standard library headers. Local development used **CachyOS**, **Niri** on **Wayland**, and **pacman** for CMake and Ninja. Release builds use **Ubuntu 22.04** with `libgtk-3-dev` and `libstdc++-12-dev`. [Linux runner](linux/) |
| Windows x64 | C++ with the **Win32 API**, **Windows SDK**, and Flutter’s Windows embedding | **Visual Studio’s MSVC toolchain** and **CMake** on the GitHub Actions `windows-2025` runner. [Windows runner](windows/) |
| macOS Apple silicon and Intel | **Swift**, **Cocoa/AppKit**, and **FlutterMacOS** | **Xcode**, `xcodebuild`, and the **macOS SDK** on `macos-15` and `macos-15-intel`. [macOS runner](macos/) |

## Packaging by platform

### Linux · AppImage

**Output** `SkiaNotes-0.1.0-linux-x86_64.AppImage`

1. **`flutter build linux --release`** produces the native executable with its libraries and assets.
2. **Bash** and standard shell utilities stage the bundle in an **AppDir** with an `AppRun` launcher, an icon, a desktop entry, and third-party notices. **`desktop-file-validate`**, from `desktop-file-utils`, checks the desktop entry.
3. **`curl`** fetches **AppImageTool 1.9.1** and the **AppImage Type 2 runtime**. **`sha256sum`** checks both against the pinned digests. AppImageTool uses **`mksquashfs`** to compress the payload as **SquashFS** and attaches the runtime.
4. **FUSE** mounts the AppImage during normal launch. The runtime also supports extract-and-run. **Xvfb** (`xvfb-run` with `xauth`) and **`timeout`** check startup in CI. **Niri** and **Python’s `sqlite3`** were used to verify local launch and a disposable workspace migration.

The AppImage runtime links musl libc, libfuse, squashfuse, libzstd, and zlib. [AppImage packaging script](packaging/package-appimage.sh) · [AppImage runtime license](packaging/AppImage-RUNTIME-LICENSE.txt)

### Windows · Portable ZIP

**Output** `SkiaNotes-0.1.0-windows-x64.zip`

1. **`flutter build windows --release`** produces `SkiaNotes.exe`, `flutter_windows.dll`, `sqlite3.dll`, and the app data directory.
2. **PowerShell’s `Compress-Archive`** packs the complete Release directory and the notices into a portable ZIP.
3. **`Expand-Archive`** unpacks the ZIP for a clean launch. PowerShell’s **`Start-Process`** and **`Stop-Process`** wrap the workspace-creation smoke check. **`unzip`** checks the downloaded archive on Linux.

The executable is unsigned. The Microsoft Visual C++ x64 Redistributable can supply runtime DLLs on machines that need them. [Windows installation](INSTALL.md#windows)

### macOS · Disk images

**Outputs** `SkiaNotes-0.1.0-macos-arm64.dmg` and `SkiaNotes-0.1.0-macos-x86_64.dmg`

1. **`flutter build macos --release`** uses Xcode to produce `SkiaNotes.app`. **`lipo`** checks that the app executable and its Dart app framework contain the target architecture.
2. **`ditto`** stages the full app bundle beside the notices. **`ln -s`** adds the Applications shortcut for drag-to-install.
3. **`hdiutil`** creates a compressed **UDZO** disk image with an **HFS+** filesystem, verifies it, mounts it for the launch check, and detaches it afterward.
4. **`codesign --verify --deep`** checks the mounted bundle’s signature. The executable then starts on the matching runner and creates a workspace in the app’s sandbox.

The two disk images ship without Apple notarization. [macOS installation](INSTALL.md#macos)

## Build and publication

| Tool | What it does |
| --- | --- |
| **Git** | Tracks source and checks out the tagged app and pinned Flutter SDK revision. The SDK also provides the Dart command-line tools and Pub package manager. |
| **Dart Pub** and **pub.dev** | Resolve hosted dependencies. CI runs `flutter pub get --enforce-lockfile` before each build. |
| **GitHub Actions** | Runs the native package and startup jobs on four hosted runners. `actions/checkout` v6 retrieves the sources, and `actions/upload-artifact` v6 saves each build. Both actions are pinned to commits. |
| **Bash**, **PowerShell**, and shell utilities | Run the workflow’s packaging and smoke checks. `sed` reads the app version from `pubspec.yaml` for artifact filenames. |
| **GitHub CLI** (`gh`) and **GitHub Releases** | Dispatch the workflow, retrieve the artifacts, upload packages and release notes, and verify GitHub’s asset metadata. |
| **`sha256sum`**, **`file`**, and Python | Create the published `SHA256SUMS.txt`, identify package formats, and compare GitHub asset hashes and sizes against the local files. |

[Release workflow](.github/workflows/package-prerelease.yml) · [Successful four-platform run](https://github.com/shubhamxpawar/SkiaNotes/actions/runs/47936696269) · [Published checksums](https://github.com/shubhamxpawar/SkiaNotes/releases/download/pre-release/SHA256SUMS.txt)

## Development and verification

| Tool | Role |
| --- | --- |
| **Dart formatter**, **Dart analyzer**, and **`flutter_lints` 6.0.0** | Format source and enforce analysis rules through `dart format` and `flutter analyze`. [Analysis configuration](analysis_options.yaml) |
| **`flutter_test`** (Flutter SDK) | Runs model, repository, and widget checks for editor behavior, storage, and recovery. [Test suite](test/) |
| **`integration_test`** (Flutter SDK) | Runs a native Linux editor flow and verifies that notes survive reopening. [Integration suite](integration_test/) |
| **Flutter CLI**, **Dart CLI**, and **Niri** | Run and build the app locally, test the real desktop window, and build the disposable SQLite proof of concept. |
| **Bash**, **Fish**, **ripgrep** (`rg`), **Python**, **PyYAML**, and **`readelf`** | Support shell work, repository inspection, structured config checks, SQLite fixtures, and Linux binary inspection. |
| **Codex**, **Mem0**, and the **TDD** and **Ponytail** skills | Support implementation, project decision recall, test-first changes, and review. |
| **Chromium**, **Browser MCP**, **DOM Clone**, and **Clone Website** | Support read-only inspection of editor workflows and layout in Notion and Terminus. |

## Dependency inventory

The application and development tables list every direct dependency. The [Pub lockfile](pubspec.lock) records the exact package versions and hashes, including indirect dependencies for the SDK, tests, and platform implementations.

<details>
<summary>Indirect packages resolved for the 0.1.0 prerelease</summary>

| Package | Resolved version |
| --- | --- |
| `args` | `2.7.0` |
| `async` | `2.13.1` |
| `boolean_selector` | `2.1.2` |
| `characters` | `1.4.1` |
| `clock` | `1.1.3` |
| `code_assets` | `2.2.0` |
| `collection` | `1.19.1` |
| `crypto` | `3.0.8` |
| `cupertino_ui` | `1.1.7` |
| `fake_async` | `1.3.3` |
| `ffi` | `2.2.0` |
| `file` | `7.0.1` |
| `flutter_driver` | Flutter SDK |
| `flutter_localizations` | Flutter SDK |
| `fuchsia_remote_debug_protocol` | Flutter SDK |
| `glob` | `2.2.0` |
| `hooks` | `2.2.0` |
| `intl` | `0.20.3` |
| `jni` | `1.2.1` |
| `jni_flutter` | `1.1.0` |
| `jni_util` | `1.0.0` |
| `leak_tracker` | `11.0.2` |
| `leak_tracker_flutter_testing` | `3.0.10` |
| `leak_tracker_testing` | `3.0.2` |
| `lints` | `6.1.0` |
| `listen` | `1.0.1` |
| `logging` | `1.3.0` |
| `matcher` | `0.12.20` |
| `material_color_utilities` | `0.13.0` |
| `meta` | `1.19.0` |
| `native_toolchain_c` | `0.19.6` |
| `objective_c` | `9.6.4` |
| `package_config` | `3.0.0` |
| `path` | `1.9.1` |
| `path_provider_android` | `2.3.1` |
| `path_provider_foundation` | `2.6.0` |
| `path_provider_linux` | `2.2.2` |
| `path_provider_platform_interface` | `2.1.3` |
| `path_provider_windows` | `2.3.0` |
| `platform` | `3.2.0` |
| `plugin_platform_interface` | `2.1.8` |
| `process` | `5.0.6` |
| `pub_semver` | `2.2.1` |
| `record_use` | `1.1.1` |
| `sky_engine` | Flutter SDK |
| `source_span` | `1.10.2` |
| `stack_trace` | `1.12.2` |
| `stream_channel` | `2.1.4` |
| `string_scanner` | `1.4.1` |
| `sync_http` | `0.3.2` |
| `term_glyph` | `1.2.2` |
| `test_api` | `0.7.14` |
| `typed_data` | `1.4.0` |
| `vector_math` | `2.4.4` |
| `vm_service` | `15.4.0` |
| `web` | `1.1.2` |
| `webdriver` | `3.2.0` |
| `xdg_directories` | `1.1.0` |
| `yaml` | `3.1.4` |

</details>
