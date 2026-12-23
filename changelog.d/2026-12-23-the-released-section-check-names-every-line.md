# The check on released sections says which lines, and when to keep them

## Fixed

- Where a bullet stands in the newest release and in a fragment as well, `make registry-drift` names the fragment and every line to delete. "Delete this line" left the rest of a wrapped bullet in the released section.
- The same message now says what to do when the release did ship a change in the same words, "Dependencies updated." for example: leave the section and reword the new bullet. The old advice removed a true line from the release.
