# Conan

A macOS **menu-bar** time tracker for working several projects in parallel — built for
the "one main project, agents running, you pick up side work in the gaps" workflow.
Conan layers on top of [`watson`](https://github.com/jazzband/Watson): everything it
tracks lands in watson, so `watson report --day` keeps working as before.

## How it works

- **Main project** is tracked 1:1, exactly like watson today (1h worked → 1h tracked).
- **Side projects** accrue a **percentage** of main time while switched on, *additively*
  (main keeps its full hour; the side time is extra). 10% → every hour on main adds 6 min.
  Forward-only: a side project accrues only from the moment you start it.
- **Stop** the main project (stops everything) or any side project individually.
- Conan **owns all timing** and appends completed frames straight into watson's `frames`
  file when intervals close (no `watson` binary or Python needed). Conan adds no tag of
  its own (older `+conan` tags in your history are not reused).
- **Terminal-aware:** Conan keeps watson's running-frame `state` in sync, so
  `watson start <project>` in the terminal shows up in Conan (marked *started in terminal*)
  and `watson stop` stops it there too. The running frame is closed **exactly once** — by
  whoever stops it, Conan or the CLI — so time is never double-counted. While a session is
  running the frame is "taken", so a second terminal `watson start` is refused until you stop.
- **Tags** set on a project (main or side) pass straight through to watson's frames and
  show up in the daily summary's per-tag breakdown.
- **Global shortcuts:** start, switch, add or stop projects from any app with **⌃⌥⌘T**,
  stop everything with **⌃⌥⌘.**, or resume it with **⌃⌥⌘R** — all changeable (see [Keyboard shortcuts](#keyboard-shortcuts)).
- A live **today** report (from `watson report --day --json`) shows committed time, broken
  down by project and tag. The in-progress session is written to watson when you stop it.

## Requirements

- macOS 13+ (uses SwiftUI `MenuBarExtra`)
- **No external dependencies.** Conan reads and writes watson's data file
  (`~/Library/Application Support/watson/frames`) directly, so a `watson` install
  is optional. If you do have the `watson` CLI, Conan shares its data — `watson
  report --day` keeps working alongside Conan, and vice versa.

## Install via Homebrew

> Available once the [`schnaq/homebrew-tap`](https://github.com/schnaq/homebrew-tap) repo
> exists — the cask lives in this repo at `packaging/homebrew/conan.rb` and is synced
> there on each release.

```sh
brew tap schnaq/tap
brew install --cask conan
```

Note: homebrew-core ships a `conan` *formula* (the C++ package manager). The cask is
namespaced by the tap, so `brew install --cask schnaq/tap/conan` always resolves
unambiguously. Conan self-updates via Sparkle (`auto_updates true`), so `brew upgrade`
leaves it alone unless you pass `--greedy`.

## Build & run

```sh
swift test            # run the unit tests
./scripts/build-app.sh   # build + assemble + ad-hoc sign Conan.app
open Conan.app           # launch (menu-bar only, no dock icon)
```

To sign with your own identity: `SIGN_IDENTITY="Apple Development: …" ./scripts/build-app.sh`.
Install by copying `Conan.app` to `/Applications`. To start at login, add it under
System Settings → General → Login Items.

## Distribution (signed + notarized DMG)

`build-app.sh` ad-hoc signs, which only runs cleanly on the build machine. To hand the app
to other Macs without Gatekeeper warnings, `scripts/release.sh` builds a **universal**
(arm64 + x86_64), Developer-ID-signed, **notarized**, stapled `dist/Conan.dmg`.

One-time setup (needs a paid Apple Developer Program membership):

1. Create a **Developer ID Application** certificate — Xcode → Settings → Accounts → your
   team → Manage Certificates → **+** → Developer ID Application. (This is *different* from
   the "Apple Distribution" cert used for the App Store / iOS.) Find its name with
   `security find-identity -v -p codesigning | grep "Developer ID Application"`.
2. Create an app-specific password at appleid.apple.com (or an App Store Connect API key).
3. Store notary credentials once (Team ID must match the cert):

   ```sh
   xcrun notarytool store-credentials "conan-notary" \
     --apple-id "you@example.com" --team-id "TEAMID" --password "app-specific-password"
   ```

Then build the release:

```sh
DEV_ID="Developer ID Application: Your Name (TEAMID)" ./scripts/release.sh
# → dist/Conan.dmg  (signed, notarized, stapled, universal)
```

Recipients double-click the DMG and drag Conan to Applications — no warnings.
`SKIP_NOTARIZE=1` produces a signed-but-not-notarized build for local inspection.

### Cutting a versioned GitHub release

`scripts/publish.sh` wraps the whole flow: it auto-detects your installed Developer ID
identity, stamps the version into `Info.plist`, builds the notarized DMG (via `release.sh`),
then commits the version bump, tags, pushes, and creates a GitHub release with the DMG
attached.

```sh
./scripts/publish.sh 0.2.0      # needs a clean working tree; a leading "v" is fine too
```

It also stamps the new version + DMG sha256 into the Homebrew cask
(`packaging/homebrew/conan.rb`, part of the release commit) and, after the GitHub release
is up, syncs the cask into a local clone of `schnaq/homebrew-tap` and pushes it (looked
for at `../homebrew-tap`, override with `TAP_DIR=…`). No tap clone present → the release
still succeeds and `scripts/update-cask.sh` prints the manual steps.

`DRY_RUN=1 ./scripts/publish.sh 0.2.0` builds and previews everything without committing,
tagging, pushing, or releasing.

### Auto-update (Sparkle)

Conan self-updates via [Sparkle](https://sparkle-project.org). It reads the appcast at
`https://github.com/schnaq/conan/releases/latest/download/appcast.xml`, and when a newer build
is published it downloads, verifies (EdDSA + Developer ID), installs, and relaunches — gated by
the **Automatically check for updates** toggle, with a manual **Check for Updates…** button in
the gear menu in the popover header. Sparkle compares the monotonic `CFBundleVersion`.

`publish.sh` handles the release side: it generates an EdDSA-signed `appcast.xml` (via Sparkle's
`generate_appcast`) pointing at the new DMG and uploads it alongside `Conan-X.Y.Z.dmg`.
`scripts/embed-sparkle.sh` embeds + inside-out-signs `Sparkle.framework` into the bundle (called
by both `build-app.sh` and `release.sh` before the app is signed).

One-time setup (already done for this repo): a Sparkle EdDSA key pair was created with
`generate_keys` — the private key lives in the login keychain (needed by `publish.sh`), and the
public key is in `Info.plist` as `SUPublicEDKey`.

## Usage

1. Click the menu-bar timer. Type a project (or pick a recently-used project/tag
   variant — or any known project — from the chooser), add optional
   space-separated **tags**, and **Start**.
2. **Add side projects** with a percentage and optional tags; each shows its live accrued time.
3. **Stop all** ends the session; **stop** a single side project to close just that one.
4. Open the popover any time to see today's totals, broken down by project and tag.
5. Switch the report to **Week** for the ISO week's totals (Monday-start, ‹ › to go
   back through past weeks) — handy for transferring hours into other tools.

You can also `watson start`/`watson stop` from the terminal — Conan picks the change up
automatically (instantly when you open the popover, otherwise within ~30 s).

## Keyboard shortcuts

Three global shortcuts work from any app, without opening the popover:

| Default | What it does |
|---|---|
| **⌃⌥⌘T** | Opens the **quick-add bar** (press again to close it) |
| **⌃⌥⌘.** | **Stops everything** at once — main project and all side projects |
| **⌃⌥⌘R** | **Resumes** what the last stop-all stopped |

All use ⌃⌥⌘ (Control-Option-Command), which macOS assigns to nothing by default, so they
don't collide with Spotlight, input-source switching, the emoji picker or screenshots. They
need no Accessibility permission. If one can't be registered — another app registered it
exclusively — the popover says so; most apps don't register exclusively, so a clash isn't
always detected. The gear menu lists them.

### Changing the shortcuts

Gear → **Keyboard Shortcuts…** opens a small window with one field per shortcut, like
System Settings → Keyboard → Keyboard Shortcuts:

- **Click a field** and press the new keys. While you hold modifiers the field shows them;
  the first key with them completes the shortcut. The shortcuts are paused while you
  record, so pressing the current one records it instead of running it.
- **Esc** or clicking elsewhere cancels. **Delete** (or the ⓧ in the field) turns the
  shortcut off.
- **Restore Defaults** brings back ⌃⌥⌘T, ⌃⌥⌘. (period) and ⌃⌥⌘R.
- A shortcut needs ⌃, ⌥ or ⌘ (F-keys work alone). Conan refuses ⌘- and ⇧⌘-only
  shortcuts (apps use them for menu commands), shortcuts that are switched on in System
  Settings, one another Conan shortcut already uses, and one another app registered
  exclusively. The reason shows under the shortcut's name.
- Keys are labelled for your keyboard layout (e.g. Z and Y on a German keyboard).

### Quick-add bar (default ⌃⌥⌘T)

A floating bar opens near the top of the screen. It lists what's running (main project and
side projects with their tags and live timers) and takes one line, in any order:

| You type | What happens |
|---|---|
| `website +design +client` | Starts `website` with two tags — or **switches** to it if another main project runs (its time is saved; side projects keep running) |
| `docs 15% +writing` | A percentage makes it a **side project**: adds `docs` at 15% — or **updates** `docs` if it already runs |
| `-docs` | **Stops** the side project `docs`, whatever its tags (tags after the name are ignored) |
| `-` (or `-` + the main project) | **Stops all** |

- `+tag` or `#tag` adds a tag; use as many as you like. Everything that isn't a tag or `NN%` is the
  project name, so names may contain spaces.
- Under the input, a line **previews what Return will do** (e.g. *Switch acme → website ·
  acme's time is saved · 2 sides keep running*). If the line can't be applied — a side
  project while nothing runs, a side project named like the main project, a project that
  isn't running, something already tracked exactly like this — the hint turns orange and
  Return does nothing.
- **Tab** completes the project or tag you're typing; after `-` it completes only running
  projects. **Return** applies, **Esc** (or clicking elsewhere) closes without changes.
- The same project with new tags starts a new frame; the time so far keeps the old tags.

### Stop all (default ⌃⌥⌘.)

Stops the main project and every side project immediately — there is no preview, so a
notification confirms what stopped. **Resume all** in the popover or **⌃⌥⌘R** restarts the
same setup. With nothing running it just beeps. The first use asks for notification
permission if the idle reminder hasn't already.

### Resume (default ⌃⌥⌘R)

Restarts the main project, its tags and the side projects that the last stop-all stopped
(or that a quit interrupted), like **Resume all** in the popover. A notification confirms
what resumed. If something is already running, or nothing was stopped, it just beeps.

## Settings

Behind the gear in the popover header:

- **Start at login** — registers Conan as a macOS login item (`SMAppService`).
- **Remind me when I'm not tracking** — while Conan is running, if you've been
  active at the Mac for 5 minutes with no project tracked, it posts a
  notification nudge. It fires once per active streak and re-arms after you
  start tracking or step away from the Mac. Requires notification permission
  (requested when you enable it).
- **Automatically check for updates** — Conan checks GitHub for newer releases (via Sparkle)
  and offers to install them. Use **Check for Updates…** for a manual check.
- **Connect MacroPad** — off by default. Turn it on to drive Conan from an
  [Adafruit MacroPad RP2040](https://www.adafruit.com/product/5128) running the schnaqqi firmware
  from [`schnaq/macropad`](https://github.com/schnaq/macropad) (see below). While off, Conan opens
  no serial port and looks for no device.

## MacroPad (optional)

The MacroPad shows schnaqqi, who gets bored, makes coffee and finally demands attention while
nothing is tracked, and types away while a timer runs.

- **Top row:** STOP (stop everything), NEBEN (hold + project key toggles a side project at 50%;
  holding it alone shows which project sits on which key), HEUTE (today's time per key).
- **9 project keys:** your 9 projects with the most time in the last 28 days. A project keeps its
  key as long as it stays in the top 9. A key starts its project with the tags you used last.
- **Knob:** turn to pick from recent project+tag combos (while a timer runs: the running project's
  tags); the selected row scrolls when it is too long. Press to start or retag; STOP closes the list
  without stopping anything (it closes by itself after 20 s).

The code lives in the `ConanMacropad` target, which only the app wires in; `ConanCore` knows
nothing about the device. Conan only opens Adafruit USB serial ports (vendor `0x239A`) and talks to
the one that answers with the firmware's hello (JSON lines, protocol v1).

## Data

- Conan stores its in-flight session at `~/Library/Application Support/Conan/state.json`
  (dates as epoch seconds) and replays it on launch after a crash, flushing tracked time
  up to the last 30-second heartbeat.
- The running session is mirrored into watson's own `state` file
  (`~/Library/Application Support/watson/state`) to keep the `watson` CLI in sync. On launch
  Conan reconciles the two: if `watson stop` ran while Conan was closed, the main frame
  watson already wrote is **not** re-counted (only side-project time is flushed).
- Finished time is appended directly to watson's `frames` file (same JSON format watson
  uses), so the `watson` CLI reads it natively — no separate watson install required.
