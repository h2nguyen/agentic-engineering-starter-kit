# A slip in `registries.json` is named with its line

## Fixed

- A comma too many or too few in `registries.json` ended every gate, and the workspace-graph tool, with a Python traceback that did not name the file. The message now says `registries.json:<line>` and what is wrong. A file that a Windows editor saved with a byte-order mark is read. You get this by upgrade step 2.
