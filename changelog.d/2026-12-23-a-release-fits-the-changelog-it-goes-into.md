# A release fits the changelog it goes into

## Fixed

- `registry_tool.py release` writes the new heading with the dash that the newest
  released one has: `## [1.2.0] - 2026-12-23` in a file that follows Keep a
  Changelog. It always wrote a long dash, and a script that looks for the older
  form did not find the section. Without a released heading it stays as it was.
- After a release the tool says when the version links at the end of the changelog
  need your hand: it leaves them alone, and no check noticed that the new version
  had none. The release checklist has the step too. You get this by upgrade steps 2
  and 3.
