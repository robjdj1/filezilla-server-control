# FileZilla Server Monitor

A lightweight, native macOS menu-bar app for Apple Silicon that lets you **start**, **stop**, and **monitor** the FileZilla Server launchd service — without ever opening a terminal.

## Features

- **Start / Stop** the FileZilla Server service with a single click
- **Live status indicator** — polls every 5 seconds (green = running, red = stopped)
- **Menu bar item** — optional; the app can live entirely in the menu bar
- **One-time setup** — you enter your admin password exactly once; never again

## Requirements

- macOS 13.0 (Ventura) or later
- Apple Silicon Mac (arm64)
- Xcode 15 or later (to build from source)
- FileZilla Server installed with its launchd service (`org.filezilla-project.filezilla-server.service`)

## Building

1. Open `FilezillaServerMonitor.xcodeproj` in Xcode.
2. Select the **FilezillaServerMonitor** scheme.
3. Build and run (`⌘R`).

No third-party dependencies are required. The project uses only Apple SDK frameworks (SwiftUI, AppKit, Foundation, Combine).

## First Launch

On first launch the app will display an explanation dialog and then prompt for your administrator password **once**. This creates the file `/etc/sudoers.d/filezilla-monitor`, which whitelists these three commands for passwordless use:

```
/bin/launchctl kickstart system/org.filezilla-project.filezilla-server.service
/bin/launchctl kill SIGTERM system/org.filezilla-project.filezilla-server.service
/bin/launchctl list org.filezilla-project.filezilla-server.service
```

No other commands are granted elevated access. The file is owned `root:wheel` with mode `440`.

## Removing the Privilege Grant

If you uninstall the app, remove the sudoers file with:

```bash
sudo rm /etc/sudoers.d/filezilla-monitor
```

## Commands Used

| Action | Command |
|--------|---------|
| Start service | `sudo /bin/launchctl kickstart system/org.filezilla-project.filezilla-server.service` |
| Stop service  | `sudo /bin/launchctl kill SIGTERM system/org.filezilla-project.filezilla-server.service` |
| Check status  | `sudo /bin/launchctl list org.filezilla-project.filezilla-server.service` |

## Menu Bar Mode

Toggle **Run as Menu Bar App** from the menu bar dropdown to hide the app from the Dock and run it as a status-bar-only accessory. This preference is saved and persists across relaunches.

## Security Notes

- All code is written from scratch using only Apple SDK frameworks. No third-party packages or code from public repositories is used.
- The sudoers drop-in file is validated with `visudo -cf` before installation to prevent syntax errors that could break system-wide sudo.
- Only the three specific launchctl invocations are whitelisted — not `sudo` in general, and not launchctl in general.
- The app never stores your administrator password.

## License

MIT License. See LICENSE file for details.
