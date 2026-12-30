# Statbar

Statbar is a macOS menu bar app that shows CPU, memory, and storage use. Click the menu bar item to see the detail of each one.

- **CPU:** the load of the last five minutes, the load of each core, and the top processes.
- **Memory:** app, wired, compressed, cached, and free memory, the memory pressure, swap, and the top processes.
- **Storage:** each volume that Finder shows. You can also scan your home folder to find its largest folders.

Statbar is made to use few resources. [docs/design.md](docs/design.md) gives the limits and the reasons for the design. The app has no third-party packages and does not use the network.

## Requirements

- An Apple silicon Mac with macOS 26 or later.
- Swift 6.2 or later. The Command Line Tools are sufficient. Xcode is not necessary.

## Build and run

Build the app, then open it:

```sh
scripts/build-app.sh
open build/Statbar.app
```

The script makes a release build in `build/Statbar.app` and signs it for this Mac only.

The build prints linker warnings about missing search paths in `/Library/Developer/CommandLineTools/Developer`. The Command Line Tools add those paths to every package. The warnings have no effect.

## Install

Copy the app to your Applications folder, then open it:

```sh
ditto build/Statbar.app /Applications/Statbar.app
open /Applications/Statbar.app
```

To remove the app, turn off **Launch at Login**, quit Statbar, and delete it from the Applications folder.

## Settings

Click the gear at the bottom of the popover.

| Setting | Effect |
|---|---|
| **Tabs** | The three values stay at the top of the popover and are the tabs. This is the default. |
| **List** | The popover opens on an overview. Click a row to see its detail. |
| **Launch at Login** | macOS starts Statbar when you log in. Install the app before you turn this on. |

## Keyboard

These keys work while the popover is open.

| Key | Effect |
|---|---|
| Left arrow, Right arrow | Goes to the tab beside the current one (Tabs only) |
| Command-1, Command-2, Command-3 | Goes to CPU, Memory, or Storage (Tabs only) |
| Escape | Goes up one folder, or back to the overview in List. Otherwise, closes the popover. |

## How the values compare with other tools

- **CPU** is the load of all cores together. A process in the list can go above 100%, because 100% there is one core.
- **Memory** is app, wired, and compressed memory, as in Activity Monitor. The `top` command counts cached files as used, so its value is higher.
- **Storage** counts space that macOS can purge as available, as Finder does. The `df` command does not, so it shows less available space.

## Folder scan

A scan starts only when you press **Scan home folder**. It reads sizes and changes nothing. macOS can ask for access to folders such as Documents during the scan. Statbar counts a folder that it cannot read as "could not be read".

The scan stays on the startup volume, does not follow symbolic links, and does not download files from iCloud.

## Tests

```sh
swift test
```

## Measure the resource use

Quit Statbar, build the app, then run the script:

```sh
scripts/measure-idle.sh
```

The script starts the app and measures it with the popover closed. It makes two runs of 5 minutes and prints the CPU time, wakeups, footprint, and disk writes of each run. It keeps the display on, because Statbar does not sample while the display is off. Do not open the popover or lock the screen during a run.
