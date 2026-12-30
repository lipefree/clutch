# Clutch

When I started using [Zellij](https://zellij.dev/), I found myself switching between terminal panes and tabs with the keyboard. Whenever I forgot a shortcut, I could just glance at the status bar at the bottom of the screen.

On the desktop, I kept forgetting the shortcuts I’d set up for my window manager, so I’d end up reaching for the trackpad.

So I built **Clutch** to bring Zellij’s shortcut hints to [yabai](https://github.com/asmvik/yabai) on macOS. Hold **Option** to see the available shortcuts in a floating bar. Add **Shift** and the bar shows you how to move windows.

![Clutch switches focus between the editor and the preview, then swaps their positions when Shift is held.](docs/focus-move.gif)

## Install

You need macOS, [Homebrew](https://brew.sh) and a working [yabai installation](https://github.com/asmvik/yabai/wiki/Installing-yabai-%28latest-release%29). Clutch looks for yabai in `/opt/homebrew/bin` or `/usr/local/bin`. The Homebrew download runs on Apple silicon and Intel Macs.

```sh
brew install lipefree/tap/clutch
brew services start clutch
```

Hold **Option** to show the bar. Release it to hide the bar. Clutch runs in the background without a Dock icon and starts again when you log in.

## Shortcuts

![The Clutch overlay showing focus, fullscreen, move, resize and Spaces shortcuts](docs/overlay.png)

Keep the keys in the first column held down while you tap a direction. Release **R**, **S** or **Shift** to leave that mode.

| Hold | Tap | Result |
| --- | --- | --- |
| ⌥ | H / J / K / L | Focus left / down / up / right |
| ⌥ ⇧ | H / J / K / L | Swap windows in that direction |
| ⌥ R | H / J / K / L | Make the window narrower / taller / shorter / wider |
| ⌥ S | H / L | Switch to the previous / next desktop |
| ⌥ ⇧ S | H / L | Move the window to that desktop and follow it |
| ⌥ | F | Expand the focused tile or restore the layout |
| ⌥ while expanded | H / L | Cycle through tiles while staying expanded |

With a single tile, the overlay shows just the desktop shortcuts. Desktop navigation stays on the current display, skips native fullscreen Spaces and stops at either end.

### Resize a window

![Holding Option and R while pressing L or H makes the editor wider or narrower.](docs/resize.gif)

### Switch Spaces and move windows

![Clutch switches between two desktops, then moves the preview along with you when Shift is held.](docs/spaces.gif)

### Toggle fullscreen and cycle through windows

![⌥F expands the preview. H and L cycle between expanded windows. Pressing ⌥F again restores the split.](docs/fullscreen.gif)

## Manage Clutch

| Task | Command |
| --- | --- |
| Check the installed version | `clutch --version` |
| Check service status | `brew services info clutch` |
| Update and restart | `brew upgrade lipefree/tap/clutch && brew services restart clutch` |
| Stop and disable at login | `brew services stop clutch` |
| Uninstall after stopping | `brew uninstall lipefree/tap/clutch` |

If shortcuts are missing, quit other copies of Clutch or apps that claim the same shortcuts, then run `brew services restart clutch`. If the bar appears but windows do not move, run `yabai -m query --spaces --space` to check that yabai is running. Check that yabai has Accessibility access in System Settings.

## Build from source

Use Xcode with Swift 6.3 or later. Stop the Homebrew service before running a development copy so only one instance registers the shortcuts.

```sh
swift test
swift run
```

Press Control-C to stop the development copy. To build a universal release, run `./scripts/package.sh`. The script puts the ad hoc signed executable, archive and SHA-256 checksum in `.build/dist`. The [Homebrew formula](https://github.com/lipefree/homebrew-tap/blob/main/Formula/clutch.rb) pins the release URL and archive checksum.
