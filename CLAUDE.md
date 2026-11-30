# PrismPack (formerly UpdateScout)

A Swift (SwiftPM) macOS menu bar update manager. It finds updates from
Homebrew, the Mac App Store (`mas`), Sparkle feeds, macOS updates and custom
sources, and installs them.

**Next up is 2.0.0, renamed PrismPack.** Read
[docs/2.0.0-build-guide.md](docs/2.0.0-build-guide.md) first. It's the single
entry point, with the status at handoff, Nick's answers (section 3.4), the
build order and links to every other 2.0 doc.
[docs/1.8.0-plan.md](docs/1.8.0-plan.md) records what 1.8.0 changed.
Phase 9 (leftover cleanup) has its own record in
[docs/phase9-leftovers-plan.md](docs/phase9-leftovers-plan.md).
Beta 3 is published ([docs/beta3-record.md](docs/beta3-record.md)); beta 4 is
held ([docs/beta4-plan.md](docs/beta4-plan.md)).

## Rules for working here

- **Local first, publish only on request.** Build and test locally. Never
  push, tag, run `scripts/release.sh`, or edit `appcast.xml` unless Nick
  explicitly asks to publish. Work on a branch (for example `release/2.0.0`),
  not `main`.
- **Release notes are approved before publishing.** Draft them, show them to
  Nick, and wait for his OK.
- **GitHub account.** The default `gh` account on this Mac is `IHMS-IT`, which
  can't push to `nickstar14/UpdateScout`. To release: ask first, run
  `gh auth switch --user nickstar14`, release, then
  `gh auth switch --user IHMS-IT`. Check push access with
  `git push --dry-run origin main` before running the release script. The
  script pushes before it creates the GitHub release, so a failed push would
  leave a half-finished release.
- **Filesystem.** Nick's global rules apply: ask before reading or writing
  outside this folder.
- **Commit only when Nick asks.** Show `git status` first.
- **Consistency is the first rule (Nick, 2 Nov 2026).** Every page, card,
  pop-up, button, tag and colour follows the patterns listed under
  "Status at handoff" in `docs/phase10-plan.md`. Match them; if something
  new doesn't fit, ask Nick instead of inventing a new pattern. Check every
  change in light and dark (the app's Theme setting, back to Light after).
- **Plan the whole step before building.** Research, write the plan, show it,
  get Nick's OK. No trial-and-error builds, nothing built beyond the plan.
- **Batch feedback into one build.** Build, gather all of Nick's feedback,
  then roll it into the next build. No rebuild for a single small item, and
  never rebuild while Nick is mid-step.
- **Go easy on usage.** Nick is on a Pro plan: keep tool calls, screenshots
  and file reads lean. Check the 5-hour and weekly limits now and then and
  pause at a safe point near the limit.
- **Testing.** Only on throwaway apps. Never touch the keychain or change
  System Settings. For dark-mode checks use the app's own Theme setting and
  set it back to Light. Ask before pausing the 1.8.0 background agent and
  turn it back on afterwards. Never show a live password dialog as a preview
  (rendered images only).

## Build, test, release

- **Build:** `scripts/build-app.sh` writes `build/PrismPack.app` (named from
  `CFBundleName`; the executable inside is `PrismPack` too). With
  `--install`, it also copies the app to `/Applications/PrismPack.app` and
  removes `/Applications/UpdateScout.app`.
- **Rename (2.0.0, done):** everything is PrismPack: bundle ID
  `com.nickszun.prismpack`, executable `PrismPack`, launchd label
  `com.nickszun.prismpack.check`, data folder `Application Support/PrismPack/`,
  menu bar item `PrismPackStatusItem`. `Migration.swift` (`Legacy`,
  `EarlyMigration`, the launch agent switch) carries 1.x over; Full Disk Access
  and notifications start over on purpose. **Kept because the updater needs
  them:** `SUPublicEDKey`, `SUFeedURL` and `REPO` (old repo name
  `nickstar14/UpdateScout`; one constant, `AppIdentity.repo`, plus `REPO` in
  `release.sh`), `appcast.xml`. The **2.0.0 release zip holds the app as
  `UpdateScout.app`** (release.sh does it): Sparkle in 1.x finds the new app by
  the old file name, then by bundle ID, and the ID changed. The next release
  (2.0.1 / 2.1.0) switches `SUFeedURL` to the new repo name; only then rename the
  repo on GitHub, and never create a new repo called UpdateScout (the redirect
  would die). Plan: `docs/step13-final-review-plan.md`.
- **Signing:** `build-app.sh` signs with the self-signed "PrismPack Signing"
  certificate in Nick's login keychain (made once with
  `scripts/make-signing-cert.sh`), so Full Disk Access survives updates. If it
  prints "signing ad hoc", the certificate is missing: Full Disk Access will
  stop working in that build. Never read or touch the keychain yourself.
