# Beta 4, items 0 and 1: build plan (30 Nov 2026, for Nick's OK)

Nothing is built yet. One build once Nick approves (CLAUDE.md). The code names
differ slightly from `beta4-plan.md`: the agent type is `LaunchAgent`
(`Views/SettingsView.swift`), and the launch hook is `AppDelegate.applicationDidFinishLaunching`.

## Item 0: repair the background check after an update

**What changes**
1. `LaunchAgent.health()` (new, async): runs `launchctl print gui/<uid>/<label>`
   and hands the text to a pure parser, `LaunchAgentHealth.parse(_:)`, which
   answers one of: `healthy`, `notLoaded`, `spawnFailed`, `lastExitFailed(code)`.
   Healthy means loaded, no "spawn failed", and last exit code 0 or never run.
2. `LaunchAgent.repairIfNeeded(reason:)` (new): only when "Check for updates in
   the background" is on (plist exists). If health is `spawnFailed` or
   `lastExitFailed`, call the existing `install(intervalMinutes:)` with the saved
   interval (it already does bootout + bootstrap, which registers the new
   cdhash), then log one Activity entry (kind `.updated`-style neutral: `.checked`),
   "Background checks repaired", note "They had stopped after an update."
3. When it runs: at every normal GUI launch (after `SelfUpdater.start()`), on
   wake (the existing `didWakeNotification` observer), and on the version
   change from item 1. Never in `--background-check`, never in a fresh-profile
   test copy (`AppIdentity.isFreshProfile`).
4. Settings, under the background toggle: "Last background check: <relative
   time>". If older than three intervals while the agent is on, a warning line
   and a **Repair** button (same `.glass()` button style as the neighbouring
   rows) that calls the same repair and refreshes the row.
5. Optional (my recommendation: include): a 60 s timeout per source in
   `runDetection`, so one hung command can't block the others or keep launchd
   from starting the next run. Skipped sources report as an error for that source.

**How I'll know the last-check time:** `state.lastCheck` is written by both the app
and the headless run, so it can't tell them apart. I'll add `lastBackgroundCheck`
to `Store.State` (optional, so old files load), written in `backgroundCheck()`
through `Store.mutate`.

**Tests (pure, no launchd):** parser on four captured texts (spawn failed with
exit 78 as on Nick's Mac, healthy, not loaded, exited 1), and the "older than
three intervals" rule.

**Live test (needs Nick's go-ahead; Sparkle rehearsal):** with throwaway-signed
builds A and B (different cdhash, own bundle ID, own label via the fresh-profile
setup), install A's agent, replace with B, confirm `spawn failed`, confirm the
repair fixes it. Never Nick's real agent. If I can't reproduce the failure on a
throwaway, I'll say the cdhash cause is still unproven.

## Item 1: log PrismPack's own update in Activity

**What changes**
1. `SelfUpdateLog.decide(stored:current:)` (pure): returns `.firstRun`, `.same`,
   `.updated(from,to)` or `.downgraded(from,to)`.
2. At normal GUI launch (not headless, not fresh profile): read
   `lastLaunchedVersion` from UserDefaults, decide, log, then store the running
   version. `.updated` logs "PrismPack <old> to <new>" (kind `.updated`, source
   id `prismpack`, `fromVersion`, `toVersion`, `versionAfter`), `how` is
   "From PrismPack's updater" when `reopenWindowAfterUpdate` was set (read
   before it is cleared), else "Replaced outside PrismPack". Downgrade logs the
   same with a note. First run and same version log nothing.
3. `UpdateController.sourceName` gets `prismpack` -> "PrismPack".
4. Optional: Sparkle `didAbortWithError` logs a Failed entry, ignoring the
   "no update found" error. Recommend including.

**Limits (told to Nick):** beta.3 stored no version, so beta.3 to beta.4 is not
logged; first logged is beta.4 to beta.5. Same-version reinstall logs nothing.
The 1.x to 2.0 move starts with no stored version.

## Check before handing over
`swift build`, the new tests plus the existing suite, a look at the Settings
row and the Activity entry in light and dark (Theme setting, back to Light) in
a fresh-profile test copy, which Nick looks at himself.

## Questions for Nick
1. Include the per-source 60 s timeout? (recommended: yes)
2. Include the failed-update Activity entry? (recommended: yes)
3. OK to run the live repair test on throwaway apps?

## Item 2 (Nick, 30 Nov 2026): ask before updating an open app (plan, not built)

**Today:** `AutoUpdate.isOpen(item)` already makes the *automatic* and
background updates skip an open app. A manual **Update** or **Update All** has no
check: the Sparkle installer quits the app (`SparkleInstaller`, step 5) and a
Homebrew cask upgrade replaces it, with no question asked.

**Plan:** one native `NSAlert`, shown by `UpdateController` before anything is
queued, so every path is covered (single Update, Update All, section update,
the major-upgrade review's "others").
- One open app: "Claude is open." / "Updating it will quit it first. Save your
  work before you continue." Buttons: **Quit and Update** (default) and **Skip**.
- Several open apps in one Update All: one alert listing them ("Claude and Zen
  are open."), buttons **Quit and Update** and **Skip Open Apps**. Apps that
  aren't open are updated either way.
- Skip leaves the update listed; nothing is hidden or logged as failed.
- The check is by path (`AutoUpdate.isOpen`, the same rule as Duplicates),
  never by bundle ID. Items with no app path (formulae, npm, pip) never ask.
- Match the existing alert style; ask Nick if none fits (consistency rule).
- Tests: a pure function that splits a queue into open / not open; the alert
  itself is checked by hand on a throwaway app (never Claude or Zen).

**Fits into the same beta 4 build** (nothing is installed yet), so one rebuild.
