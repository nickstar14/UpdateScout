## PrismPack 2.0.0 beta 4

Background checks that survive updates, and a question before an open app is quit.

- **Background checks no longer stop after an update.** After PrismPack updated itself, macOS could refuse to start the background check, so nothing was checked until you opened the app (no error was shown). PrismPack now notices this when it opens and when your Mac wakes, registers the background check again, and notes it once in Activity ("Background checks repaired"). Settings shows when the last background check ran, and offers a **Repair** button if it seems to have stopped.
- **A stuck source can't block a check.** Each source now has two minutes to answer. A source that hangs is reported as an error for that source, and the others finish.
- **Asks before quitting an open app.** If an update needs an app that is open, PrismPack asks first: **Quit and Update** or **Skip**. It asks once for each open app, so skipping one leaves the others going. A skipped update stays in the list. Apps that aren't open update as before, and automatic updates still skip open apps.
- **PrismPack's own updates in Activity.** When PrismPack updates, the new version adds an entry (for example "PrismPack 2.0.0-beta.4 to 2.0.0-beta.5") saying whether its own updater or something else replaced it. A failed self-update is logged too. This starts with the update from beta 4, so beta 3 to beta 4 won't appear.

This is a beta.
