# Starter for the next PrismPack session

Paste this as the first message of a new Claude Code session in
`~/Desktop/PrismPack` (model: Opus 5.5 or Sonnet 5.5).

---

Continue PrismPack toward 2.0.0-beta.4 on branch `release/2.0.0-beta.4` (from
`main` at `3a05c74`; 2.0.0-beta.3 is published). Nick is holding beta 4 until
there is more in it. Item 0 in the plan is the most important: after a Sparkle
update the background-check launch agent fails to spawn (`launchctl print`:
`spawn failed`, exit 78, launch constraint tied to the old cdhash), so no
background checks run. Nick chose to leave his own agent broken until beta 4.

Read first, in this order:
1. `CLAUDE.md` (my rules: plan before building, batch feedback into one build,
   go easy on usage, consistency first, never push/tag/release unless I ask,
   commit only when I ask, ask before leaving the project folder, test only on
   throwaway apps).
2. `docs/beta3-record.md` (what beta 3 did, the Homebrew finding, how it was
   released) and `docs/beta4-plan.md` (the held plan: log PrismPack's own
   update in Activity, and the parking lot).

State: beta.3 is installed on my Mac. Nothing is waiting to be committed unless
`git status` says so.

Likely tasks (ask me which):
1. Add my beta 4 items to `docs/beta4-plan.md`, plan each, wait for my OK, build once.
2. The Sparkle rehearsal with throwaway apps, then the final 2.0.0 for
   UpdateScout 1.8.0 users (`docs/step13-final-review-plan.md`).
3. 2.0.1 / 2.1.0: switch the feed URL, rename the repo, notarization question.

Testing notes:
- Don't touch the keychain or System Settings; use the app's own Theme setting
  and put it back to Light.
- A fresh-profile test copy can't be found by the screen tools and its window
  can't be captured, so I look at it myself; seed `state.json` in its empty
  support folder (`{"activity": [...]}`), set `defaults write <fresh id>
  appearance light|dark`, start it with `open -n --env
  PRISMPACK_SUPPORT_DIR=<folder> <copy>.app --args --open-settings`, and remove it
  afterwards (`defaults delete <fresh id>`).
- Release only when I say so. The script only runs from `main`: fast-forward
  `main` to the release branch, `gh auth switch --user nickstar14`, check
  `git push --dry-run origin main`, run `scripts/release.sh`, then `gh auth
  switch --user IHMS-IT`.
