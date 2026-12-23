# Conflict triage keeps released sections

## Fixed

- The `registry-conflict-triage` skill no longer drops a released section of the
  changelog. For a conflict in `CHANGELOG.md` it said that either side is a fine
  starting point. The generator rebuilds its own region only, so a rebase over a
  release, or a merge into the default branch, could lose the whole section with
  every gate green. The skill now starts from the side that has every release,
  shows how to tell, and compares the headings afterwards. It also says what to
  do when the drift check names a line in a released section after a clean
  merge. Only a changelog that `merge=union` does not cover can conflict like
  this. You get this by copying the skill, upgrade step 2.
- The header of `.registry-id-duplicate-allowlist` asks for a reason after each
  pair, as the comments rule has said all along. An existing file is yours and
  stays as it is.
