# Install and use SkiaNotes 0.1.0

> [!WARNING]
> **This is an unstable prerelease.** Use it to try the editor with test notes. If you already use SkiaNotes, quit it and back up your workspace before opening it with this build.

Get the package for your computer from the [0.1.0 prerelease on GitHub](https://github.com/shubhamxpawar/SkiaNotes/releases/tag/pre-release). The packaged app runs without installing Flutter or creating an account.

## Windows

1. On a 64-bit Windows 10 or 11 PC, download `SkiaNotes-0.1.0-windows-x64.zip`.
2. Right-click the ZIP and select **Extract All**. Choose a permanent folder, such as `Documents\SkiaNotes`.
3. Open the extracted folder and double-click `SkiaNotes.exe`. Keep the full folder together so the app can find its DLLs and data files. You can create a shortcut to the executable.

This build is unsigned. If SmartScreen shows **Windows protected your PC**, verify the ZIP's hash. If you trust the verified download, use **More info → Run anyway** when Windows offers that choice. Smart App Control or a managed device policy may block unsigned apps. [Microsoft's SmartScreen guide](https://learn.microsoft.com/windows/apps/package-and-deploy/smartscreen-reputation).

If Windows reports a missing `VCRUNTIME140.dll` or `MSVCP140.dll`, install the [Microsoft Visual C++ Redistributable for x64](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist/) and try again.

## Linux

Use the AppImage on an x86-64 Linux desktop with GTK 3. It is built on Ubuntu 22.04. `uname -m` should print `x86_64`.

1. Download `SkiaNotes-0.1.0-linux-x86_64.AppImage` and keep it in a folder you can write to.
2. Open a terminal in that folder, make the file executable, and run it.

   ```sh
   chmod +x SkiaNotes-0.1.0-linux-x86_64.AppImage
   ./SkiaNotes-0.1.0-linux-x86_64.AppImage
   ```

If the AppImage reports a FUSE error, try the following command. The [AppImage FUSE guide](https://docs.appimage.org/user-guide/troubleshooting/fuse.html) lists setup by distribution.

```sh
./SkiaNotes-0.1.0-linux-x86_64.AppImage --appimage-extract-and-run
```

## macOS

1. On macOS 12 or newer, open **Apple menu → About This Mac**. Download `SkiaNotes-0.1.0-macos-arm64.dmg` if it shows an Apple chip, or `SkiaNotes-0.1.0-macos-x86_64.dmg` if it shows an Intel processor.
2. Open the DMG and drag **SkiaNotes** onto **Applications**. Eject the disk image, then open **SkiaNotes** from Applications.
3. The prerelease is distributed without Apple notarization. If macOS blocks the launch because it cannot verify the developer, check the download's hash. If you trust the verified download, open **System Settings → Privacy & Security** (or **System Preferences → Security & Privacy → General** on macOS 12), then use **Open Anyway** for SkiaNotes. [Apple's guide to opening an app from an unidentified developer](https://support.apple.com/en-us/102445).

## Verify your download

Download `SHA256SUMS.txt` from the same GitHub release. Run the command for your system from the downloads folder and compare the output with the entry for your file. On a Mac with an Intel processor, use the `x86_64` filename in the command.

| Platform | Command |
| --- | --- |
| Windows PowerShell | `Get-FileHash .\SkiaNotes-0.1.0-windows-x64.zip -Algorithm SHA256` |
| Linux | `sha256sum SkiaNotes-0.1.0-linux-x86_64.AppImage` |
| macOS | `shasum -a 256 SkiaNotes-0.1.0-macos-arm64.dmg` |

## Write your first note

1. Click **New page** in the library. Type a title over **Untitled** and press **Enter** to move into the editor.
2. Type your note. Press **Enter** for a new block, or type `/` at the start of an empty block to choose a heading, list, to-do, quote, divider, or table.
3. Pause briefly to let the app autosave. If saving fails, use the recovery options shown before closing the app.
4. Open **Page actions → Copy as Markdown** to copy the current page, or **Paste Markdown** to import text from your clipboard. See the [README shortcuts](README.md#usage) for more.

## Back up your notes

Fully quit SkiaNotes before copying the directory containing `notes.db` to a backup location. Copy the whole directory so any SQLite sidecar files stay with the database.

| Platform | Location for a new workspace |
| --- | --- |
| Windows | `%APPDATA%\SkiaNotes\SkiaNotes` |
| Linux | `${XDG_DATA_HOME:-$HOME/.local/share}/dev.skianotes.skianotes` |
| macOS | `~/Library/Containers/dev.localnotes.localNotes/Data/Library/Application Support/dev.localnotes.localNotes` |

If you previously used a `local_notes` build on Linux or Windows, the workspace may still be in its original application-data directory. Back up the directory that contains your active `notes.db`.

If the app fails to start or save, [open a GitHub issue](https://github.com/shubhamxpawar/SkiaNotes/issues) with your OS version, package filename, and any error message. Leave out private notes and database files.
