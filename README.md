# EFI Mounter

<p align="center">
  <img src="Resources/AppIcon-1024.png" alt="EFI Mounter icon" width="160">
</p>

A lightweight macOS menu bar app to mount and unmount EFI partitions with a single click.
Built for Hackintosh/OpenCore users, but useful on any Mac.

## Features
- **Automatic discovery** of every EFI partition on internal and external disks (via `diskutil list -plist`).
- **One-click Mount / Unmount.** Mounting asks for your password through the standard macOS authentication dialog. Unmounting is tried without privileges first, so it usually needs no password.
- **Boot EFI detection:** the EFI that OpenCore booted from (NVRAM `boot-path` variable) gets a **BOOT** badge, and the OpenCore version is shown.
- **Live updates** through DiskArbitration: the list refreshes when you plug in a disk, or mount and unmount from Terminal or Disk Utility.
- Options for **Open in Finder after mounting**, **Launch at login** and **Unmount all**. The context menu adds **Force unmount** and **Copy identifier**.
- **Multilingual interface:** English, Italian, Spanish, French, German and Portuguese. The app follows the macOS language by default, and the user can pick another one from the **Language** menu at any time. The change applies instantly, including in the password dialog.
- The menu bar icon changes when at least one EFI partition is mounted.

## Requirements
- macOS 13 Ventura or later.
- Xcode or Command Line Tools with Swift 5.9 or later. To install the tools, run `xcode-select --install`.

## Build and install
```bash
git clone https://github.com/akom1976/EFIMounter.git
cd EFIMounter
bash build.sh            # creates build/EFI Mounter.app
open "build/EFI Mounter.app"
```

To install the app, run `bash build.sh --install`. This quits any running instance, replaces `/Applications/EFI Mounter.app` and launches the new copy.

## Using EFI Mounter

1. Click the drive icon in the menu bar and check the disk name and partition identifier.
2. Click **Mount** and approve the macOS prompt. Keep the disk connected until the operation finishes.
3. When you finish editing files, close any apps using the volume and click **Unmount**.

**Unmount all** processes mounted EFI partitions one at a time. Cancelling authentication stops the remaining operations. Earlier errors stay visible.

## Troubleshooting

| Symptom | What to do |
| --- | --- |
| A partition is missing or a read times out | Wait for the disk to become available, then click the refresh arrow. Other readable partitions can still appear. |
| EFI verification fails | Refresh and select the partition again. The app needs a valid GPT partition UUID to mount or unmount it. |
| The BOOT badge is missing | The badge requires a matching GPT UUID in OpenCore’s NVRAM boot path. Its absence alone does not indicate a disk error. |
| A volume is busy | Close open files and Terminal sessions using that volume, then retry. Force unmount can interrupt writes and cause data loss. |

## Testing

Run `swift test` for fixture-based discovery, identity checks and subprocess tests.
Use `EFI_READ_ONLY_SCAN=1 swift test` to include local disk discovery. Neither mode mounts or unmounts volumes.

## Project structure
```
Package.swift                 Swift Package manifest (macOS 13+)
build.sh                      Builds the binary and assembles the signed .app bundle
Resources/
  Info.plist                  Bundle metadata (menu bar only app: LSUIElement)
  AppIcon.icns                App icon
  AppIcon-1024.png            App icon, 1024 px source
Sources/EFIMounter/
  EFIMounterApp.swift         App entry point (MenuBarExtra)
  ContentView.swift           Menu bar popover UI
  EFIStore.swift              Observable state and user actions
  DiskService.swift           diskutil / nvram calls, mount and unmount logic
  DiskWatcher.swift           DiskArbitration callbacks for live refresh
  EFIPartition.swift          Partition model
  Localization.swift          Language picker and translated strings
Tests/EFIMounterTests/
  DiskTests.swift             Automated tests and optional read-only scan
```

## Adding a language
All strings live in `Sources/EFIMounter/Localization.swift`:
1. Add a case to `AppLanguage` (ISO 639-1 code, e.g. `case ja`) and its native name in `displayName`.
2. Add a translation for that language to every entry in `translations`. A missing string falls back to English.
3. Add the code to `CFBundleLocalizations` in `Resources/Info.plist`.

## How it works
- Privileged commands run through `osascript … with administrator privileges`. The disk identifier is always validated against `^disk[0-9]+s[0-9]+\z` before use, so no arbitrary text can reach the shell command.
- Before mounting or unmounting, the app checks that the current partition is still an EFI with the selected GPT UUID. A missing UUID blocks the operation. Keep the disk connected during authentication because macOS can reuse disk identifiers after the check.
- Each disk metadata query has a five-second timeout. If a parent disk query fails, its identifier replaces the model name. If a partition query fails, the app skips that partition and displays a warning. Refresh to retry.
- The app is not sandboxed, because it must be able to launch `diskutil` and `nvram`.
- The build is ad-hoc signed and meant for personal use. Distribution would need a Developer ID signature and notarization.

## Roadmap
- A privileged helper (`SMAppService.daemon`) so the password is requested once at install time instead of at every mount. This requires a Developer ID signed app.

## License
Released under the [MIT License](LICENSE).