- **Compile check:** `swift build`.
- **Running a test build:**
  - **First-run screens on a clean slate:** copy `build/PrismPack.app`, set the copy's
    `CFBundleIdentifier` to something else (for example
    `com.nickszun.prismpack.fresh`), sign it ad hoc (`codesign --force --deep -s -`),
    and start its executable with `PRISMPACK_SUPPORT_DIR=<empty folder>`. It then keeps
    its data there and skips the 1.x migration, launch agent, updater and daily
    cleanup. It still sees the real `/Applications`: never press Update in it. Remove
    it afterwards (`defaults delete <its id>`). `--show-fda-helper` opens the Full
    Disk Access helper by itself.
  - Quit the installed copy first. Both copies share the bundle ID and
    `~/Library/Application Support/PrismPack/`. **The first launch of any 2.0
    build on a Mac that still has 1.x data moves the real data folder, copies
    the real preferences and replaces the real launch agent** (`EarlyMigration`):
    back up first and ask Nick.
  - Don't toggle "Check for updates in the background" in a test build. It
    points the real launchd agent (`com.nickszun.prismpack.check`) at that
    build.
  - Open the running test build's window with `open build/PrismPack.app`.
    Opening the running app again shows its window. Add
    `--args --open-settings` on a fresh launch to start in Settings.
  - System Settings' "Quit & Reopen", after a privacy change, reopens the
    *installed* copy, because it finds the app by bundle ID. Quit that copy and
    reopen the test build.
  - Adding or removing an app in Full Disk Access is Nick's click, never
    Claude's.
- **Trigger a background check by hand:**
  `/Applications/PrismPack.app/Contents/MacOS/PrismPack --background-check`
- **Release:**
  `scripts/release.sh <version> <notes.html> <notes.md>`
  - It bumps `CFBundleVersion`, builds, zips and EdDSA-signs the app.
  - It updates `appcast.xml`, commits, tags `v<version>` and pushes `main`.
  - It creates the GitHub release.
  - **Betas:** `scripts/release.sh --channel beta 2.0.0-beta.N <html> <md>`: the
    appcast item is tagged beta (only running betas see it), the GitHub release is
    a Pre-release, and the zip holds `PrismPack.app`. 2.0.0-beta.1 was released
    this way on 3 Nov 2026 (`docs/step13-final-review-plan.md`).
  - **It only runs from `main`** (it refuses other branches): fast-forward `main`
    to the release branch first (`git merge --ff-only`), after Nick's OK.
  - Afterwards, check that the appcast on `raw.githubusercontent.com` lists the
    new version and that the zip downloads.

## Things that bite

- **Homebrew can call an app outdated at the same version** (a self-updating cask
  whose version ends in a hash). `BrewQuirks` (HomebrewSource.swift) skips any
  Homebrew item whose installed and latest strings are identical and logs it
  once in Activity. Don't remove it, and don't filter other sources the same
  way (see docs/beta3-record.md).
- **A test copy can't be screenshotted** by the screen tools (not found, window
  capture blocked): Nick looks at it himself.

- **Two processes write `state.json`:** the app and the headless
  `--background-check` agent. Always go through `Store.mutate`, which locks,
  re-reads and applies only the change. Never save a stale in-memory copy.
- **The status item is an `NSStatusItem`** (2.0), not a `MenuBarExtra`, so
  left-click opens the window and right-click shows the menu. Its image can't
  be animated: the checking pulse uses pre-drawn template frames, as in
  `Views/MenuBarIcon.swift`. Keep a single status item and its `autosaveName`
  so menu bar managers (Thaw, Ice, Bartender) keep its position.
