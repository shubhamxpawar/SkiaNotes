<div align="center">
  <img src="assets/branding/skianotes.svg" alt="SkiaNotes logo" width="96">
  <h1>SkiaNotes</h1>
  <p><strong>Local-first notes for the desktop.</strong></p>
  <p>Organize nested pages, write in blocks, and keep your workspace on your own computer.</p>
  <p>
    <img src="https://img.shields.io/badge/platform-Windows%20%7C%20macOS%20%7C%20Linux-333?style=flat-square" alt="Platforms: Windows, macOS, and Linux">
    <a href="https://github.com/shubhamxpawar/SkiaNotes/releases/tag/pre-release"><img src="https://img.shields.io/badge/version-0.1.0-c2b6eb?style=flat-square" alt="Version 0.1.0 prerelease"></a>
    <a href="LICENSE"><img src="https://img.shields.io/github/license/shubhamxpawar/SkiaNotes?style=flat-square&amp;color=333" alt="License: MIT"></a>
    <a href="https://x.com/shubhamxpawar"><img src="https://img.shields.io/badge/X-%40shubhamxpawar-333?style=flat-square&amp;logo=x&amp;logoColor=white" alt="Shubham Pawar on X (Twitter)"></a>
  </p>
  <p>
    <a href="https://skianotes.vercel.app">Site</a> ·
    <a href="#installation">Installation</a> ·
    <a href="#features">Features</a> ·
    <a href="#screenshots">Screenshots</a> ·
    <a href="#building-from-source">Build from source</a> ·
    <a href="https://github.com/shubhamxpawar/SkiaNotes/issues">Issues</a>
  </p>
  <p>
    <img src="site.png" alt="SkiaNotes website showing the desktop editor and download links" width="100%">
  </p>
</div>

## Why SkiaNotes

SkiaNotes is a desktop notebook for people who want to structure their notes as pages and blocks and keep the workspace accessible offline. Flutter draws the interface and SQLite stores the pages, blocks, and preferences on the same machine.

| | SkiaNotes |
| --- | --- |
| First launch | Open a local workspace without an account |
| While you write | Changes autosave to a local SQLite database |
| Move text between apps | Paste or copy a page as Markdown |
| Desktop targets | Linux x86-64, Windows x64, and macOS for Apple silicon and Intel |
| App runtime | Flutter desktop and SQLite |

## Table of contents

