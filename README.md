<div align="center">
  <img src="assets/branding/skianotes.svg" alt="SkiaNotes logo" width="96">
  <h1>SkiaNotes</h1>
  <p><strong>Local-first notes for the desktop.</strong></p>
  <p>Organize nested pages, write in blocks, and keep your workspace on your own computer.</p>
  <p>
    <a href="#installation">Installation</a> ·
    <a href="#features">Features</a> ·
    <a href="#screenshots">Screenshots</a> ·
    <a href="#building-from-source">Build from source</a> ·
    <a href="https://github.com/shubhamxpawar/SkiaNotes/issues">Issues</a>
  </p>
</div>

<!-- Website link template. Place inside the link row when the website is published.
<a href="https://example.com">Website</a> ·
-->

<!-- Release badge template. Add once packaged builds are published.
<a href="https://github.com/shubhamxpawar/SkiaNotes/releases/latest">
  <img src="https://img.shields.io/github/v/release/shubhamxpawar/SkiaNotes?style=flat-square" alt="Latest SkiaNotes release">
</a>
-->

<!-- Banner template. Upload the image, then remove the surrounding comment.
<p align="center">
  <img src="assets/readme/banner.png" alt="SkiaNotes workspace with a nested page library and dark block editor" width="100%">
</p>
-->

## Why SkiaNotes

SkiaNotes is a desktop notebook for people who want to structure their notes as pages and blocks and keep the workspace accessible offline. Flutter draws the interface and SQLite stores the pages, blocks, and preferences on the same machine.

| | SkiaNotes |
| --- | --- |
| First launch | Open a local workspace without an account |
| While you write | Changes autosave to a local SQLite database |
| Move text between apps | Paste or copy a page as Markdown |
| Desktop targets | Linux verified. Windows and macOS runners included |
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

SkiaNotes is in development. [Build from source](#building-from-source) to try it. Get any future packaged downloads from [GitHub Releases](https://github.com/shubhamxpawar/SkiaNotes/releases).

<details open>
<summary><b>Linux</b></summary>

Linux is the current development and verification target. Launch with `flutter run -d linux`, or keep the compiled executable together with its library and data folders when using the build bundle. The app has been exercised on CachyOS with Niri.

</details>

<details>
<summary><b>Windows</b></summary>

The repository includes a Windows desktop runner and application icon. Build and run it on a Windows host with the Flutter desktop toolchain. A native Windows build and installer remain pending.

</details>

<details>
<summary><b>macOS</b></summary>

The repository includes a macOS desktop runner and app icon set. Build and run it on a Mac with Xcode and the Flutter toolchain. A native macOS build and signed distribution remain pending.

</details>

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

The current toolchain uses Flutter 3.50.1 and Dart 3.14.0. Install Flutter and the desktop prerequisites for your host platform.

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
- **In development.** Workspace search, page links and backlinks, backup and restore, trash, and a graph are planned. Expandable toggle blocks and packaged downloads are also pending.
- **Website assets.** Use [the SkiaNotes SVG](assets/branding/skianotes.svg) as the vector logo and [the PNG](assets/branding/skianotes.png) for a raster version. The app palette uses charcoal `#252424`, editor black `#1B1A1A`, and lavender `#C2B6EB`.

## License

A project license has yet to be selected. Third-party components retain their respective licenses.

## Acknowledgements

- [Flutter](https://flutter.dev/), [Dart](https://dart.dev/), and [SQLite](https://sqlite.org/) power the desktop editor and local storage.
- [Material Icons](https://fonts.google.com/icons) provides the app's UI icon set.
- [ytm-rs](https://github.com/grapedjuice/ytm-rs) inspired the layout of this README.

<!-- Star History template.
## Star History

[![SkiaNotes star history](https://api.star-history.com/svg?repos=shubhamxpawar/SkiaNotes&type=Date)](https://www.star-history.com/#shubhamxpawar/SkiaNotes&Date)
-->
