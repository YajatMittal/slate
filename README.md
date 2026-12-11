<p align="center">
  <img src="Resources/AppIcon-1024.png" width="128" alt="Slate icon">
</p>

<h1 align="center">Slate</h1>

<p align="center">A quiet macOS app for logging your day: your goals, when you start and stop work, your breaks, and how the day went.</p>

<p align="center">
  <img src="docs/demo.gif" width="800" alt="Demo: adding a goal, starting a task, taking a break and writing a note in Slate">
</p>

<p align="center"><a href="docs/demo.mp4">Watch the full-quality demo</a></p>

<p align="center">
  <img src="docs/screenshot.png" width="800" alt="Slate showing today's goals, time worked and the day's log">
</p>

## Features

- **One page per day.** The sidebar lists today plus every past day you've written in, grouped like Notes.
- **Time tracking.** Type what you're starting and press Return. Slate times it until you take a break or finish.
- **Breaks.** "Take a Break" pauses the task and times the break. "Back to ..." picks the task up again.
- **Goals.** Tick them off as you go. A progress bar shows how much of the day's list is done.
- **Daily totals.** Time worked, break time and goals done, right at the top of each day.
- **Notes.** A free space at the bottom of every day.
- **Editable everything.** Rename a day, edit a goal, or fix the times of a log entry.

## Requirements

- macOS 15 or later
- The Xcode Command Line Tools (`xcode-select --install`). The full Xcode app works too but isn't needed.

## Build and run

```bash
./scripts/build-app.sh
open build/Slate.app
```

To keep it in your Dock, drag `build/Slate.app` into `/Applications`. Run the build script again after changing the code.

## Using Slate

| To | Do this |
| --- | --- |
| Start a task | Type it in the bar under the totals and press Return |
| Take a break or finish | Click **Take a Break** or **Done** (Cmd+Return) |
| Fix a log entry | Double click it, or right click and choose **Edit** |
| Add a goal | Type in **Add a goal** and press Return |
| Edit or delete a goal | Click its text to edit it, or hover and click the x |
| Rename a day | Click the big title at the top of the page |
| Jump to today | Cmd+T |

Timers keep running while your Mac is locked or asleep, or while Slate is closed, because Slate saves the start time and works out the rest from the clock.

## Your data

Everything is saved as you go to a plain JSON file on your Mac:

```
~/Library/Application Support/Slate/slate.json
```

Nothing is sent anywhere.

## Project layout

```
Package.swift            Swift package definition
Sources/Slate/
  SlateApp.swift         App entry point and window
  SidebarView.swift      The list of days
  DayView.swift          A day's page: totals, timer bar, goals, log, notes
  Models.swift           Day, Goal and Entry
  Store.swift            Loading, saving and the timer logic
  Formatting.swift       Durations, times and day names
  Theme.swift            Colors
  Snapshot.swift         Debug only: renders the window to a PNG
  Demo.swift             Debug only: plays a scripted demo and saves keyframes
Resources/
  Info.plist             App bundle settings
  AppIcon-1024.png       App icon (turned into an .icns at build time)
scripts/
  build-app.sh           Builds build/Slate.app
  make-demo.swift        Turns demo keyframes into docs/demo.mp4 and demo.gif
docs/
  screenshot.png         Screenshot for this README
  demo.mp4, demo.gif     Demo video
```

## Development notes

- The build script uses the macOS 26.5 SDK when only the Command Line Tools are installed. Without full Xcode, the newest SDK's SwiftUI macros won't compile.
- For the same reason, data is stored with `Codable` JSON rather than SwiftData.
- To render a screenshot without touching your real data, use a separate data file:

  ```bash
  SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift build
  SLATE_DATA=/tmp/sample.json SLATE_SNAPSHOT=/tmp/shot.png .build/debug/Slate
  ```
- To remake the demo video, run the scripted demo against a copy of some sample data, then render it:

  ```bash
  SLATE_DEMO=/tmp/slate-demo SLATE_DATA=/tmp/sample.json .build/debug/Slate
  swift scripts/make-demo.swift /tmp/slate-demo docs/demo.mp4 docs/demo.gif
  ```

  The click positions in `Demo.swift` assume a 1000 x 860 window and the sample data used for the current video.