- [Why SkiaNotes](#why-skianotes)
- [Features](#features)
- [Screenshots](#screenshots)
- [Installation](#installation)
- [Usage](#usage)
- [Building from source](#building-from-source)
- [Notes](#notes)
- [License](#license)
- [Acknowledgements](#acknowledgements)

<!-- Add to the table of contents when the chart is enabled:
- [Star History](#star-history)
-->

## Features

**Pages and navigation**

- Create pages and child pages, rename titles inline, collapse the library, and reopen your last selected page.
- Move pages between parents and reorder siblings. The document toolbar shows the current page, its parent where applicable, and a relative edit time.
- Assign a page symbol from searchable grids of 156 emoji and 84 icons.

**Block editor**

- Write paragraphs, headings, bulleted and numbered lists, to-dos, quotes, dividers, and tables. The slash picker lists available block types.
- Split a block with Enter, nest and unnest list items, drag blocks by their four-dot handles, and use undo and redo. Bullets cycle through filled circles, hollow circles, and squares at deeper levels.
- Change a block's type or color, duplicate it, delete it, or move it to another page with its children. Copy a block link and use **Open block link** to return to the same block after a move.
- Edit table cells with row and column controls. Paste or copy a page as Markdown with headings, nested lists, tasks, quotes, dividers, and pipe tables.

**Appearance and recovery**

- Use a dark editor with per-page sans-serif, serif, or monospace text, plus **Small text** and **Full width** settings.
- Move the pointer to reveal the toolbar and hovered block handle. The controls fade when you type or after five seconds of pointer inactivity.
- Autosave writes after a short pause and checkpoints during continuous typing. Failed writes keep the draft available for retry or copying.

## Screenshots

Screenshot slots are reserved for captures of the desktop editor, slash picker, and page appearance controls.

<!-- Workspace screenshot template.
<p align="center">
  <img src="assets/readme/workspace.png" alt="SkiaNotes showing a document alongside its nested page library" width="100%">
</p>
-->

<!-- Feature gallery template.
<table>
  <tr>
    <td><img src="assets/readme/slash-menu.png" alt="Searchable block commands in the SkiaNotes editor" width="100%"></td>
    <td><img src="assets/readme/appearance.png" alt="Per-page font, text size, and width settings in SkiaNotes" width="100%"></td>
  </tr>
  <tr>
    <td><img src="assets/readme/icon-picker.png" alt="SkiaNotes page symbol picker with emoji and icon tabs" width="100%"></td>
    <td><img src="assets/readme/nested-lists.png" alt="Nested bullet styles and an editable table in SkiaNotes" width="100%"></td>
  </tr>
</table>
-->

## Installation

> [!WARNING]
> **SkiaNotes 0.1.0 is an unstable prerelease.** Try it with test notes and back up any existing workspace before upgrading.

Download from the [GitHub prerelease](https://github.com/shubhamxpawar/SkiaNotes/releases/tag/pre-release). The [install and usage guide](INSTALL.md) covers setup, verifying downloads, writing your first note, and backing up your workspace.

| Platform | Package |
| --- | --- |
| Windows x64 | Portable ZIP |
| Linux x86-64 | AppImage |
| macOS | DMG for Apple silicon or Intel |

## Usage

| To | Do this |
| --- | --- |
| Create and name a page | Click **New page** and type over **Untitled**. Enter takes you to the editor. |
| Rename a page or change its icon | Click the title to rename it or the symbol beside the title to open the picker. |
| Insert or format a block | Press **Enter** for a new block. Type `/` for block choices, `---` for a divider, `[]` for a to-do, or `\|` for a quote. |
| Nest a list item | Press **Tab** to indent and **Shift+Tab** to outdent. **Shift+Tab** on a top-level item turns it into a paragraph. |
| Move or change a block | Hover to reveal its grip and drag to reorder. Click the grip or press **Alt+Enter** for more actions. **Alt+Up/Down** reorders sibling blocks. |
| Import or copy Markdown | Open **Page actions** and choose **Paste Markdown** or **Copy as Markdown**. |
| Open a copied block link | Copy a block link to your clipboard, then choose **Page actions → Open block link**. |
| Change a page's layout | Open **Page actions → Appearance and layout**. |
| Toggle the library | Use the Library button or **Ctrl+Backslash**. |

## Building from source

The prerelease was built with Flutter 3.50.2 and Dart 3.14.2. Install Flutter and the desktop prerequisites for your host platform.

```sh
git clone https://github.com/shubhamxpawar/SkiaNotes.git
cd SkiaNotes
flutter pub get
```

<details open>
<summary><b>Linux</b></summary>

Follow the [Flutter setup guide for Linux](https://docs.flutter.dev/platform-integration/linux/setup) for the C++ toolchain, CMake, Ninja, pkg-config, and GTK development headers.

```sh
flutter run -d linux
flutter build linux --debug
./build/linux/x64/debug/bundle/skianotes
```

The last command is for an x86-64 debug bundle. Keep the complete bundle together if you move it.

</details>

<details>
<summary><b>Windows</b></summary>

Follow the [Flutter setup guide for Windows](https://docs.flutter.dev/platform-integration/windows/setup) to install the desktop C++ toolchain.

```powershell
flutter run -d windows
flutter build windows
```

Look for `SkiaNotes.exe` in the Windows runner output under `build/windows/`.

</details>

<details>
<summary><b>macOS</b></summary>

Follow the [Flutter setup guide for macOS](https://docs.flutter.dev/platform-integration/macos/setup) to install Xcode and configure the desktop toolchain.

```sh
flutter run -d macos
flutter build macos
```

Look for `SkiaNotes.app` under `build/macos/Build/Products/`.

</details>

### Code map

| Directory | Responsibility |
| --- | --- |
| `lib/core/` | Dart page and block models, editing operations, and Markdown conversion |
| `lib/data/` | SQLite storage, migrations, and workspace database selection |
| `lib/ui/` | Flutter workspace, library, editor, appearance, and page symbols |
| `test/` and `integration_test/` | Dart and widget tests, plus the Linux runner smoke test |

### Checks

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter test integration_test -d linux
```

## Notes

- **Data and privacy.** The app keeps `notes.db` in the operating system's application-support directory. Page content stays on the device. The app has no sign-in, telemetry, or cloud sync. Existing workspaces and previously copied block links remain readable after the SkiaNotes rename.
- **Markdown.** The editor converts supported structures into native blocks and retains editable source for constructs such as fenced code. Markdown clipboard exchange is useful for portability. It does not carry all SQLite metadata, including page appearance and stable IDs.
- **In development.** Workspace search, page links and backlinks, in-app backup and restore, trash, expandable toggle blocks, and a graph are planned.
- **Website assets.** Use [the SkiaNotes SVG](assets/branding/skianotes.svg) as the vector logo and [the PNG](assets/branding/skianotes.png) for a raster version. The app palette uses charcoal `#252424`, editor black `#1B1A1A`, and lavender `#C2B6EB`.

## License

SkiaNotes is available under the [MIT License](LICENSE). Third-party components retain their respective licenses. See [third-party notices](packaging/THIRD_PARTY_NOTICES.md).

## Acknowledgements

- [Flutter](https://flutter.dev/), [Dart](https://dart.dev/), and [SQLite](https://sqlite.org/) power the desktop editor and local storage.
- [Material Icons](https://fonts.google.com/icons) provides the app's UI icon set.
- [ytm-rs](https://github.com/grapedjuice/ytm-rs) inspired the layout of this README.

<!-- Star History template.
## Star History

[![SkiaNotes star history](https://api.star-history.com/svg?repos=shubhamxpawar/SkiaNotes&type=Date)](https://www.star-history.com/#shubhamxpawar/SkiaNotes&Date)
-->
