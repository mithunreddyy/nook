# Nook

Nook is a menu bar window manager for macOS. It tiles windows as you open them and fills the space they leave when you close them. Each display and Space can keep its own layout. When you need a window that’s out of sight, search by app or title, or browse a horizontal strip of live previews.

[Watch the Nook demo](promo/nook-promo.mp4)

## Build and run

Nook requires macOS 15 or later and supports Apple silicon and Intel. You can build the universal app with the Xcode Command Line Tools.

```sh
scripts/bundle.sh --open             # Build and launch build/Nook.app
scripts/bundle.sh --install --open   # Install and launch /Applications/Nook.app
```

On first launch, grant **Accessibility** access in **System Settings → Privacy & Security → Accessibility** so Nook can move, resize, and focus windows. If another window manager or macOS edge tiling is also moving your windows, check **Nook Settings → General** for setup conflicts.

For repeated local builds, supply a stable signing identity to keep the Accessibility grant across rebuilds.

```sh
NOOK_SIGN_IDENTITY="Apple Development: you@example.com (TEAMID)" scripts/bundle.sh --install --open
```

If Nook still shows **Needs Accessibility access** after you enable it, choose **Re-add Nook** in **Settings → General**, then grant access to the current build.

## Find and switch windows

- **Window Search.** Press **⌃⌥S** and type an app name or part of a window title. Use **↑ / ↓** to select a result and **Return** to open it. Search includes minimized windows and windows from hidden apps, and selecting one brings it back.
- **Horizontal browser.** Press **⌃⌥S**, then **→**. With **Swipe to move between windows** enabled in **Settings → Shortcuts**, you can also hold **⌃⌥⇧** and swipe sideways with two fingers. Release the keys and scroll sideways over the cards, or use **← / →**. The strip snaps to the nearest card and respects Reduce Motion.
- **Filter the browser.** Type to narrow the results. Press **↓** to show windows from the selected app and **↑** to search across apps again. Click a card or press **Return** to open it. Press **Esc** to close the browser.
- **Live previews.** Choose **Enable live previews** in the browser and grant Screen Recording access. Reopen Nook if macOS asks you to. Visible cards can stream at up to 15 frames per second. Minimized, hidden, and unavailable windows show app icons. With Screen Recording disabled, every card uses an app icon.
- **Tab View and Overview.** Use **⌥⇥** for a spatial view of your windows across displays. Press **⌃⌥⇧O** to keep the overview open until you choose a window or press **Esc**.
- **Window Bar.** In **Settings → Layout**, show a row of app icons at the top or bottom of each display, either always or while holding the shortcut keys. Click an icon to focus that tile’s window, or drag it onto another icon to swap the tiles.

## Arrange your windows

- **Layouts.** Choose Grid, Columns, Rows, or Side. Grid starts by splitting the screen in half, then divides the newest space as windows arrive. Layouts adapt to ultrawide and portrait displays. Set the main window to half, 60%, or two-thirds of the available space.
- **Tiles and stacks.** Set a limit of one to four tiles per display, or up to five in Side on ultrawide or portrait displays. Extra windows can stack in a tile. Use tabs to show one at a time, or split the tile vertically to show the stack together. Drag the divider between rows to resize them.
- **Move and resize.** Use **⌘-drag** to swap windows or **⌥⌘-drag** to stack them. Drag a window to another display to move it there. Drag a shared edge to resize neighboring tiles together. Pin a window to keep its place when the layout reflows.
- **App rules and floating.** Choose where new windows open and set width or placement preferences per app. Float individual windows, exclude whole apps, or set a rule for matching dialogs. Nook adjusts splits to accommodate minimum window sizes and floats windows that need more room.
- **Focus tools.** Hover over the grip above the active window for quick actions. Choose a border or glow to highlight windows. Focus mode expands a single window, No Peek dims and blurs its surroundings, and Clean Space puts it on a plain background for presenting.
- **Restore and workspaces.** Nook restores window order and stacks after a restart and repositions windows after display reconnects. Use **Settings → Workspaces** to save a named arrangement across displays, assign a shortcut, or export it as JSON. Loading a workspace opens any apps it needs.