- **Testing 2.0 next to the installed 1.8.0:** the 1.8.0 background agent
  rewrites `state.json` without 2.0's new fields (Activity log, hide lists).
  Expect them to vanish in test builds; it's not a 2.0 bug.
- **Sparkle release tracks** come from the installed version (see
  `VersionParts` in `Models.swift` and `AppcastParser` in
  `Sources/SparkleSource.swift`). Some feeds leave betas untagged, so the
  version markers count too.
- **Probes and tests touch the real data folder.** `Store.supportDirectory`
  comes from FileManager, which ignores a `HOME` override, so a test or probe
  that loads Discover or the stores reads and writes
  `~/Library/Application Support/PrismPack/`. Ask Nick before running one.
- **Item IDs include the install token.** Changing the ID format resets
  users' ignored and notified lists.
- **Page headers:** never put `fixedSize(horizontal: false, vertical: true)`
  on text in a page header (`pinnedHeader`). Measured at zero width, it made
  the page thousands of points tall, which stretched the window and pushed
  the sidebar off screen. Use a line limit. It's fine in fixed-width panels.
  Pages don't size the main window (`sizingOptions = []`).
- **Moving other apps' data:** macOS can report a Trash move as done while
  the folder stays put (a group container, 31 Oct 2026). `Leftovers.moveToTrash`
  checks afterwards; keep that. App-group folders are never moved, and
  nothing with `com.apple.` anywhere in its name is touched: a stuck Apple
  container can make the Trash impossible to empty.
- **Moving a user's app must be airtight (Nick, 2 Nov 2026).** Duplicates
  are grouped by bundle ID; two copies share one ID, so "is it open" is
  checked by path (`Duplicates.isRunning`), never by bundle ID. Every move
  goes through `Duplicates.refusal` right before acting. Test moves only on
  throwaway dummy apps (a minimal `.app` with its own bundle ID in
  `~/Applications`), never on Nick's apps without his go-ahead.
- **Testing Installed from the background:** menus can't be opened, so the
  Source filter can only be changed with
  `defaults write com.nickszun.prismpack installedSource ""` (Nick's own
  setting is `unmanaged`: put it back). Installed takes about 20 s to load
  (it calls `brew info`). An `NSAlert` opens as its own window: find it with
  `app_list_windows`.
- **Driving pop-ups from the background:** a raw click inside an arrow
  pop-up lands on the page behind it. Anything clickable in a pop-up must be a
  real `Button` with an accessibility label (a tap gesture on an image can't be
  pressed). Pop-ups past the window's edge can't be captured; scroll the row
  near the top or bottom so the pop-up opens inside the window. A window left
  on another Space can't be driven; ask Nick to bring it.
- **Network features:** Google Fonts (font tiles and styles) and apps' own
  websites (descriptions, pictures) are fetched only when something is on
  screen or a pop-up opens, and held in memory (fonts) or capped on disk
  (`discover-details/`, 50 MB). Hosts like GitHub are skipped for web details.
- **Installing real apps to watch progress:** Homebrew caches downloads in
  `~/Library/Caches/Homebrew/downloads`, so a cask downloaded before shows a
  full bar at once. Use an uncached throwaway (Krita, 374 MB, worked), remove
  it with `brew uninstall`, and leave Homebrew's cache alone unless Nick says.
- **Memory is measured with `footprint <pid>`** (not RSS) and `heap <pid> -s`
  on the test build (3 Nov 2026): 15 MB on a fresh launch with no window,
  about 150 MB after browsing Installed and Discover, and closing the window
  alone doesn't lower it (see `docs/memory-plan.md`). Closing the main window
  drops its views (`UpdatesWindow`); pages must not hold big data past that.
- **Pictures** (web details) are kept 1280 px wide (`DetailsCache.version`
  2); change the width or the format and bump the version, or old cache
  folders keep the old size.
- **Liquid Glass:** `build-app.sh` patches the linked-SDK version so AppKit
  uses the new UI. Use the `.glass()` and `.glassProminent(_:)` helpers and
  `GlassBackground` from `Views/Style.swift`.
