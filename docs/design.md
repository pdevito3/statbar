# Statbar design

Goal: a small macOS menu bar app that shows CPU, memory, and storage at a glance, with a detail view for each.

## Decisions

- Native Swift, SwiftUI in an `NSPopover` on one `NSStatusItem`. Not baby-menu: it is Electron plus a coding agent, which is heavy for a monitor.
- SwiftPM only, because Xcode is not installed. `scripts/build-app.sh` makes an ad-hoc signed `Statbar.app` with `LSUIElement`.
- No third-party packages, no network, no root helper.

## Modules

`StatbarCore` (pure, no I/O, no clock, all `Sendable` value types with `let` properties):

- `CPUTicks` (user, system, idle, nice per core) and `CPUUsage(from:to:)`: total, user, system, per-core load. Tick counters are UInt32 and wrap.
- `MemoryUsage`: total, app (internal - purgeable), wired, compressed, cached (external + purgeable), swap, pressure (`normal | warning | critical`). used = app + wired + compressed, as Activity Monitor does.
- `VolumeUsage`: name, total, available (important usage), used.
- `ProcessSample` and a pure parser for the `ps` output, plus `TopProcesses`, the largest by CPU and by memory from one run of `ps`.
- `FolderNode`: name, path, bytes, children sorted by size, unreadable count.
- `History`: fixed-capacity series of samples for the sparklines.
- `Navigation` (`tabs(Topic) | overview(lastTopic) | detail(Topic)`): the screen in either layout, and what each key does there.
- `PopoverLayout`: the saved setting. An unknown value reads as Tabs.
- Formatting of percents and byte counts.

`Statbar` (thin shell):

- `SystemSampler`: `host_processor_info` (release the buffer with `vm_deallocate`), `host_statistics64`, `host_page_size` (never `vm_kernel_page_size`), `sysctl` for swap, pressure, and core clusters, `URLResourceValues` for volumes.
- `ProcessLister`: runs `/bin/ps`. It is setuid root, so it sees each process. `proc_pid_rusage` reads only our own processes.
- `FolderScanner`: `fts` off the main actor, cancellable, allocated blocks, stays on one device, does not follow symlinks, counts a hard link once, does not download dataless iCloud items (`setiopolicy_np`).
- `StatsModel`: `@MainActor @Observable final class`. The one owner of live state and of the current `Navigation`.

## Resource cost

Low CPU, memory, and storage use is a primary goal. When a feature and this goal conflict, this goal wins.

- Popover closed: one timer, with tolerance so that macOS can group wakeups. CPU and memory each 5 s, storage each 5 min.
- Popover open: CPU and memory each 2 s. Storage once when the popover opens.
- Pause all sampling while the display sleeps or the session is locked.
- Change the menu bar title only when its text changes.
- Build the popover on open and release it on close. No view exists while it is closed.
- Reuse the sample buffers. History is a fixed-capacity buffer in memory. Write no samples to disk.
- `ps` runs only while the CPU or memory detail is on screen.
- A folder scan starts only when the user presses the button. Keep only the largest children of each folder, and fold the rest into one "Other" total. Release the tree when the popover closes.
- The bundle holds one stripped arm64 binary, built for size (`-Osize`), with SF Symbols and no image assets.

Measure these with the release build: idle CPU time over at least 5 minutes, wakeups, physical footprint before the first open and after a close, and bundle size.

### Framework measurement

Prototypes with one status item, a 2 s timer, and a 12-row popover. Three runs each, `footprint -p` 9 s after launch. The rows are trivial, so the finished app will use more after an open.

| Prototype | Never opened | Opened, then closed | Binary |
|---|---|---|---|
| AppKit | 11 MB | 20 to 21 MB | 81 KB |
| SwiftUI | 11 MB | 22 MB | 92 KB |

The difference is too small to pay for AppKit views. The status item and popover use AppKit, and the popover content uses SwiftUI.

### Limits for the release build

Measured on 2026-12-29 on a 10-core Apple silicon Mac with macOS 27. The idle values come from two runs of `scripts/measure-idle.sh`. The value after a close follows ten open and close cycles.

| Measure | Limit | Measured |
|---|---|---|
| CPU, popover closed, average over 5 minutes | 0.1% of one core | 0.026% and 0.033% |
| Footprint, never opened | 15 MB | 12.5 MB |
| Footprint, 30 s after a close | 30 MB | 27 MB |
| Bundle size | 1 MB | 416 KB |
| Disk writes for samples | none | 0 bytes |

## Views

These come from a comparison of clickable prototypes.

- Menu bar: "B. Stacked labels". A small label (CPU, MEM, SSD) over an exact percent, for each of the three values, at a fixed width.
- Popover: "B. Tabs" by default. The three values stay at the top and are the tabs. One click changes the topic. There is no overview and no Back, except inside the folder tree.
- Setting: Layout, `Tabs` or `List`. `List` is prototype "A. List, then detail". The choice is saved and applies at once.
- Both layouts use the same three detail views. The layout changes only the navigation around them.
- The detail area has one fixed height for all topics, so the popover does not resize when the topic changes. The storage detail scrolls. The List overview is shorter.
- Tabs opens on the tab used last in this run, and on CPU after a launch. `ps` runs only while the CPU or memory detail is on screen, in both layouts.