Nook pauses when Stage Manager is active. When you quit Nook, tiled windows return to their original positions. Floated windows stay where you placed them.

## Default shortcuts

The default prefix is **⌃⌥** (Control–Option). In **Settings → Shortcuts**, you can switch to **⌥⌘** or **⌃⇧**, assign a second binding, and see conflicts. For the browser gesture, add **⇧** to the prefix, or add **⌘** if you use **⌃⇧**.

| Shortcut | Action |
| --- | --- |
| ⌃⌥S, then ← or → | Open Window Search and switch to the horizontal browser |
| ⌃⌥⇧ + arrow | Focus in that direction, including across displays |
| ⌃⌥ + arrow | Swap with the adjacent window, or move across displays at the edge |
| ⌃⌥ + 1–5 | Focus a numbered tile on this display |
| ⌃⌥⌘ + 1–5 | Set the tile limit for this display |
| ⌃⌥⌘ + arrow | Stack the active window onto its neighbor |
| ⌃⌥T / ⌃⌥O | Toggle split or tabbed stack / take the window out of its stack |
| ⌃⌥⇧= / ⌃⌥⇧- / ⌃⌥E | Make the active stack row taller / shorter / even out row heights |
| ⌃⌥W / ⌃⌥⇧P / ⌃⌥Return | Cycle width / toggle pin / make primary |
| ⌃⌥] / ⌃⌥[ | Focus the next / previous window |
| ⌃⌥ + backtick / ⌃⌥⇧ + backtick | Focus the next / previous window in the active stack |
| ⌥⇥ / ⌥⇧⇥ | Open Tab View, cycling forward / backward |
| ⌃⌥⇧O | Open Overview |
| ⌃⌥= / ⌃⌥- / ⌃⌥0 | Grow / shrink / reset tile sizes |
| ⌃⌥F / ⌃⌥⇧F | Toggle floating / always float matching windows |
| ⌃⌥Z / ⌃⌥D / ⌃⌥P | Focus mode / No Peek / Clean Space |
| ⌃⌥R / ⌃⌥L / ⌃⌥N | Retile / cycle layout / move the active window to the next display |

## Scripting

With Nook installed, use `nook://` URLs from scripts or launchers.

```sh
open -g nook://layout/side
open -g nook://count/2
open -g nook://swap/left
```

**Settings → Advanced** provides the command to link the bundled `nook` CLI. That page also lets you import and export your settings as JSON.

```sh
nook --help
nook focus-app Safari
nook workspace save "Writing"
nook workspace load "Writing"
nook workspace export "Writing" writing.json
```

Use `nook notify success` or `nook notify failure` to flag the terminal window that ran a long job.

## Permissions, privacy, and updates

Accessibility gives Nook the window positions, sizes, app names, and titles it needs for tiling, search, and window rules. Nook stores title fingerprints for session restore and keeps window titles in memory. Preview frames stay in memory and are captured only while their cards are visible in the horizontal browser.

**Settings → General** offers an optional daily update check against GitHub and a **Check Now** button.

## Development

- [Sources/NookKit](Sources/NookKit) contains the layout trees, sizing solver, tile and stack model, and search ranking.
- [Sources/Nook](Sources/Nook) contains the tiling engine, macOS window tracking, input handling, and app UI. The engine tracks one layout model per display and Space, and moves windows whose planned frames have changed.
- [Tests/NookKitTests](Tests/NookKitTests) covers layouts, resizing, stacks, and window search. Run it with `scripts/test.sh`.

Nook uses private macOS APIs to map Accessibility elements to windows, identify the active Space on each display, and activate windows. For UI review, run `build/Nook.app/Contents/MacOS/Nook --snapshot <directory>` to render the menu panel, settings pages, and tour steps in light and dark.
