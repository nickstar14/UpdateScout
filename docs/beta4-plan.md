# 2.0.0-beta.4: plan (held, 26 Nov 2026)

Nick: hold beta 4 until there is more to put in it. Branch
`release/2.0.0-beta.4` (from `main` at `3a05c74`). Plan each item, show Nick,
wait for his OK, build once (CLAUDE.md).

## Item 0 (first, matters for 2.0.0 too): the background check stops after an update

Reported by Nick on 30 Nov 2026: no updates since the 27th, laptop left over the
weekend (lid open and closed); one click on Refresh then found "tons". Only the
background check had stopped; the app's own check worked.

**Evidence (read-only, `launchctl print gui/<uid>/com.nickszun.prismpack.check`
on Nick's Mac, 30 Nov):** `state = not running`, `job state = spawn failed`,
`last exit code = 78: EX_CONFIG`, `runs = 128`, `run interval = 900 s`, and
`properties = ... needs LWCR update | managed LWCR`. The job carries a launch
constraint (LWCR) pinned to a **cdhash**. Sparkle replacing the app
(beta.2 to beta.3) changes the binary's cdhash, so launchd refuses to start
the old registration every 15 minutes and nothing logs it. Not yet proven by
comparing hashes; the fix below will confirm it. It would hit **every user
after every update**, so it must be fixed before the final 2.0.0.

The app itself never runs scheduled checks (it only reloads `state.json`, on
wake, on activation and every 5 minutes), so a dead agent means no checks.
Not the cause, but a weakness: `Shell.run` has no timeout, and launchd won't
start a second copy while a hung check is still running.

Plan:
- `BackgroundAgent` (in `SettingsView.swift`, `install(intervalMinutes:)`
  already does bootout + bootstrap, which re-registers with the new cdhash):
  add a health check that parses `launchctl print` for `spawn failed` or a
  non-zero `last exit code`, and a check of the last successful check time.
- Run it at every GUI launch, on wake, and right after a version change
  (see item 1: the stored last-launched version). If unhealthy and background
  checks are on: re-install the agent, then log an Activity entry
  ("Background checks repaired: they had stopped after an update").
- Settings shows when the last background check ran; if it is older than three
  intervals, a warning with a **Repair** button.
- Optional: a timeout around each source's check in the headless run, so one
  hung command can't block the rest.
- Tests: a pure parser for the `launchctl print` text (spawn failed, exit 78,
  healthy, not loaded).
- Needs a live test: update a throwaway-signed build over another and see the
  agent recover (never touch Nick's real agent without asking; the Sparkle
  rehearsal in step13 is the place).

**Immediate recovery for Nick's Mac (his call):** turn "Check for updates in the
background" off and on in Settings, or `launchctl bootout` then `bootstrap` of
`com.nickszun.prismpack.check` from its plist. Both re-register the agent.

## Item 1: log PrismPack's own update in Activity

Nick updated his own copy to beta.3 and saw no Activity entry for it. **It is
possible.** Sparkle replaces and relaunches the app, so the old process can't
write the entry; the new one can, by noticing its version changed.

Plan:
- Keep `lastLaunchedVersion` (and build) in UserDefaults. At a normal GUI
  launch (not `--background-check`, not a fresh-profile test copy): if one is
  stored and differs from the running version, log an "Updated" entry
  `PrismPack <old> to <new>` (`fromVersion`, `toVersion`, `versionAfter`,
  source "PrismPack"), then store the running version. Same version: nothing.
- `how`: Sparkle sets `reopenWindowAfterUpdate` in
  `updaterWillRelaunchApplication`; if that was set, it was Sparkle ("From
  PrismPack's updater"), otherwise "Replaced outside PrismPack" (manual copy,
  Homebrew).
- Optional: Sparkle delegate `didAbortWithError` logs a "Failed" entry for a
  real install failure (ignore the "no update found" error).
- `sourceName` needs a name for the source id used (e.g. `prismpack`).
- Tests: a pure function `decide(stored:current:)` (first run, same, changed,
  downgrade).

**Limits to tell Nick:** beta.3 never stored a version, so the update
beta.3 to beta.4 will not be logged (nothing to compare with). The first one
logged is beta.4 to beta.5. A reinstall of the same version logs nothing. The
1.8.0 to 2.0 move changes the bundle ID, so it starts with no stored version
(a separate "migrated from UpdateScout" entry would be its own item).

## Parking lot (add Nick's items here)

- Mac App Store, Sparkle and custom sources can show the same same-version
  symptom; the Activity detail and Export will show it if so. Not filtered.
- Report the Homebrew bug upstream (Nick's call; the Copy Homebrew report text
  is ready). Nothing has been filed.
