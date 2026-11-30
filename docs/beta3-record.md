# 2.0.0-beta.3: record (26 Nov 2026)

Published as a GitHub pre-release `v2.0.0-beta.3`; appcast item tagged beta;
release commit `3a05c74` on `main` (built on `4a5600c`, branch
`release/2.0.0-beta.3`). Notes: `release-notes-2.0.0-beta.3.{html,md}`.

## What came from Nick

Roblox updated from the same version to the same version three times and kept
sitting in the list. Nick asked for more logging in Activity (a dropdown per
item), an easy export to send him, and (mid-session) that the Release Notes
window always opens on the newest version.

## The Roblox finding (read before touching HomebrewSource)

- `brew outdated --verbose` printed `roblox (0.748.0.7481526,445548190fe44ee2)
  != 0.748.0.7481526,445548190fe44ee2`: identical strings, still "outdated".
  `brew upgrade --dry-run --cask roblox` said "X -> X". Homebrew 7.0.16.
- Cause, read in `/opt/homebrew/Library/Homebrew/cask/cask.rb`
  (`auto_updates_bundle_outdated?`, with Nick's OK to read that one file): the
  cask has `auto_updates true` and a version of the form `short,hash`. Homebrew
  compares the app's build number (`7481526`) with the part after the comma
  (a download hash, read as the number 445548190 plus letters), so the build
  always looks older and it returns "outdated" before the plain "installed ==
  version" check. Updating can never clear it.
- It is a Homebrew quirk, not a Roblox one: any self-updating cask whose version
  ends in a hash can do it. Only the hash cause is verified (for casks). Nothing
  was patched in Homebrew (it would be overwritten by `brew update`), and
  turning off auto-update checks (`HOMEBREW_UPGRADE_AUTO_UPDATES_CASKS`) would
  hide real updates.

## What was built

- **Same-version skip** (`BrewQuirks` in `Sources/HomebrewSource.swift`): casks
  and formulae whose installed and latest strings are identical are dropped in
  `detect()`. Each is logged once per app and version as a "Checked" Activity
  entry (key `quirk|cask:<token>|<version>`, drained in `merge`, so the headless
  background check logs it too). The entry has an (i) explainer and, in its
  dropdown, **Copy Homebrew report** (text for a bug report; nothing is sent).
  Other sources (App Store, Sparkle, custom) are deliberately not filtered:
  their version labels can look identical while the build differs.
- **Activity details:** new optional `ActivityEntry` fields (`fromVersion`,
  `toVersion`, `how`, `command`, `appPath`, `versionAfter`, `note`), so old
  history still loads. Successful installs keep their output (last 40 lines,
  Show log). Each row has a chevron; the details roll open with
  `UpdatesPage.roll` (the Updates sections' animation), built on first open.
- **Export** (`ActivityExport.swift`): **Export Activity** (save a .txt; all
  entries, or only the ticked ones), **Copy to Clipboard** (ticked only,
  disabled with none), **Select All / Select None** (beside the filter; acts on
  the filtered list), **Clear** (ticked entries; asks first for more than one).
  The report has the PrismPack, macOS and Homebrew versions, the updates listed,
  and every entry with details and log; the home folder is `~`.
- **Release Notes window** opens on the newest version (`initialTag(in:)`),
  keeping a version Nick picks if the list loads late.
- Tests: `Tests/PrismPackTests/Beta3Tests.swift` (the quirk tests are
  `@Suite(.serialized)`, they share one list), plus the changed selection test
  in `Beta2FixTests.swift`. 142 tests passed.

## Checked and not checked

- Looked at by Nick in a fresh-profile test copy, light and dark: the Activity
  page, the roll animation, the new buttons. Claude could not screenshot a test
  copy (it isn't found by the screen tool and window capture is blocked), so
  Nick looked.
- Not tested live: a real Homebrew update logging its detail line, the
  headless background check logging a quirk entry, beta.2 to beta.3 via Sparkle
  (Nick updated his own copy afterwards).

## How it was released (the script only runs from `main`)

`git checkout main && git merge --ff-only release/2.0.0-beta.3`, `gh auth
switch --user nickstar14`, `git push --dry-run origin main`, then
`scripts/release.sh --channel beta 2.0.0-beta.3 <html> <md>`, then `gh auth
switch --user IHMS-IT`. Checked afterwards: the appcast on
`raw.githubusercontent.com` lists it with the beta channel and the zip returns
200 (6.2 MB).
